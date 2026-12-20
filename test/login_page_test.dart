import 'package:andromeda_pos/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('creates a local owner, signs out, then signs in offline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = await createMemoryRepository();
    await tester.pumpWidget(AndromedaPosApp(repository: repository));
    await tester.pumpAndSettle();
    expect(find.text('Set up your POS'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('owner-name')), 'Cashier');
    await tester.enterText(find.byKey(const Key('owner-username')), 'counter');
    await tester.enterText(
      find.byKey(const Key('owner-email')),
      'cashier@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('owner-password')),
      'strong-pass-1',
    );
    await tester.enterText(
      find.byKey(const Key('owner-password-confirmation')),
      'strong-pass-1',
    );
    await _minimizeKeyboard(tester);
    await tester.ensureVisible(find.byKey(const Key('create-owner')));
    await tester.tap(find.byKey(const Key('create-owner')));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Good day, Cashier'), findsOneWidget);
    expect(await repository.list('users'), hasLength(1));

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.byKey(const Key('server-url')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('email')),
      'cashier@example.com',
    );
    await tester.enterText(find.byKey(const Key('password')), 'strong-pass-1');
    await _minimizeKeyboard(tester);
    await tester.tap(find.byKey(const Key('sign-in')));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Good day, Cashier'), findsOneWidget);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('email')), 'COUNTER');
    await tester.enterText(find.byKey(const Key('password')), 'strong-pass-1');
    await _minimizeKeyboard(tester);
    await tester.tap(find.byKey(const Key('sign-in')));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Good day, Cashier'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _minimizeKeyboard(WidgetTester tester) async {
  await tester.pumpAndSettle();
  final minimize = find.byKey(const Key('keyboard-minimize'));
  if (minimize.evaluate().isNotEmpty) {
    await tester.tap(minimize);
    await tester.pumpAndSettle();
  }
}
