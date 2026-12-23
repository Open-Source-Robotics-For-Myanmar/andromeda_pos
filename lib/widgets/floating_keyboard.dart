import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/pos_repository.dart';
import 'number_keyboard_panel.dart';
import 'keyboard_preferences_stub.dart'
    if (dart.library.io) 'keyboard_preferences_io.dart'
    as keyboard_prefs;

/// Languages offered by the in-app floating keyboard.
enum KeyboardLanguage { english, myanmar }

enum _KeyboardPage { letters, symbols }

const _englishRow1 = <String>['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'];
const _englishRow2 = <String>['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'];
const _englishRow3 = <String>['z', 'x', 'c', 'v', 'b', 'n', 'm'];
const _myanmarSymbolRows = <List<String>>[
  ['၁', '၂', '၃', '၄', '၅', '၆', '၇', '၈', '၉', '၀'],
  ['@', '#', 'ကျပ်', '_', '&', '-', '+', '(', ')', '/'],
  ['=', '*', '"', "'", ':', ';', '!', '?', '၊', '။'],
];

/// Gboard Myanmar keys are paired by physical/logical key id. Compound
/// shifted forms are explicit Unicode code-point sequences, never inferred
/// from a row index.
class _MyanmarKeySpec {
  const _MyanmarKeySpec(this.id, this.normal, this.shifted)
    : alternate = shifted,
      numberHint = null;
  const _MyanmarKeySpec.withHint(
    this.id,
    this.normal,
    this.shifted,
    this.numberHint,
  ) : alternate = shifted;

  final String id;
  final List<int> normal;
  final List<int> shifted;
  final List<int> alternate;
  final String? numberHint;

  String text(bool shift) => String.fromCharCodes(shift ? shifted : normal);
  String get alternateText => String.fromCharCodes(alternate);
}

const _myanmarKeyRows = <List<_MyanmarKeySpec>>[
  [
    _MyanmarKeySpec.withHint('r1c1', [0x1006], [0x1008], '1'),
    _MyanmarKeySpec.withHint('r1c2', [0x1010], [0x1010], '2'),
    _MyanmarKeySpec.withHint('r1c3', [0x1014], [0x100F], '3'),
    _MyanmarKeySpec.withHint('r1c4', [0x1019], [0x1019], '4'),
    _MyanmarKeySpec.withHint('r1c5', [0x1021], [0x1023], '5'),
    _MyanmarKeySpec.withHint('r1c6', [0x1015], [0x1015], '6'),
    _MyanmarKeySpec.withHint('r1c7', [0x1000], [0x1000], '7'),
    _MyanmarKeySpec.withHint('r1c8', [0x1004], [0x1004], '8'),
    _MyanmarKeySpec.withHint('r1c9', [0x101E], [0x101E], '9'),
    _MyanmarKeySpec.withHint('r1c10', [0x1005], [0x1005], '0'),
    _MyanmarKeySpec('r1c11', [0x101F], [0x1029]),
  ],
  [
    _MyanmarKeySpec('r2c1', [0x1031], [0x1017]),
    _MyanmarKeySpec('r2c2', [0x103B], [0x103E]),
    _MyanmarKeySpec('r2c3', [0x102D], [0x102E]),
    _MyanmarKeySpec('r2c4', [0x103A], [0x1039]),
    _MyanmarKeySpec('r2c5', [0x102B], [0x103D]),
    _MyanmarKeySpec('r2c6', [0x1037], [0x1036]),
    _MyanmarKeySpec('r2c7', [0x103C], [0x1032]),
    _MyanmarKeySpec('r2c8', [0x102F], [0x102F]),
    _MyanmarKeySpec('r2c9', [0x1030], [0x1030]),
    _MyanmarKeySpec('r2c10', [0x1038], [0x1038]),
    _MyanmarKeySpec('r2c11', [0x1012], [0x1013]),
  ],
  [
    _MyanmarKeySpec('r3c1', [0x1016], [0x1007]),
    _MyanmarKeySpec('r3c2', [0x1011], [0x100C]),
    _MyanmarKeySpec('r3c3', [0x1001], [0x1003]),
    _MyanmarKeySpec('r3c4', [0x101C], [0x1020]),
    _MyanmarKeySpec('r3c5', [0x1018], [0x1017]),
    _MyanmarKeySpec('r3c6', [0x100A], [0x1009]),
    _MyanmarKeySpec('r3c7', [0x102C], [0x1026]),
    _MyanmarKeySpec('r3c8', [0x101A], [0x101A]),
    _MyanmarKeySpec('r3c9', [0x101B], [0x100E]),
    _MyanmarKeySpec('r3c10', [0x101D], [0x101D]),
  ],
  [
    _MyanmarKeySpec('r4c1', [0x1002], [0x1002]),
    _MyanmarKeySpec('r4c2', [0x101F], [0x100B]),
    _MyanmarKeySpec('r4c3', [0x1025], [0x100D]),
    _MyanmarKeySpec('r4c4', [0x1026], [0x100E]),
    _MyanmarKeySpec('r4c5', [0x104E], [0x1027]),
    _MyanmarKeySpec('r4c6', [0x104F], [0x102A]),
    _MyanmarKeySpec('r4c7', [0x104C], [0x103F]),
    _MyanmarKeySpec('r4c8', [0x104D], [0x1023]),
  ],
];

