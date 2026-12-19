import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
  ['က', 'ခ', 'ဂ', 'ဃ', 'င', 'စ', 'ဆ', 'ဇ', 'ဈ', 'ည'],
  ['ဋ', 'ဌ', 'ဍ', 'ဎ', 'ဏ', 'တ', 'ထ', 'ဒ', 'ဓ', 'န'],
  ['ပ', 'ဖ', 'ဗ', 'ဘ', 'မ', 'ယ', 'ရ', 'လ', 'ဝ', 'သ'],
  ['ဟ', 'ဠ', 'အ', 'ိ', 'ီ', 'ု', 'ူ', 'ေ', 'ဲ', 'ာ'],
  ['ါ', '့', 'း', 'ံ', '်', 'ျ', 'ြ', 'ွ', 'ှ'],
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
  const FloatingKeyboardHost({required this.child, super.key});

  final Widget child;

  @override
  State<FloatingKeyboardHost> createState() => _FloatingKeyboardHostState();
}

class _FloatingKeyboardHostState extends State<FloatingKeyboardHost> {
  KeyboardLanguage _language = KeyboardLanguage.english;
  _KeyboardPage _page = _KeyboardPage.letters;
  bool _shift = false;
  bool _hasFieldFocus = false;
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
    FocusManager.instance.addListener(_handleFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleFocusChange());
    unawaited(_loadPreferences());
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final stored = await keyboard_prefs.loadKeyboardPrefs();
    if (!mounted) return;
    setState(() {
      if (stored.language == 'my') {
        _language = KeyboardLanguage.myanmar;
      } else if (stored.language == 'en') {
        _language = KeyboardLanguage.english;
      }
      if (stored.dx != null && stored.dy != null) {
        _position = Offset(stored.dx!, stored.dy!);
      }
    });
  }

  Future<void> _persistPreferences() async {
    await keyboard_prefs.saveKeyboardPrefs(
      language: _language == KeyboardLanguage.myanmar ? 'my' : 'en',
      dx: _currentPosition.dx,
      dy: _currentPosition.dy,
    );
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
    final hasFocus = _focusedEditable() != null;
    if (hasFocus == _hasFieldFocus) return;
    setState(() {
      _hasFieldFocus = hasFocus;
      _minimized = false;
      if (!hasFocus) {
        _shift = false;
      }
    });
  }

  void _setLanguage(KeyboardLanguage language) {
    if (_language == language) return;
    setState(() {
      _language = language;
      _shift = false;
    });
    unawaited(_persistPreferences());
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
    unawaited(_persistPreferences());
  }

  int get _rowCount {
    if (_page == _KeyboardPage.symbols) return 4;
    return _language == KeyboardLanguage.myanmar ? 5 : 3;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = constraints.biggest;
        final validScreen = screen.width > 0 && screen.height > 0;
        final showKeyboard = validScreen && _hasFieldFocus;
        if (!showKeyboard) {
          return Stack(fit: StackFit.expand, children: [widget.child]);
        }
        if (_minimized) {
          return Stack(
            fit: StackFit.expand,
            children: [widget.child, _buildRestorePill(context, screen)],
          );
        }

        final rows = _rowCount;
        final panelWidth = math.min(860.0, math.max(0.0, screen.width - 24.0));
        const innerPadding = _sidePadding * 2;
        const gridGaps = (_keyGap * 9);
        final keyWidth = math.max(
          0.0,
          (panelWidth - innerPadding - gridGaps) / 10,
        );
        final maxRowsHeight = math.max(
          60.0,
          screen.height - 24.0 - _verticalChrome,
        );
        final availableKeyHeight =
            (maxRowsHeight - (rows - 1) * _rowGap) / rows;
        final keyHeight = availableKeyHeight.clamp(26.0, 46.0).toDouble();
        final rowsHeight = rows * keyHeight + (rows - 1) * _rowGap;
        final panelHeight = _verticalChrome + rowsHeight;
        final panelSize = Size(panelWidth, panelHeight);

        final defaultPosition = Offset(
          (screen.width - panelWidth) / 2,
          screen.height - panelHeight - 12,
        );
        final position = _clampPosition(
          _position ?? defaultPosition,
          screen,
          panelSize,
        );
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
              rows: rows,
            ),
          ],
        );
      },
    );
  }

  Widget _buildPanel(
    BuildContext context, {
    required Offset position,
    required Size panelSize,
    required double keyWidth,
    required double keyHeight,
    required int rows,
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
      );
    }

    Widget letterKey(String letter, {bool myanmar = false}) {
      final display = myanmar
          ? letter
          : (_shift ? letter.toUpperCase() : letter);
      return buildKey(
        keyId: letter,
        label: display,
        fontSize: myanmar ? 21 : 23,
        onTap: myanmar
            ? () => _insertText(letter)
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
      for (var rowIndex = 0; rowIndex < _myanmarRows.length; rowIndex++) {
        final row = _myanmarRows[rowIndex];
        rowWidgets.add(
          fixedRow([
            for (final character in row) letterKey(character, myanmar: true),
            if (rowIndex == _myanmarRows.length - 1) backspaceKey(),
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
            width: 58,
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
            label: '.',
            fontSize: 23,
            background: keyColor,
            foreground: keyForeground,
            onTap: () => _insertText('.'),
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
    super.key,
  });

  final String? label;
  final IconData? icon;
  final double fontSize;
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
