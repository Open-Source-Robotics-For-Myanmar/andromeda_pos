import 'package:material_ui/material_ui.dart';

const _gboardPanelColor = Color(0xFF263238);
const _gboardKeyColor = Color(0xFF3F4A50);
const _gboardForegroundColor = Color(0xFFE1E6E8);
const _gboardAccentColor = Color(0xFF80CBC4);
const _gboardAccentForegroundColor = Color(0xFF102522);

/// A numeric input surface. Its character keys emit ASCII digits only.
class NumberKeyboardPanel extends StatelessWidget {
  const NumberKeyboardPanel({
    required this.onDigit,
    required this.onBackspace,
    required this.onDone,
    required this.onHide,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onResizeStart,
    required this.onResizeUpdate,
    super.key,
  });
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace, onDone, onHide, onDragEnd;
  final GestureDragStartCallback onDragStart, onResizeStart;
  final GestureDragUpdateCallback onDragUpdate, onResizeUpdate;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final rowHeight = ((constraints.maxHeight - 12 - 48) / 4).clamp(
        0.0,
        double.infinity,
      );
      final keyHeight = (rowHeight - 6).clamp(0.0, 48.0);
      return TextFieldTapRegion(
        child: ExcludeFocus(
          child: Material(
            key: const Key('floating-number-pad'),
            elevation: 12,
            color: _gboardPanelColor,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            key: const Key('number-pad-drag'),
                            behavior: HitTestBehavior.opaque,
                            onPanStart: onDragStart,
                            onPanUpdate: onDragUpdate,
                            onPanEnd: (_) => onDragEnd(),
                            onPanCancel: onDragEnd,
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.drag_indicator,
                                  color: _gboardForegroundColor,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Numbers',
                                  style: TextStyle(
                                    color: _gboardForegroundColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Semantics(
                          label: 'Hide number pad',
                          button: true,
                          child: IconButton(
                            key: const Key('number-pad-hide'),
                            onPressed: onHide,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
                            ),
                            icon: const Icon(
                              Icons.keyboard_hide_outlined,
                              size: 20,
                              color: _gboardForegroundColor,
                            ),
                          ),
                        ),
                        GestureDetector(
                          key: const Key('number-pad-resize'),
                          behavior: HitTestBehavior.opaque,
                          onPanStart: onResizeStart,
                          onPanUpdate: onResizeUpdate,
                          onPanEnd: (_) => onDragEnd(),
                          onPanCancel: onDragEnd,
                          child: Semantics(
                            label: 'Resize number pad',
                            button: true,
                            child: const SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.open_in_full,
                                size: 18,
                                color: _gboardForegroundColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final row in const [
                    ['7', '8', '9'],
                    ['4', '5', '6'],
                    ['1', '2', '3'],
                    ['backspace', '0', 'done'],
                  ])
                    Expanded(
                      child: Row(
                        children: [
                          for (final key in row)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: FilledButton(
                                  key: Key('number-key-$key'),
                                  style: FilledButton.styleFrom(
                                    minimumSize: Size(48, keyHeight),
                                    padding: EdgeInsets.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    backgroundColor: key == 'done'
                                        ? _gboardAccentColor
                                        : _gboardKeyColor,
                                    foregroundColor: key == 'done'
                                        ? _gboardAccentForegroundColor
                                        : _gboardForegroundColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                  ),
                                  onPressed: key == 'backspace'
                                      ? onBackspace
                                      : key == 'done'
                                      ? onDone
                                      : () => onDigit(key),
                                  child: key == 'backspace'
                                      ? const Icon(Icons.backspace_outlined)
                                      : key == 'done'
                                      ? const Icon(Icons.check)
                                      : Text(
                                          key,
                                          style: const TextStyle(fontSize: 24),
                                        ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