const _symbolRow1 = <String>['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];
const _symbolRow2 = <String>['၁', '၂', '၃', '၄', '၅', '၆', '၇', '၈', '၉', '၀'];
const _symbolRow3 = <String>['-', '_', '@', '+', '(', ')', '/', '*', '&', '္'];
const _symbolRow4 = <String>['။', '၊', '.', ',', ':', ';', '!', '?', '%'];

const _keyboardFallback = <String>['NotoSansMyanmar'];
const _gboardPanel = Color(0xFF263238);
const _gboardKey = Color(0xFF3F4A50);
const _gboardSpecialKey = Color(0xFF303A40);
const _gboardForeground = Color(0xFFE1E6E8);
const _gboardAccent = Color(0xFF80CBC4);
const _gboardAccentForeground = Color(0xFF102522);

const double _toolbarHeight = 48;
const double _toolbarGap = 6;
const double _bottomGap = 6;
const double _bottomRowHeight = 48;
const double _rowGap = 4;
const double _keyGap = 4;
const double _sidePadding = 8;
const double _topPadding = 4;
const double _bottomPadding = 8;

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
  Size? _numberSize;
  Offset? _numberPosition;
  bool _numberManuallyPositioned = false;
  bool get _numberMode =>
      _field?.widget.keyboardType.index == TextInputType.number.index ||
      _field?.widget.keyboardType == TextInputType.phone;
  bool get _myanmarSymbolPage =>
      _language == KeyboardLanguage.myanmar && _page == _KeyboardPage.symbols;
  double get _panelChrome =>
      _toolbarHeight +
      _toolbarGap +
      _topPadding +
      _bottomPadding +
      (_myanmarSymbolPage ? 0 : _bottomGap + _bottomRowHeight);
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
  String? _pressedKeyPreview;
  Offset? _pressedKeyPreviewOffset;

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
      final numberWidth = number('numberWidth'),
          numberHeight = number('numberHeight');
      final numberX = number('numberX'), numberY = number('numberY');
      _enabled.removeListener(_onEnabledChanged);
      _enabled.value = prefs['enabled'] != false;
      _enabled.addListener(_onEnabledChanged);
      setState(() {
        if (numberWidth != null &&
            numberHeight != null &&
            numberWidth > 0 &&
            numberHeight > 0) {
          _numberSize = Size(numberWidth, numberHeight);
        }
        if (numberX != null && numberY != null) {
          _numberPosition = Offset(numberX, numberY);
        }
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
      'numberWidth': _numberSize?.width,
      'numberHeight': _numberSize?.height,
      'numberX': _numberPosition?.dx,
      'numberY': _numberPosition?.dy,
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
      _numberManuallyPositioned = false;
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
    if (_numberMode && !RegExp(r'^[0-9]+$').hasMatch(text)) return;
    final state = _focusedEditable();
    if (state == null) return;
    final value = state.textEditingValue;
    final selection = value.selection;
    final length = value.text.length;
    final start = selection.isValid ? selection.start.clamp(0, length) : length;
    final end = selection.isValid ? selection.end.clamp(start, length) : length;
    var updatedText = value.text.replaceRange(start, end, '');
    var cursor = start;
    var pendingE = selection.isValid && selection.isCollapsed
        ? _pendingE
        : null;
    if (pendingE != cursor ||
        cursor == 0 ||
        value.text.substring(cursor - 1, cursor) != 'ေ') {
      pendingE = null;
    }

    for (final rune in text.runes) {
      final character = String.fromCharCode(rune);
      final beforeRunes = updatedText.substring(0, cursor).runes.toList();

      if (pendingE == cursor &&
          beforeRunes.isNotEmpty &&
          beforeRunes.last == 0x1031 &&
          _isMyanmarBase(rune)) {
        // The prebase vowel is stored after its consonant in Unicode.
        updatedText = updatedText.replaceRange(
          cursor - 1,
          cursor,
          '$characterေ',
        );
        cursor += character.length;
        pendingE = null;
        continue;
      }

      if (beforeRunes.length >= 2 &&
          beforeRunes.last == 0x1031 &&
          _isMyanmarBaseOrMedial(beforeRunes[beforeRunes.length - 2]) &&
          _isMyanmarMedial(rune)) {
        updatedText = updatedText.replaceRange(
          cursor - 1,
          cursor,
          '$characterေ',
        );
        cursor += character.length;
        pendingE = null;
        continue;
      }

      updatedText = updatedText.replaceRange(cursor, cursor, character);
      cursor += character.length;
      if (rune == 0x1031 &&
          (beforeRunes.isEmpty || !_isMyanmarBaseOrMedial(beforeRunes.last))) {
        pendingE = cursor;
      } else {
        pendingE = null;
      }
    }
    _pendingE = pendingE;
    _setEditingValue(state, updatedText, cursor);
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
    final deleteStart = start - 1;
    _setEditingValue(
      state,
      text.replaceRange(deleteStart, start, ''),
      deleteStart,
    );
  }

  static bool _isMyanmarBase(int rune) =>
      (rune >= 0x1000 && rune <= 0x102A) || rune == 0x103F;

  static bool _isMyanmarMedial(int rune) => rune >= 0x103B && rune <= 0x103E;

  static bool _isMyanmarBaseOrMedial(int rune) =>
      _isMyanmarBase(rune) || _isMyanmarMedial(rune);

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
    setState(() {
      if (_numberMode) {
        _numberPosition = next;
        _numberManuallyPositioned = true;
      } else {
        _position = next;
      }
    });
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
    final minimumHeight =
        (_numberMode
                ? 12 + 48 + 4 * 48
                : _panelChrome + (_rowCount - 1) * _rowGap + _rowCount * 48)
            .toDouble();
    final heightFraction = .84;
    final maxHeight = math.min(
      screen.height,
      math.max(minimumHeight, screen.height * heightFraction),
    );
    final minHeight = math.min(minimumHeight, maxHeight).toDouble();
    return Size(
      size.width.clamp(math.min(288.0, maxWidth), maxWidth),
      size.height.clamp(minHeight, maxHeight).toDouble(),
    );
  }

  void _resize(DragUpdateDetails details) {
    final delta = details.globalPosition - _dragStartGlobal;
    final size = _fitSize(
      Size(_resizeStart.width + delta.dx, _resizeStart.height - delta.dy),
      _lastScreenSize,
    );
    setState(() {
      if (_numberMode) {
        _numberSize = size;
      } else {
        _preferredSize = size;
      }
      final nextPosition = _clampPosition(
        _resizeOrigin - Offset(0, size.height),
        _lastScreenSize,
        size,
      );
      if (_numberMode) {
        _numberPosition = nextPosition;
        _numberManuallyPositioned = true;
      } else {
        _position = nextPosition;
      }
    });
  }

  // Automatic movement is temporary. Only a manual drag changes the saved anchor.
  Rect _placePanel(Size screen, Size size) {
    final field = _fieldRect;
    final anchor = _numberMode && field != null && !_numberManuallyPositioned
        ? _numberPanelAnchor(field, screen, size)
        : (_numberMode ? _numberPosition : _position) ??
              Offset(
                _numberMode
                    ? screen.width - size.width - 12
                    : (screen.width - size.width) * .16,
                screen.height - size.height - 12,
              );
    final preferred = _clampPosition(anchor, screen, size);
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

  Offset _numberPanelAnchor(Rect field, Size screen, Size panel) {
    final left = field.left - panel.width - 8;
    final right = field.right + 8;
    final center = field.center.dx - panel.width / 2;
    final below = field.bottom + 8;
    final above = field.top - panel.height - 8;
    final centeredY = field.center.dy - panel.height / 2;
    final saleQuantity =
        _field?.widget.focusNode.debugLabel == 'pos-sale-quantity';
    final candidates = saleQuantity
        ? [
            Offset(center, below),
            Offset(left, below),
            Offset(right, below),
            Offset(center, above),
            Offset(left, above),
            Offset(right, above),
          ]
        : [
            Offset(left, below),
            Offset(right, below),
            Offset(center, below),
            Offset(left, above),
            Offset(right, above),
            Offset(center, above),
          ];
    candidates.addAll([Offset(left, centeredY), Offset(right, centeredY)]);
    for (final candidate in candidates) {
      final position = _clampPosition(candidate, screen, panel);
      if (!(position & panel).overlaps(field)) return position;
    }
    return _clampPosition(candidates.first, screen, panel);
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
          final showKeyboard =
              validScreen &&
              _enabled.value &&
              _field != null &&
              (!_numberMode || _fieldRect != null);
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
          final preferred = _numberMode
              ? (_numberSize ??
                    Size(
                      math.min(440, screen.width * .46),
                      screen.height * .62,
                    ))
              : (_preferredSize ??
                    Size(
                      math.min(960, screen.width - 16),
                      rows == 4 ? 480 : 400,
                    ));
          final rect = _placePanel(screen, _fitSize(preferred, screen));
          final panelSize = rect.size;
          final position = rect.topLeft;
          final keyWidth =
              (panelSize.width - _sidePadding * 2 - _keyGap * 9) / 10;
          final keyHeight =
              (panelSize.height - _panelChrome - (rows - 1) * _rowGap) / rows;
          final keyButtonHeight = keyHeight;
          _currentPosition = position;
          _lastScreenSize = screen;
          _lastPanelSize = panelSize;

          return Stack(
            fit: StackFit.expand,
            children: [
              widget.child,
              if (_numberMode)
                Positioned(
                  left: position.dx,
                  top: position.dy,
                  width: panelSize.width,
                  height: panelSize.height,
                  child: NumberKeyboardPanel(
                    onDigit: _insertText,
                    onBackspace: _backspace,
                    onDone: _submit,
                    onHide: () => FocusManager.instance.primaryFocus?.unfocus(),
                    onDragStart: _handleDragStart,
                    onDragUpdate: _handleDragUpdate,
                    onDragEnd: _handleDragEnd,
                    onResizeStart: _resizeStartDrag,
                    onResizeUpdate: _resize,
                  ),
                )
              else
                _buildPanel(
                  context,
                  position: position,
                  panelSize: panelSize,
                  keyWidth: keyWidth,
                  keyHeight: keyHeight,
                  keyButtonHeight: keyButtonHeight,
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
    required double keyButtonHeight,
  }) {
    final myanmar = _language == KeyboardLanguage.myanmar;
    final panelColor = _gboardPanel;
    final specialKeyColor = _gboardSpecialKey;
    final keyColor = _gboardKey;
    final keyForeground = _gboardForeground;
    final specialForeground = keyForeground;

    void showMyanmarPreview(String text, Offset globalPosition) {
      final local =
          globalPosition - position - const Offset(_sidePadding, _topPadding);
      setState(() {
        _pressedKeyPreview = text.replaceAll('\u25CC', '');
        _pressedKeyPreviewOffset = Offset(
          (local.dx - 32).clamp(0, panelSize.width - _sidePadding * 2 - 64),
          (local.dy - 48).clamp(0, panelSize.height - _panelChrome - 44),
        );
      });
    }

    void hideMyanmarPreview() {
      if (_pressedKeyPreview == null) return;
      setState(() {
        _pressedKeyPreview = null;
        _pressedKeyPreviewOffset = null;
      });
    }

    Widget buildKey({
      required String keyId,
      required VoidCallback onTap,
      VoidCallback? onLongPress,
      String? label,
      IconData? icon,
      String? hint,
      double fontSize = 22,
      Color? background,
      Color? foreground,
      ValueChanged<Offset>? onPreview,
      VoidCallback? onPreviewEnd,
    }) {
      return _KeyboardKey(
        key: Key('key-$keyId'),
        label: label,
        icon: icon,
        hint: hint,
        fontSize: fontSize,
        background: background ?? keyColor,
        foreground: foreground ?? keyForeground,
        onTap: onTap,
        onLongPress: onLongPress,
        onPreview: onPreview,
        onPreviewEnd: onPreviewEnd,
      );
    }

    Widget englishKey(String letter) {
      final display = _shift ? letter.toUpperCase() : letter;
      return buildKey(
        keyId: letter,
        label: display,
        fontSize: 23,
        onTap: () => _typeEnglishLetter(letter),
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
      final rowKeyWidth = keys.length > 10
          ? (panelSize.width - _sidePadding * 2 - _keyGap * (keys.length - 1)) /
                keys.length
          : keyWidth;
      return SizedBox(
        height: keyHeight,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: _keyGap,
          children: [
            for (final key in keys)
              SizedBox(width: rowKeyWidth, height: keyButtonHeight, child: key),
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
    if (_myanmarSymbolPage) {
      rowWidgets.addAll([
        for (final row in _myanmarSymbolRows)
          fixedRow([for (final symbol in row) symbolKey(symbol)]),
        SizedBox(
          height: keyHeight,
          child: Row(
            spacing: _keyGap,
            children: [
              Expanded(
                flex: 15,
                child: SizedBox(
                  height: keyButtonHeight,
                  child: buildKey(
                    keyId: 'symbols-toggle',
                    label: 'ကခဂ',
                    fontSize: 15,
                    background: specialKeyColor,
                    onTap: _toggleSymbols,
                  ),
                ),
              ),
              Expanded(
                flex: 8,
                child: SizedBox(
                  height: keyButtonHeight,
                  child: buildKey(
                    keyId: 'symbol-comma',
                    label: ',',
                    onTap: () => _insertText(','),
                  ),
                ),
              ),
              Expanded(
                flex: 42,
                child: SizedBox(
                  height: keyButtonHeight,
                  child: buildKey(
                    keyId: 'symbol-space',
                    label: 'မြန်မာ',
                    fontSize: 15,
                    onTap: () => _insertText(' '),
                  ),
                ),
              ),
              Expanded(
                flex: 8,
                child: SizedBox(
                  height: keyButtonHeight,
                  child: buildKey(
                    keyId: 'symbol-period',
                    label: '.',
                    onTap: () => _insertText('.'),
                  ),
                ),
              ),
              Expanded(
                flex: 15,
                child: SizedBox(height: keyButtonHeight, child: backspaceKey()),
              ),
            ],
          ),
        ),
      ]);
    } else if (_page == _KeyboardPage.symbols) {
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
        fixedRow([for (final letter in _englishRow1) englishKey(letter)]),
        fixedRow([for (final letter in _englishRow2) englishKey(letter)]),
        SizedBox(
          height: keyHeight,
          child: Row(
            spacing: _keyGap,
            children: [
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: keyButtonHeight,
                  child: buildKey(
                    keyId: 'shift',
                    icon: Icons.keyboard_capslock_rounded,
                    background: _shift
                        ? (myanmar ? const Color(0xFF1A73E8) : _gboardAccent)
                        : specialKeyColor,
                    foreground: _shift
                        ? (myanmar ? Colors.white : _gboardAccentForeground)
                        : specialForeground,
                    onTap: _toggleShift,
                  ),
                ),
              ),
              for (final letter in _englishRow3)
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: keyButtonHeight,
                    child: englishKey(letter),
                  ),
                ),
              Expanded(
                flex: 3,
                child: SizedBox(height: keyButtonHeight, child: backspaceKey()),
              ),
            ],
          ),
        ),
      ]);
    } else {
      for (var i = 0; i < _myanmarKeyRows.length; i++) {
        final row = _myanmarKeyRows[i];
        final last = i == _myanmarKeyRows.length - 1;
        rowWidgets.add(
          fixedRow([
            if (last)
              buildKey(
                keyId: 'shift',
                icon: Icons.keyboard_capslock_rounded,
                background: _shift
                    ? (myanmar ? const Color(0xFF1A73E8) : _gboardAccent)
                    : specialKeyColor,
                foreground: _shift
                    ? (myanmar ? Colors.white : _gboardAccentForeground)
                    : specialForeground,
                onTap: _toggleShift,
              ),
            for (var j = 0; j < row.length; j++)
              _buildMyanmarKey(
                row[j],
                foreground: keyForeground,
                background: keyColor,
                onPreview: (offset) =>
                    showMyanmarPreview(row[j].text(_shift), offset),
                onPreviewEnd: hideMyanmarPreview,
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
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: _toolbarHeight,
                        child: _buildToolbar(context),
                      ),
                      const SizedBox(height: _toolbarGap),
                      for (
                        var index = 0;
                        index < rowWidgets.length;
                        index++
                      ) ...[
                        if (index > 0) const SizedBox(height: _rowGap),
                        rowWidgets[index],
                      ],
                      if (!_myanmarSymbolPage) ...[
                        const SizedBox(height: _bottomGap),
                        SizedBox(
                          height: _bottomRowHeight,
                          child: _buildBottomRow(
                            context,
                            keyColor: keyColor,
                            keyForeground: keyForeground,
                            specialKeyColor: specialKeyColor,
                            specialForeground: specialForeground,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (myanmar &&
                      _pressedKeyPreview != null &&
                      _pressedKeyPreviewOffset != null)
                    Positioned(
                      left: _pressedKeyPreviewOffset!.dx,
                      top: _pressedKeyPreviewOffset!.dy,
                      width: 64,
                      height: 44,
                      child: IgnorePointer(
                        child: Material(
                          key: const Key('myanmar-key-preview'),
                          color: Colors.white,
                          elevation: 5,
                          borderRadius: BorderRadius.circular(8),
                          child: Center(
                            child: Text(
                              _pressedKeyPreview!,
                              maxLines: 1,
                              style: const TextStyle(
                                fontFamilyFallback: _keyboardFallback,
                                fontSize: 24,
                                color: Color(0xFF1F1F1F),
                              ),
                            ),
                          ),
                        ),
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

  Widget _buildMyanmarKey(
    _MyanmarKeySpec keySpec, {
    required Color background,
    required Color foreground,
    required ValueChanged<Offset> onPreview,
    required VoidCallback onPreviewEnd,
  }) {
    final text = keySpec.text(_shift);
    return KeyedSubtree(
      key: ValueKey('myanmar-${keySpec.id}'),
      child: _KeyboardKey(
        key: Key('key-$text'),
        label: text,
        hint: keySpec.numberHint,
        fontSize: 21,
        background: background,
        foreground: foreground,
        onPreview: onPreview,
        onPreviewEnd: onPreviewEnd,
        onLongPress: _shift ? null : () => _insertText(keySpec.alternateText),
        onTap: () {
          _insertText(text);
          if (_shift) setState(() => _shift = false);
        },
      ),
    );
  }

  Widget _buildToolbar(BuildContext context) {
    final foreground = _gboardForeground;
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
          _ToolbarIconButton(
            key: const Key('key-language-toggle'),
            icon: Icons.language_rounded,
            foreground: foreground,
            buttonSize: 40,
            iconSize: 21,
            tooltip: _language == KeyboardLanguage.english
                ? 'Switch to Myanmar keyboard'
                : 'Switch to English keyboard',
            onTap: () => _setLanguage(
              _language == KeyboardLanguage.english
                  ? KeyboardLanguage.myanmar
                  : KeyboardLanguage.english,
            ),
          ),
          const SizedBox(width: 4),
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
                    color: foreground,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      _page == _KeyboardPage.symbols
                          ? '$languageLabel · ${_language == KeyboardLanguage.myanmar ? '?၁၂၃' : '?123'}'
                          : languageLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: foreground,
                        fontFamilyFallback: _keyboardFallback,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_language == KeyboardLanguage.myanmar)
            _ToolbarIconButton(
              key: const Key('key-emoji'),
              icon: Icons.emoji_emotions_outlined,
              foreground: foreground,
              onTap: () => _insertText('😊'),
            ),
          Container(
            key: const Key('keyboard-drag-handle'),
            width: MediaQuery.sizeOf(context).width < 360 ? 32 : 58,
            height: 22,
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.drag_indicator_rounded,
              size: 18,
              color: foreground,
            ),
          ),
          const SizedBox(width: 6),
          _ToolbarIconButton(
            key: const Key('keyboard-minimize'),
            icon: Icons.keyboard_hide_rounded,
            foreground: foreground,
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
                  color: _language == KeyboardLanguage.myanmar
                      ? const Color(0xFF1A73E8)
                      : _gboardAccent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomRow(
    BuildContext context, {
    required Color keyColor,
    required Color keyForeground,
    required Color specialKeyColor,
    required Color specialForeground,
  }) {
    final myanmar = _language == KeyboardLanguage.myanmar;
    if (myanmar) {
      final toggleLabel = _page == _KeyboardPage.symbols ? 'ကခဂ' : '?၁၂၃';
      final punctuation = _shift ? '၊' : ',';
      final period = _shift ? '။' : '.';
      return Row(
        spacing: _keyGap,
        children: [
          Expanded(
            flex: 15,
            child: _KeyboardKey(
              key: const Key('key-symbols-toggle'),
              label: toggleLabel,
              fontSize: 15,
              background: specialKeyColor,
              foreground: specialForeground,
              borderRadius: 24,
              onTap: _toggleSymbols,
            ),
          ),
          Expanded(
            flex: 8,
            child: _KeyboardKey(
              key: const Key('key-comma'),
              label: punctuation,
              background: specialKeyColor,
              foreground: specialForeground,
              onTap: () => _insertText(punctuation),
            ),
          ),
          Expanded(
            flex: 42,
            child: _KeyboardKey(
              key: const Key('key-space'),
              label: 'မြန်မာ',
              fontSize: 14,
              background: keyColor,
              foreground: keyForeground,
              borderRadius: 16,
              onTap: () => _insertText(' '),
            ),
          ),
          Expanded(
            flex: 8,
            child: _KeyboardKey(
              key: const Key('key-period'),
              label: period,
              background: specialKeyColor,
              foreground: specialForeground,
              onTap: () => _insertText(period),
            ),
          ),
          Expanded(
            flex: 14,
            child: _KeyboardKey(
              key: const Key('key-enter'),
              icon: Icons.keyboard_return_rounded,
              background: myanmar ? const Color(0xFF1A73E8) : _gboardAccent,
              foreground: myanmar ? Colors.white : _gboardAccentForeground,
              borderRadius: 24,
              onTap: _submit,
            ),
          ),
        ],
      );
    }
    final toggleLabel = _page == _KeyboardPage.symbols
        ? (_language == KeyboardLanguage.english ? 'ABC' : 'ကခ')
        : (myanmar ? '?၁၂' : '?123');
    final punctuation = myanmar ? '၊' : '.';
    final spaceLabel = myanmar ? 'မြန်မာ' : 'English';
    final action = _field?.widget.textInputAction;
    final actionIcon = action == TextInputAction.search
        ? Icons.search_rounded
        : action == TextInputAction.send
        ? Icons.send_rounded
        : Icons.keyboard_return_rounded;
    return Row(
      spacing: _keyGap,
      children: [
        Expanded(
          flex: 13,
          child: _KeyboardKey(
            key: const Key('key-symbols-toggle'),
            label: toggleLabel,
            fontSize: 14,
            background: specialKeyColor,
            foreground: specialForeground,
            borderRadius: 24,
            onTap: _toggleSymbols,
          ),
        ),
        Expanded(
          flex: 9,
          child: _KeyboardKey(
            key: const Key('key-emoji'),
            icon: Icons.emoji_emotions_outlined,
            background: specialKeyColor,
            foreground: specialForeground,
            borderRadius: 18,
            onTap: () => _insertText('😊'),
          ),
        ),
        Expanded(
          flex: 42,
          child: _KeyboardKey(
            key: const Key('key-space'),
            label: spaceLabel,
            fontSize: 14,
            background: keyColor,
            foreground: keyForeground,
            borderRadius: 16,
            onTap: () => _insertText(' '),
          ),
        ),
        Expanded(
          flex: 8,
          child: _KeyboardKey(
            key: const Key('key-period'),
            label: punctuation,
            fontSize: 23,
            background: specialKeyColor,
            foreground: specialForeground,
            borderRadius: 18,
            onTap: () => _insertText(punctuation),
          ),
        ),
        Expanded(
          flex: 14,
          child: _KeyboardKey(
            key: const Key('key-enter'),
            icon: actionIcon,
            background: myanmar ? const Color(0xFF1A73E8) : _gboardAccent,
            foreground: myanmar ? Colors.white : _gboardAccentForeground,
            borderRadius: 24,
            onTap: _submit,
          ),
        ),
      ],
    );
  }

  Widget _buildRestorePill(BuildContext context, Size screen) {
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
            color: _gboardPanel,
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
                      color: _gboardForeground,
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
                          color: _gboardForeground,
                          fontFamilyFallback: _keyboardFallback,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_up_rounded,
                      size: 20,
                      color: _gboardForeground,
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
    this.hint,
    this.fontSize = 22,
    this.borderRadius = 11,
    this.onLongPress,
    this.onPreview,
    this.onPreviewEnd,
    super.key,
  });

  final String? label;
  final IconData? icon;
  final String? hint;
  final double fontSize;
  final double borderRadius;
  final VoidCallback? onLongPress;
  final ValueChanged<Offset>? onPreview;
  final VoidCallback? onPreviewEnd;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final child = icon != null
        ? Icon(icon, size: 21, color: foreground)
        : Stack(
            alignment: Alignment.center,
            children: [
              Padding(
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
              ),
              if (hint != null)
                Positioned(
                  top: 2,
                  right: 4,
                  child: Text(
                    hint!,
                    style: TextStyle(
                      fontSize: 9,
                      height: 1,
                      color: foreground.withValues(alpha: .72),
                    ),
                  ),
                ),
            ],
          );
    return Listener(
      onPointerDown: onPreview == null
          ? null
          : (event) => onPreview!(event.position),
      onPointerMove: onPreview == null
          ? null
          : (event) => onPreview!(event.position),
      onPointerUp: onPreviewEnd == null ? null : (_) => onPreviewEnd!(),
      onPointerCancel: onPreviewEnd == null ? null : (_) => onPreviewEnd!(),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          canRequestFocus: false,
          borderRadius: BorderRadius.circular(borderRadius),
          splashColor: foreground.withValues(alpha: 0.12),
          highlightColor: foreground.withValues(alpha: 0.08),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.icon,
    required this.onTap,
    this.foreground = _gboardForeground,
    this.buttonSize = 28,
    this.iconSize = 17,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color foreground;
  final double buttonSize;
  final double iconSize;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        canRequestFocus: false,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox.square(
          dimension: buttonSize,
          child: Icon(icon, size: iconSize, color: foreground),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Semantics(label: tooltip, button: true, child: button);
  }
}
