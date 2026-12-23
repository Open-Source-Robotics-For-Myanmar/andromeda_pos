import 'package:andromeda_pos/theme.dart';
import 'package:andromeda_pos/widgets/floating_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

Widget _testApp({
  MemoryJsonStorage? preferences,
  required TextEditingController controller,
  int maxLines = 1,
}) {
  return MaterialApp(
    theme: buildPosTheme(),
    builder: (context, child) => FloatingKeyboardHost(
      preferences: preferences,
      child: child ?? const SizedBox.shrink(),
    ),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            TextField(
              key: const Key('test-field'),
              controller: controller,
              maxLines: maxLines,
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _openKeyboard(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('test-field')));
  await tester.pump();
  expect(find.byKey(const Key('floating-keyboard')), findsOneWidget);
}

Future<void> _tapKey(WidgetTester tester, String keyId) async {
  await tester.tap(find.byKey(Key('key-$keyId')));
  await tester.pump();
}

void main() {
  testWidgets('floating keyboard appears on focus and types English text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_testApp(controller: controller));

    expect(find.byKey(const Key('floating-keyboard')), findsNothing);
    await _openKeyboard(tester);

    final languageToggle = find.byKey(const Key('key-language-toggle'));
    expect(find.byIcon(Icons.language_rounded), findsOneWidget);
    expect(tester.getSize(languageToggle), const Size(40, 40));
    expect(
      tester.getRect(languageToggle).left,
      lessThan(tester.getRect(find.text('English').first).left),
    );
    await _tapKey(tester, 'language-toggle');
    expect(find.byKey(const Key('myanmar-r1c1')), findsOneWidget);
    expect(find.byIcon(Icons.language_rounded), findsOneWidget);
    await _tapKey(tester, 'language-toggle');

    await _tapKey(tester, 'q');
    expect(controller.text, 'q');

    await _tapKey(tester, 'shift');
    await _tapKey(tester, 'w');
    await _tapKey(tester, 'e');
    expect(controller.text, 'qWe');

    await _tapKey(tester, 'space');
    await _tapKey(tester, 'symbols-toggle');
    expect(find.byKey(const Key('key-symbol-1')), findsOneWidget);
    await _tapKey(tester, 'symbol-1');
    await _tapKey(tester, 'symbol-2');
    expect(controller.text, 'qWe 12');

    await _tapKey(tester, 'symbols-toggle');
    await _tapKey(tester, 'backspace');
    expect(controller.text, 'qWe 1');
    await _tapKey(tester, 'period');
    expect(controller.text, 'qWe 1.');

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(find.byKey(const Key('floating-keyboard')), findsNothing);
  });

  testWidgets(
    'Myanmar layout inserts Unicode and backspace removes one code unit',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_testApp(controller: controller));
      await _openKeyboard(tester);

      await tester.tap(find.byKey(const Key('key-language-toggle')));
      await tester.pump();
      expect(find.byKey(const Key('key-က')), findsOneWidget);
      expect(find.byKey(const Key('key-symbol-1')), findsNothing);
      expect(find.byKey(const Key('myanmar-r1c1')), findsOneWidget);
      expect(find.byKey(const Key('myanmar-r3c7')), findsOneWidget);
      const normalRows = [
        ['ဆ', 'တ', 'န', 'မ', 'အ', 'ပ', 'က', 'င', 'သ', 'စ', 'ဟ'],
        ['ေ', 'ျ', 'ိ', '်', 'ါ', '့', 'ြ', 'ု', 'ူ', 'း', 'ဒ'],
        ['ဖ', 'ထ', 'ခ', 'လ', 'ဘ', 'ည', 'ာ', 'ယ', 'ရ', 'ဝ'],
        ['ဂ', 'ဟ', 'ဥ', 'ဦ', '၎', '၏', '၌', '၍'],
      ];
      for (var row = 0; row < normalRows.length; row++) {
        for (var column = 0; column < normalRows[row].length; column++) {
          final key = find.byKey(Key('myanmar-r${row + 1}c${column + 1}'));
          expect(
            find.descendant(
              of: key,
              matching: find.text(normalRows[row][column]),
            ),
            findsOneWidget,
          );
        }
      }
      expect(find.text('1'), findsOneWidget);
      expect(find.byKey(const Key('key-emoji')), findsOneWidget);
      expect(find.byKey(const Key('key-language-toggle')), findsOneWidget);
      expect(find.byIcon(Icons.language_rounded), findsOneWidget);
      expect(find.byKey(const Key('key-space')), findsOneWidget);
      expect(
        tester
            .widget<Material>(find.byKey(const Key('floating-keyboard')))
            .color,
        const Color(0xFF263238),
      );

      for (final key in ['မ', 'ြ', 'န', '်', 'မ', 'ာ']) {
        await _tapKey(tester, key);
      }
      expect(controller.text, 'မြန်မာ');

      await _tapKey(tester, 'backspace');
      expect(controller.text, 'မြန်မ');

      controller.value = const TextEditingValue(
        text: 'က္က',
        selection: TextSelection.collapsed(offset: 3),
      );
      await tester.pump();
      await _tapKey(tester, 'backspace');
      expect(controller.text, 'က္');

      controller.value = const TextEditingValue(
        text: 'င်္က',
        selection: TextSelection.collapsed(offset: 4),
      );
      await tester.pump();
      await _tapKey(tester, 'backspace');
      expect(controller.text, 'င်္');

      controller.value = const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
      await tester.pump();
      for (final key in ['က', 'ျ', 'ာ']) {
        await _tapKey(tester, key);
      }
      expect(controller.text, 'ကျာ');
      await _tapKey(tester, 'space');
      expect(controller.text, 'ကျာ ');

      await tester.tap(find.byKey(const Key('key-language-toggle')));
      await tester.pump();
      expect(find.byKey(const Key('key-q')), findsOneWidget);
    },
  );

  testWidgets(
    'Myanmar prebase vowel reorders around selection and backspace deletes one code unit',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_testApp(controller: controller));
      await _openKeyboard(tester);
      await tester.tap(find.byKey(const Key('key-language-toggle')));
      await tester.pumpAndSettle();
      controller.value = const TextEditingValue(
        text: 'AxyZ',
        selection: TextSelection(baseOffset: 1, extentOffset: 3),
      );
      await tester.pump();

      for (final key in ['ေ', 'က', 'ျ', 'ာ']) {
        await _tapKey(tester, key);
      }
      expect(controller.text, 'AကျောZ');
      expect(controller.selection.baseOffset, 5);

      await _tapKey(tester, 'backspace');
      expect(controller.text, 'AကျေZ');
      expect(controller.selection.baseOffset, 4);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('floating keyboard can be dragged, minimized, and restored', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_testApp(controller: controller));
    await _openKeyboard(tester);

    final panel = find.byKey(const Key('floating-keyboard'));
    final handle = find.byKey(const Key('keyboard-drag-handle'));
    final initial = tester.getRect(panel);

    await tester.drag(handle, const Offset(60, -120));
    await tester.pumpAndSettle();
    final moved = tester.getRect(panel);
    expect(moved.left, closeTo(initial.left + 60, 1));
    expect(moved.top, closeTo(initial.top - 120, 1));

    await tester.drag(handle, const Offset(5000, 5000));
    await tester.pumpAndSettle();
    final clampedBottomRight = tester.getRect(panel);
    expect(clampedBottomRight.right, lessThanOrEqualTo(1100));
    expect(clampedBottomRight.bottom, lessThanOrEqualTo(800));

    await tester.drag(handle, const Offset(-5000, -5000));
    await tester.pumpAndSettle();
    final clampedTopLeft = tester.getRect(panel);
    expect(clampedTopLeft.left, greaterThanOrEqualTo(0));
    expect(clampedTopLeft.top, greaterThanOrEqualTo(0));

    await tester.tap(find.byKey(const Key('keyboard-minimize')));
    await tester.pump();
    expect(panel, findsNothing);
    expect(find.byKey(const Key('keyboard-restore-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('keyboard-restore-button')));
    await tester.pump();
    expect(panel, findsOneWidget);

    // Tapping the keyboard must not remove focus from the text field.
    await _tapKey(tester, 'q');
    expect(controller.text, 'q');

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(panel, findsNothing);
    expect(find.byKey(const Key('keyboard-restore-button')), findsNothing);
  });

  testWidgets('keyboard inserts at selection and Enter adds a newline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_testApp(controller: controller, maxLines: 3));
    await _openKeyboard(tester);

    controller.value = const TextEditingValue(
      text: 'Hello world',
      selection: TextSelection(baseOffset: 6, extentOffset: 11),
    );
    await tester.pump();
    await _tapKey(tester, 'q');
    expect(controller.text, 'Hello q');

    controller.value = const TextEditingValue(
      text: 'Hello q',
      selection: TextSelection.collapsed(offset: 5),
    );
    await tester.pump();
    await _tapKey(tester, 'symbols-toggle');
    await _tapKey(tester, 'symbol-!');
    expect(controller.text, 'Hello! q');

    await _tapKey(tester, 'symbols-toggle');
    await _tapKey(tester, 'enter');
    expect(controller.text, 'Hello!\n q');

    await _tapKey(tester, 'w');
    expect(controller.text, 'Hello!\nw q');
  });

  testWidgets('keyboard fits the 1024x600 device in both languages', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_testApp(controller: controller));
    await _openKeyboard(tester);

    final panel = find.byKey(const Key('floating-keyboard'));
    final englishRect = tester.getRect(panel);
    expect(englishRect.left, greaterThanOrEqualTo(0));
    expect(englishRect.top, greaterThanOrEqualTo(0));
    expect(englishRect.right, lessThanOrEqualTo(1024));
    expect(englishRect.bottom, lessThanOrEqualTo(600));

    await tester.tap(find.byKey(const Key('key-language-toggle')));
    await tester.pump();
    final myanmarRect = tester.getRect(panel);
    expect(myanmarRect.left, greaterThanOrEqualTo(0));
    expect(myanmarRect.top, greaterThanOrEqualTo(0));
    expect(myanmarRect.right, lessThanOrEqualTo(1024));
    expect(myanmarRect.bottom, lessThanOrEqualTo(600));
    expect(myanmarRect.height, greaterThan(englishRect.height));
    expect(find.byKey(const Key('key-က')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Myanmar shift, long press and visual order produce Unicode', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_testApp(controller: controller));
    await _openKeyboard(tester);
    await tester.tap(find.byKey(const Key('key-language-toggle')));
    await tester.pumpAndSettle();
    for (final key in ['ေ', 'က', 'ျ', 'ာ', 'င', '်', 'း']) {
      await _tapKey(tester, key);
    }
    expect(controller.text, 'ကျောင်း');
    await tester.longPress(find.byKey(const Key('key-ဆ')));
    await tester.pumpAndSettle();
    expect(controller.text, 'ကျောင်းဈ');
    await _tapKey(tester, 'shift');
    expect(find.byKey(const Key('myanmar-r1c1')), findsOneWidget);
    const shiftedRows = [
      ['ဈ', 'တ', 'ဏ', 'မ', 'ဣ', 'ပ', 'က', 'င', 'သ', 'စ', 'ဩ'],
      ['ဗ', 'ှ', 'ီ', '္', 'ွ', 'ံ', 'ဲ', 'ု', 'ူ', 'း', 'ဓ'],
      ['ဇ', 'ဌ', 'ဃ', 'ဠ', 'ဗ', 'ဉ', 'ဦ', 'ယ', 'ဎ', 'ဝ'],
      ['ဂ', 'ဋ', 'ဍ', 'ဎ', 'ဧ', 'ဪ', 'ဿ', 'ဣ'],
    ];
    for (var row = 0; row < shiftedRows.length; row++) {
      for (var column = 0; column < shiftedRows[row].length; column++) {
        final key = find.byKey(Key('myanmar-r${row + 1}c${column + 1}'));
        expect(
          find.descendant(
            of: key,
            matching: find.text(shiftedRows[row][column]),
          ),
          findsOneWidget,
        );
      }
    }
    await tester.tap(find.byKey(const Key('key-symbols-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('key-symbol-၁')), findsOneWidget);
    expect(find.byKey(const Key('key-symbol-၀')), findsOneWidget);
    expect(find.byKey(const Key('key-symbol-ကျပ်')), findsOneWidget);
    expect(find.byKey(const Key('key-symbols-toggle')), findsOneWidget);
    expect(find.byKey(const Key('key-symbol-space')), findsOneWidget);
    expect(find.byKey(const Key('key-symbol-period')), findsOneWidget);
    expect(find.byKey(const Key('key-backspace')), findsOneWidget);
    await _tapKey(tester, 'symbols-toggle');
    await _tapKey(tester, 'language-toggle');
    expect(find.byKey(const Key('key-q')), findsOneWidget);
  });

  testWidgets('Myanmar key press shows and dismisses a clean preview', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_testApp(controller: controller));
    await _openKeyboard(tester);
    await tester.tap(find.byKey(const Key('key-language-toggle')));
    await tester.pump();

    final key = find.byKey(const Key('myanmar-r1c7'));
    final gesture = await tester.startGesture(tester.getCenter(key));
    await tester.pump();
    final preview = find.byKey(const Key('myanmar-key-preview'));
    expect(preview, findsOneWidget);
    expect(
      find.descendant(of: preview, matching: find.text('က')),
      findsOneWidget,
    );

    await gesture.up();
    await tester.pump();
    expect(preview, findsNothing);
    expect(controller.text, 'က');
  });

  testWidgets(
    'resized panel survives host restart and avoids newly focused fields',
    (tester) async {
      final preferences = MemoryJsonStorage();
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final panel = find.byKey(const Key('floating-keyboard'));
      await tester.pumpWidget(
        _testApp(controller: controller, preferences: preferences),
      );
      await _openKeyboard(tester);
      final initial = tester.getSize(panel);
      final initialKeyHeight = tester
          .getRect(find.byKey(const Key('key-q')))
          .height;
      await tester.drag(
        find.byKey(const Key('keyboard-resize-handle')),
        const Offset(80, -50),
      );
      await tester.pumpAndSettle();
      final changed = tester.getSize(panel);
      expect(changed.width, greaterThan(initial.width));
      expect(changed.height, greaterThan(initial.height));
      expect(
        tester.getRect(find.byKey(const Key('key-q'))).height,
        greaterThan(initialKeyHeight),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) =>
              FloatingKeyboardHost(preferences: preferences, child: child!),
          home: const Scaffold(
            body: Column(
              children: [
                TextField(key: Key('test-field')),
                Spacer(),
                TextField(key: Key('low-field')),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _openKeyboard(tester);
      await tester.pumpAndSettle();
      expect(tester.getSize(panel), changed);
      final low = find.byKey(const Key('low-field'));
      await tester.showKeyboard(low);
      await tester.pumpAndSettle();
      expect(tester.getRect(panel).overlaps(tester.getRect(low)), isFalse);
      expect(tester.getSize(panel), changed);
      await tester.showKeyboard(find.byKey(const Key('test-field')));
      await tester.pumpAndSettle();
      expect(
        tester
            .getRect(panel)
            .overlaps(tester.getRect(find.byKey(const Key('test-field')))),
        isFalse,
      );
    },
  );

  testWidgets('phone width and minimum keyboard size fit Myanmar keys', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_testApp(controller: controller));
    await _openKeyboard(tester);
    await tester.tap(find.byKey(const Key('key-language-toggle')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('keyboard-resize-handle')),
      const Offset(-400, 400),
    );
    await tester.pumpAndSettle();
    await _tapKey(tester, 'မ');
    expect(controller.text, 'မ');
    final rect = tester.getRect(find.byKey(const Key('floating-keyboard')));
    expect(rect.right, lessThanOrEqualTo(320));
    expect(rect.bottom, lessThanOrEqualTo(568));
  });
}
