import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/home_page.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

const owner = LocalUser(
  id: 'owner',
  name: 'Owner',
  email: 'owner@example.com',
  role: 'admin',
);
final back = find.byKey(const Key('navigation-back'));

Future<void> drawerPage(WidgetTester tester, String section) async {
  final railDestination = find.byKey(Key('rail-nav-$section'));
  if (railDestination.evaluate().isNotEmpty) {
    await tester.ensureVisible(railDestination);
    await tester.tap(railDestination);
    await tester.pumpAndSettle();
    return;
  }
  await tester.tap(find.byTooltip('Open navigation'));
  await tester.pumpAndSettle();
  final target = find.byKey(Key('nav-$section'));
  await tester.scrollUntilVisible(
    target,
    100,
    scrollable: find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Back traverses visited pages and ignores repeated menu selection',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = await createMemoryRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: HomePage(repository: repo, user: owner, onSignOut: () {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(back).onPressed, isNull);
      await drawerPage(tester, 'products');
      await drawerPage(tester, 'products');
      await drawerPage(tester, 'brands');
      expect(find.byTooltip('Back to Products'), findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('add-product-button')), findsOneWidget);
      expect(find.byTooltip('Back to Dashboard'), findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('Good day, Owner'), findsOneWidget);
      expect(tester.widget<IconButton>(back).onPressed, isNull);
      await drawerPage(tester, 'sales');
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('Good day, Owner'), findsOneWidget);
      expect(tester.widget<IconButton>(back).onPressed, isNull);
    },
  );

  testWidgets(
    'Back restores dashboard product filter and follows rail navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = await createMemoryRepository();
      final service = PosService(repo, userId: owner.id, userName: owner.name);
      await service.saveProduct(
        name: 'Low Tea',
        actualPrice: 1,
        salePrice: 2,
        unit: 'cup',
        initialStock: 3,
      );
      await service.saveProduct(
        name: 'Many Tea',
        actualPrice: 1,
        salePrice: 2,
        unit: 'cup',
        initialStock: 30,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: HomePage(repository: repo, user: owner, onSignOut: () {}),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Low stock').first);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Low stock'))
            .selected,
        isTrue,
      );
      await tester.tap(find.text('Brands').first);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Back to Products'), findsOneWidget);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Low stock'))
            .selected,
        isTrue,
      );
      expect(find.text('Low Tea'), findsOneWidget);
      expect(find.text('Many Tea'), findsNothing);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text('Good day, Owner'), findsOneWidget);
      expect(tester.widget<IconButton>(back).onPressed, isNull);
    },
  );
}
