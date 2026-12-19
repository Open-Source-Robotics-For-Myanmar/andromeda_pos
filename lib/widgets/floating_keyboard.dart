import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/pos_repository.dart';
import 'keyboard_preferences_stub.dart'
    if (dart.library.io) 'keyboard_preferences_io.dart'
    as keyboard_prefs;

/// Languages offered by the in-app floating keyboard.
enum KeyboardLanguage { english, myanmar }

enum _KeyboardPage { letters, symbols }

const _englishRow1 = <String>['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'];
const _englishRow2 = <String>['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'];
const _englishRow3 = <String>['z', 'x', 'c', 'v', 'b', 'n', 'm'];

const _myanmarRows = <List<String>>[
  ['ဆ', 'တ', 'န', 'မ', 'အ', 'ပ', 'က', 'င', 'သ', 'စ'],
  ['ေ', 'ျ', 'ိ', '်', 'ါ', '့', 'ြ', 'ု', 'ူ', 'း'],
  ['ဖ', 'ထ', 'ခ', 'လ', 'ဘ', 'ည', 'ာ', 'ယ', 'ရ', 'ဟ'],
  ['ဝ', 'ှ', 'ီ', '္', 'ွ', 'ံ', 'ဲ', 'ဒ'],
];

const _myanmarShiftRows = <List<String>>[
  ['ဈ', 'ဋ', 'ဣ', '၎', 'ဤ', '၌', 'ဥ', '၍', 'ဿ', 'ဏ'],
  ['ဗ', 'ဉ', 'ဦ', 'င်္', 'ဩ', 'ဪ', 'ဧ', 'ဓ', 'ဂ', '၏'],
  ['ဇ', 'ဌ', 'ဃ', 'ဠ', 'ဍ', 'ဎ', 'ော', 'ို', '၊', '။'],
  ['ေါ', 'ေါ်', 'ော်', 'ုံ', 'ျှ', 'ွှ', 'ိုက်', 'င်'],
];

const _symbolRow1 = <String>['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];
const _symbolRow2 = <String>['၁', '၂', '၃', '၄', '၅', '၆', '၇', '၈', '၉', '၀'];
const _symbolRow3 = <String>['-', '_', '@', '+', '(', ')', '/', '*', '&', '္'];
const _symbolRow4 = <String>['။', '၊', '.', ',', ':', ';', '!', '?', '%'];

const _keyboardFallback = <String>['NotoSansMyanmar'];

const double _toolbarHeight = 30;
const double _toolbarGap = 6;
const double _bottomGap = 6;
const double _bottomRowHeight = 42;
const double _rowGap = 4;
const double _keyGap = 4;
const double _sidePadding = 8;
const double _topPadding = 4;
const double _bottomPadding = 8;
const double _verticalChrome =
    _toolbarHeight +
    _toolbarGap +
    _bottomGap +
    _bottomRowHeight +
    _topPadding +
    _bottomPadding;

/// Wraps the app navigator and shows a draggable, in-app keyboard whenever a
/// text field is focused.
///
/// The keyboard is implemented purely in Flutter so it works on the
/// flutter-elinux GBM build without X11, Wayland, or a platform IME.
class FloatingKeyboardHost extends StatefulWidget {
  const FloatingKeyboardHost({
    required this.child,
    this.preferences,
    super.key,
  });

  static ValueNotifier<bool>? enabledOf(BuildContext context) =>
      context.findAncestorStateOfType<_FloatingKeyboardHostState>()?._enabled;

  final JsonStorage? preferences;

  final Widget child;

  @override
  State<FloatingKeyboardHost> createState() => _FloatingKeyboardHostState();
}

class _FloatingKeyboardHostState extends State<FloatingKeyboardHost> {
  final _enabled = ValueNotifier(true);
  KeyboardLanguage _language = KeyboardLanguage.english;
  _KeyboardPage _page = _KeyboardPage.letters;
  bool _shift = false;
  EditableTextState? _field;
  Rect? _fieldRect;
  Size? _preferredSize;
  bool _dragging = false;
  Size _resizeStart = Size.zero;
  Offset _resizeOrigin = Offset.zero;
  bool _measurementScheduled = false;
  late final Future<JsonStorage?> _storage = widget.preferences != null
      ? Future.value(widget.preferences)
      : keyboard_prefs.keyboardStorage();
  Future<void> _writes = Future.value();
  bool _customized = false;
  int? _pendingE;
  bool _minimized = false;
  Offset? _position;

  Offset _currentPosition = Offset.zero;
  Size _lastScreenSize = Size.zero;
  Size _lastPanelSize = Size.zero;
  Offset _dragStartPosition = Offset.zero;
  Offset _dragStartGlobal = Offset.zero;

  @override
  void initState() {
    super.initState();
    _enabled.addListener(_onEnabledChanged);
    FocusManager.instance.addListener(_handleFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleFocusChange());
    unawaited(_loadPreferences());
  }

  @override
  void dispose() {
    _enabled.dispose();
    FocusManager.instance.removeListener(_handleFocusChange);
    super.dispose();
  }

  void _onEnabledChanged() {
    setState(() => _minimized = false);
    _persistPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final json = await (await _storage)?.read();
      if (!mounted || json == null || _customized) return;
      final prefs = jsonDecode(json);
      if (prefs is! Map<String, dynamic>) return;
      double? number(String key) {
        final value = prefs[key];
        return value is num && value.isFinite ? value.toDouble() : null;
      }

      final x = number('dx'), y = number('dy');
      final width = number('width'), height = number('height');
      _enabled.removeListener(_onEnabledChanged);
      _enabled.value = prefs['enabled'] != false;
      _enabled.addListener(_onEnabledChanged);
      setState(() {
        if (prefs['language'] == 'my') _language = KeyboardLanguage.myanmar;
        if (x != null && y != null) _position = Offset(x, y);
        if (width != null && height != null && width > 0 && height > 0) {
          _preferredSize = Size(width, height);
        }
      });
    } catch (_) {
      // Missing or damaged preferences should never block text input.
    }
  }

  void _persistPreferences() {
    _customized = true;
    final json = jsonEncode({
      'enabled': _enabled.value,
      'language': _language == KeyboardLanguage.myanmar ? 'my' : 'en',
      'dx': _position?.dx,
      'dy': _position?.dy,
      'width': _preferredSize?.width,
      'height': _preferredSize?.height,
    });
    _writes = _writes.then((_) async {
      try {
        await (await _storage)?.write(json);
      } catch (error) {
        debugPrint('Keyboard settings could not be saved: $error');
      }
    });
  }

  EditableTextState? _focusedEditable() {
    final primary = FocusManager.instance.primaryFocus;
    final focusContext = primary?.context;
    if (primary == null || focusContext == null) return null;
    final state = focusContext.findAncestorStateOfType<EditableTextState>();
    if (state == null || !state.mounted || state.widget.readOnly) return null;
    return state;
  }

  void _handleFocusChange() {
    if (!mounted) return;
    final field = _focusedEditable();
    if (field == _field) return;
    setState(() {
      _field = field;
      _fieldRect = null;
      _pendingE = null;
      _dragging = false;
      _minimized = false;
      _shift = false;
      _page = field?.widget.keyboardType.index == TextInputType.number.index
          ? _KeyboardPage.symbols
          : _KeyboardPage.letters;
    });
    _measureField();
  }

  void _measureField() {
    if (_field == null || _measurementScheduled) return;
    _measurementScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measurementScheduled = false;
      final field = _field;
      if (!mounted || field == null || !field.mounted) return;
      final box =
          field.context
              .findAncestorStateOfType<State<InputDecorator>>()
              ?.context
              .findRenderObject() ??
          field.context.findRenderObject();
      final host = context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize || host == null) {
        return;
      }
      final rect = (box.localToGlobal(Offset.zero, ancestor: host) & box.size)
          .inflate(8);
      if (rect != _fieldRect) setState(() => _fieldRect = rect);
    });
  }

  void _setLanguage(KeyboardLanguage language) {
    if (_language == language && _page == _KeyboardPage.letters) return;
    setState(() {
      _language = language;
      _page = _KeyboardPage.letters;
      _shift = false;
    });
    _persistPreferences();
  }

  void _toggleSymbols() {
    setState(() {
      _page = _page == _KeyboardPage.symbols
          ? _KeyboardPage.letters
          : _KeyboardPage.symbols;
      _shift = false;
    });
  }

  void _toggleShift() {
    setState(() => _shift = !_shift);
  }

  void _minimize() {
    setState(() => _minimized = true);
  }

  void _restore() {
    setState(() => _minimized = false);
  }

  void _typeEnglishLetter(String letter) {
    final text = _shift ? letter.toUpperCase() : letter;
    _insertText(text);
    if (_shift) {
      setState(() => _shift = false);
    }
  }

  void _insertText(String text) {
    final state = _focusedEditable();
    if (state == null) return;
    final value = state.textEditingValue;
    final selection = value.selection;
    final length = value.text.length;
    final start = selection.isValid ? selection.start.clamp(0, length) : length;
    final end = selection.isValid ? selection.end.clamp(start, length) : length;
    final before = value.text.substring(0, start);
    final pending = _pendingE;
    _pendingE = null;
    // Keep the visual-order ေ key usable while storing logical Unicode.
    if (text == 'ေ' && !RegExp(r'[က-အျ-ှ]$').hasMatch(before)) {
      _pendingE = start + 1;
    } else if (start == end &&
        before.endsWith('ေ') &&
        ((pending == start && RegExp(r'^[က-အ]$').hasMatch(text)) ||
            RegExp(r'^[ျ-ှ]$').hasMatch(text))) {
      _setEditingValue(
        state,
        value.text.replaceRange(start - 1, start, '$textေ'),
        start + text.length,
      );
      return;
    }
    final updatedText = value.text.replaceRange(start, end, text);
    state.userUpdateTextEditingValue(
      TextEditingValue(
        text: updatedText,
        selection: TextSelection.collapsed(offset: start + text.length),
      ),
      SelectionChangedCause.keyboard,
    );
  }

  void _backspace() {
    _pendingE = null;
    final state = _focusedEditable();
    if (state == null) return;
    final value = state.textEditingValue;
    final text = value.text;
    final selection = value.selection;
    final length = text.length;
    final start = selection.isValid ? selection.start.clamp(0, length) : length;
    final end = selection.isValid ? selection.end.clamp(start, length) : length;

    if (start != end) {
      _setEditingValue(state, text.replaceRange(start, end, ''), start);
      return;
    }
    if (start == 0) return;

    final before = text.substring(0, start).runes.toList();
    if (before.isEmpty) return;
    before.removeLast();
    final newBefore = String.fromCharCodes(before);
    _setEditingValue(
      state,
      newBefore + text.substring(start),
      newBefore.length,
    );
  }

  void _setEditingValue(EditableTextState state, String text, int offset) {
    state.userUpdateTextEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: offset),
      ),
      SelectionChangedCause.keyboard,
    );
  }

  void _submit() {
    final state = _focusedEditable();
    if (state == null) return;
    final maxLines = state.widget.maxLines;
    if (maxLines == null || maxLines > 1) {
      _insertText('\n');
      return;
    }
    state.performAction(state.widget.textInputAction ?? TextInputAction.done);
  }

  Offset _clampPosition(Offset position, Size screen, Size panel) {
    final maxX = math.max(0.0, screen.width - panel.width);
    final maxY = math.max(0.0, screen.height - panel.height);
    return Offset(
      math.min(math.max(position.dx, 0.0), maxX),
      math.min(math.max(position.dy, 0.0), maxY),
    );
  }

  void _handleDragStart(DragStartDetails details) {
    _dragging = true;
    _dragStartPosition = _currentPosition;
    _dragStartGlobal = details.globalPosition;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_lastScreenSize.isEmpty || _lastPanelSize.isEmpty) return;
    final delta = details.globalPosition - _dragStartGlobal;
    final next = _clampPosition(
      _dragStartPosition + delta,
      _lastScreenSize,
      _lastPanelSize,
    );
    setState(() => _position = next);
  }

  void _handleDragEnd([DragEndDetails? details]) {
    setState(() => _dragging = false);
    _persistPreferences();
  }

  void _resizeStartDrag(DragStartDetails details) {
    _handleDragStart(details);
    _resizeStart = _lastPanelSize;
    _resizeOrigin = _currentPosition + Offset(0, _resizeStart.height);
  }

  Size _fitSize(Size size, Size screen) {
    final maxWidth = screen.width;
    final maxHeight = math.min(
      screen.height,
      math.max(188.0, screen.height * .62),
    );
    return Size(
      size.width.clamp(math.min(288.0, maxWidth), maxWidth),
      size.height.clamp(math.min(188.0, maxHeight), maxHeight),
    );
  }

  void _resize(DragUpdateDetails details) {
    final delta = details.globalPosition - _dragStartGlobal;
    final size = _fitSize(
      Size(_resizeStart.width + delta.dx, _resizeStart.height - delta.dy),
      _lastScreenSize,
    );
    setState(() {
      _preferredSize = size;
      _position = _clampPosition(
        _resizeOrigin - Offset(0, size.height),
        _lastScreenSize,
        size,
      );
    });
  }

  // Automatic movement is temporary. Only a manual drag changes the saved anchor.
  Rect _placePanel(Size screen, Size size) {
    final anchor =
        _position ??
        Offset(
          (screen.width - size.width) * .16,
          screen.height - size.height - 12,
        );
    final preferred = _clampPosition(anchor, screen, size);
    final field = _fieldRect;
    if (_dragging || field == null || !(preferred & size).overlaps(field)) {
      return preferred & size;
    }
    final candidates =
        [
          Offset(field.left - size.width, preferred.dy),
          Offset(field.right, preferred.dy),
          Offset(preferred.dx, field.top - size.height),
          Offset(preferred.dx, field.bottom),
        ]..sort(
          (a, b) => (a - preferred).distanceSquared.compareTo(
            (b - preferred).distanceSquared,
          ),
        );
    for (final offset in candidates) {
      final rect = _clampPosition(offset, screen, size) & size;
      if (!rect.overlaps(field)) return rect;
    }
    final above = field.top > screen.height - field.bottom;
    final height = math.min(
      size.height,
      above ? field.top : screen.height - field.bottom,
    );
    if (height < 145) return preferred & size;
    return Offset(preferred.dx, above ? 0 : screen.height - height) &
        Size(size.width, height);
  }

  int get _rowCount =>
      _page == _KeyboardPage.symbols || _language == KeyboardLanguage.myanmar
      ? 4
      : 3;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        _measureField();
        return false;
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final screen = constraints.biggest;
          final validScreen = screen.width >= 260 && screen.height >= 145;
          final showKeyboard = validScreen && _enabled.value && _field != null;
          if (!showKeyboard) {
            return Stack(fit: StackFit.expand, children: [widget.child]);
          }
          if (_minimized) {
            return Stack(
              fit: StackFit.expand,
              children: [widget.child, _buildRestorePill(context, screen)],
            );
          }

          _measureField();
          final rows = _rowCount;
          final preferred =
              _preferredSize ??
              Size(math.min(416, screen.width - 12), rows == 4 ? 264 : 224);
          final rect = _placePanel(screen, _fitSize(preferred, screen));
          final panelSize = rect.size;
          final position = rect.topLeft;
          final keyWidth =
              (panelSize.width - _sidePadding * 2 - _keyGap * 9) / 10;
          final keyHeight =
              (panelSize.height - _verticalChrome - (rows - 1) * _rowGap) /
              rows;
          _currentPosition = position;
          _lastScreenSize = screen;
          _lastPanelSize = panelSize;

          return Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              _buildPanel(
                context,
                position: position,
                panelSize: panelSize,
                keyWidth: keyWidth,
                keyHeight: keyHeight,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPanel(
    BuildContext context, {
    required Offset position,
    required Size panelSize,
    required double keyWidth,
    required double keyHeight,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final panelColor = scheme.surfaceContainerHigh;
    final specialKeyColor = scheme.surfaceContainerHighest;
    final keyColor = scheme.surface;
    final keyForeground = scheme.onSurface;
    final specialForeground = scheme.onSurfaceVariant;

    Widget buildKey({
      required String keyId,
      required VoidCallback onTap,
      VoidCallback? onLongPress,
      String? label,
      IconData? icon,
      double fontSize = 22,
      Color? background,
      Color? foreground,
    }) {
      return _KeyboardKey(
        key: Key('key-$keyId'),
        label: label,
        icon: icon,
        fontSize: fontSize,
        background: background ?? keyColor,
        foreground: foreground ?? keyForeground,
        onTap: onTap,
        onLongPress: onLongPress,
      );
    }

    Widget letterKey(String letter, {bool myanmar = false, String? alternate}) {
      final display = myanmar
          ? letter
          : (_shift ? letter.toUpperCase() : letter);
      return buildKey(
        keyId: letter,
        label: display,
        onLongPress: alternate == null ? null : () => _insertText(alternate),
        fontSize: myanmar ? 21 : 23,
        onTap: myanmar
            ? () {
                _insertText(letter);
                if (_shift) setState(() => _shift = false);
              }
            : () => _typeEnglishLetter(letter),
      );
    }

    Widget symbolKey(String symbol) {
      return buildKey(
        keyId: 'symbol-$symbol',
        label: symbol,
        fontSize: symbol.contains(RegExp(r'[\u1000-\u109F]')) ? 20 : 21,
        onTap: () => _insertText(symbol),
      );
    }

    Widget fixedRow(List<Widget> keys) {
      return SizedBox(
        height: keyHeight,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: _keyGap,
          children: [
            for (final key in keys)
              SizedBox(width: keyWidth, height: keyHeight, child: key),
          ],
        ),
      );
    }

    Widget backspaceKey() {
      return buildKey(
        keyId: 'backspace',
        icon: Icons.backspace_outlined,
        background: specialKeyColor,
        foreground: specialForeground,
        onTap: _backspace,
      );
    }

    final rowWidgets = <Widget>[];
    if (_page == _KeyboardPage.symbols) {
      rowWidgets.addAll([
        fixedRow([for (final symbol in _symbolRow1) symbolKey(symbol)]),
        fixedRow([for (final symbol in _symbolRow2) symbolKey(symbol)]),
        fixedRow([for (final symbol in _symbolRow3) symbolKey(symbol)]),
        fixedRow([
          for (final symbol in _symbolRow4) symbolKey(symbol),
          backspaceKey(),
        ]),
      ]);
    } else if (_language == KeyboardLanguage.english) {
      rowWidgets.addAll([
        fixedRow([for (final letter in _englishRow1) letterKey(letter)]),
        fixedRow([for (final letter in _englishRow2) letterKey(letter)]),
        SizedBox(
          height: keyHeight,
          child: Row(
            spacing: _keyGap,
            children: [
              Expanded(
                flex: 3,
                child: buildKey(
                  keyId: 'shift',
                  icon: Icons.keyboard_capslock_rounded,
                  background: _shift
                      ? scheme.primaryContainer
                      : specialKeyColor,
                  foreground: _shift
                      ? scheme.onPrimaryContainer
                      : specialForeground,
                  onTap: _toggleShift,
                ),
              ),
              for (final letter in _englishRow3)
                Expanded(flex: 2, child: letterKey(letter)),
              Expanded(flex: 3, child: backspaceKey()),
            ],
          ),
        ),
      ]);
    } else {
      final layout = _shift ? _myanmarShiftRows : _myanmarRows;
      for (var i = 0; i < layout.length; i++) {
        final last = i == layout.length - 1;
        rowWidgets.add(
          fixedRow([
            if (last)
              buildKey(
                keyId: 'shift',
                icon: Icons.keyboard_capslock_rounded,
                background: _shift ? scheme.primaryContainer : specialKeyColor,
                onTap: _toggleShift,
              ),
            for (var j = 0; j < layout[i].length; j++)
              letterKey(
                layout[i][j],
                myanmar: true,
                alternate: _shift ? null : _myanmarShiftRows[i][j],
              ),
            if (last) backspaceKey(),
          ]),
        );
      }
    }

    return Positioned(
      left: position.dx,
      top: position.dy,
      width: panelSize.width,
      height: panelSize.height,
      child: TextFieldTapRegion(
        child: ExcludeFocus(
          child: Material(
            key: const Key('floating-keyboard'),
            elevation: 12,
            shadowColor: Colors.black.withValues(alpha: 0.4),
            color: panelColor,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                _sidePadding,
                _topPadding,
                _sidePadding,
                _bottomPadding,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: _toolbarHeight,
                    child: _buildToolbar(context, scheme),
                  ),
                  const SizedBox(height: _toolbarGap),
                  for (var index = 0; index < rowWidgets.length; index++) ...[
                    if (index > 0) const SizedBox(height: _rowGap),
                    rowWidgets[index],
                  ],
                  const SizedBox(height: _bottomGap),
                  SizedBox(
                    height: _bottomRowHeight,
                    child: _buildBottomRow(
                      context,
                      scheme,
                      keyColor: keyColor,
                      keyForeground: keyForeground,
                      specialKeyColor: specialKeyColor,
                      specialForeground: specialForeground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, ColorScheme scheme) {
    final languageLabel = _language == KeyboardLanguage.english
        ? 'English'
        : 'မြန်မာ';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: _handleDragStart,
      onPanUpdate: _handleDragUpdate,
      onPanEnd: _handleDragEnd,
      onPanCancel: _handleDragEnd,
      child: Row(
        children: [
          if (_lastPanelSize.width < 340)
            const Spacer()
          else
            Expanded(
              child: Row(
                children: [
                  Icon(
                    _page == _KeyboardPage.symbols
                        ? Icons.dialpad_rounded
                        : Icons.keyboard_alt_outlined,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      _page == _KeyboardPage.symbols
                          ? '$languageLabel · ?123'
                          : languageLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                        fontFamilyFallback: _keyboardFallback,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Container(
            key: const Key('keyboard-drag-handle'),
            width: MediaQuery.sizeOf(context).width < 360 ? 32 : 58,
            height: 22,
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.drag_indicator_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            height: 24,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _LanguageChip(
                  key: const Key('keyboard-language-en'),
                  label: 'EN',
                  selected: _language == KeyboardLanguage.english,
                  onTap: () => _setLanguage(KeyboardLanguage.english),
                ),
                _LanguageChip(
                  key: const Key('keyboard-language-my'),
                  label: 'မြန်မာ',
                  selected: _language == KeyboardLanguage.myanmar,
                  onTap: () => _setLanguage(KeyboardLanguage.myanmar),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          _ToolbarIconButton(
            key: const Key('keyboard-minimize'),
            icon: Icons.keyboard_hide_rounded,
            tooltip: 'Minimize keyboard',
            onTap: _minimize,
          ),
          Semantics(
            label: 'Resize keyboard',
            child: GestureDetector(
              key: const Key('keyboard-resize-handle'),
              behavior: HitTestBehavior.opaque,
              onPanStart: _resizeStartDrag,
              onPanUpdate: _resize,
              onPanEnd: _handleDragEnd,
              onPanCancel: _handleDragEnd,
              child: SizedBox(
                width: 34,
                height: 30,
                child: Icon(
                  Icons.open_in_full_rounded,
                  size: 18,
                  color: scheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomRow(
    BuildContext context,
    ColorScheme scheme, {
    required Color keyColor,
    required Color keyForeground,
    required Color specialKeyColor,
    required Color specialForeground,
  }) {
    final toggleLabel = _page == _KeyboardPage.symbols
        ? (_language == KeyboardLanguage.english ? 'ABC' : 'ကခ')
        : '?123';
    final punctuation =
        _language == KeyboardLanguage.myanmar && _page == _KeyboardPage.letters
        ? '။'
        : '.';
    final spaceLabel = _language == KeyboardLanguage.english
        ? 'space'
        : 'ကွက်လပ်';
    return Row(
      spacing: _keyGap,
      children: [
        Expanded(
          flex: 11,
          child: _KeyboardKey(
            key: const Key('key-symbols-toggle'),
            label: toggleLabel,
            fontSize: 14,
            background: specialKeyColor,
            foreground: specialForeground,
            onTap: _toggleSymbols,
          ),
        ),
        Expanded(
          flex: 50,
          child: _KeyboardKey(
            key: const Key('key-space'),
            label: spaceLabel,
            fontSize: 14,
            background: keyColor,
            foreground: keyForeground,
            onTap: () => _insertText(' '),
          ),
        ),
        Expanded(
          flex: 9,
          child: _KeyboardKey(
            key: const Key('key-period'),
            label: punctuation,
            fontSize: 23,
            background: keyColor,
            foreground: keyForeground,
            onTap: () => _insertText(punctuation),
            onLongPress: punctuation == '။' ? () => _insertText('၊') : null,
          ),
        ),
        Expanded(
          flex: 13,
          child: _KeyboardKey(
            key: const Key('key-enter'),
            icon: Icons.keyboard_return_rounded,
            background: scheme.primary,
            foreground: scheme.onPrimary,
            onTap: _submit,
          ),
        ),
      ],
    );
  }

  Widget _buildRestorePill(BuildContext context, Size screen) {
    final scheme = Theme.of(context).colorScheme;
    const pillSize = Size(188, 44);
    final defaultPosition = Offset(
      (screen.width - pillSize.width) / 2,
      screen.height - pillSize.height - 12,
    );
    final position = _clampPosition(
      _position ?? defaultPosition,
      screen,
      pillSize,
    );
    final languageLabel = _language == KeyboardLanguage.english
        ? 'English'
        : 'မြန်မာ';
    return Positioned(
      left: position.dx,
      top: position.dy,
      width: pillSize.width,
      height: pillSize.height,
      child: TextFieldTapRegion(
        child: ExcludeFocus(
          child: Material(
            color: scheme.surfaceContainerHigh,
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('keyboard-restore-button'),
              canRequestFocus: false,
              onTap: _restore,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.keyboard_rounded,
                      size: 19,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        languageLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                          fontFamilyFallback: _keyboardFallback,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_up_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyboardKey extends StatelessWidget {
  const _KeyboardKey({
    required this.background,
    required this.foreground,
    required this.onTap,
    this.label,
    this.icon,
    this.fontSize = 22,
    this.onLongPress,
    super.key,
  });

  final String? label;
  final IconData? icon;
  final double fontSize;
  final VoidCallback? onLongPress;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final child = icon != null
        ? Icon(icon, size: 21, color: foreground)
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label!,
                maxLines: 1,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w500,
                  height: 1.05,
                  color: foreground,
                  fontFamilyFallback: _keyboardFallback,
                ),
              ),
            ),
          );
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(9),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(9),
        splashColor: foreground.withValues(alpha: 0.12),
        highlightColor: foreground.withValues(alpha: 0.08),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Center(child: child),
      ),
    );
  }
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.1,
              color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              fontFamilyFallback: _keyboardFallback,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final button = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(icon, size: 17, color: scheme.onSurfaceVariant),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Semantics(label: tooltip, button: true, child: button);
  }
}
