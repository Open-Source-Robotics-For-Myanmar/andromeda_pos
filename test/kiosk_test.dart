import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:andromeda_pos/data/backup_service.dart';
import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/cashier_page.dart';
import 'package:andromeda_pos/screens/home_page.dart';
import 'package:andromeda_pos/screens/sales_page.dart';
import 'package:andromeda_pos/screens/taxonomy_pages.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:andromeda_pos/utils/layout.dart';
import 'package:andromeda_pos/widgets/floating_keyboard.dart';
import 'package:andromeda_pos/widgets/kiosk_header.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

class _Snapshots implements BackupFiles {
  final saved = <String, String>{};

  @override
  Future<List<String>> list() async => saved.keys.toList();
  @override
  Future<String> read(String name) async => saved[name]!;
  @override
  Future<String> write(String json, DateTime timestamp) async {
    final name = '${saved.length}.json';
    saved[name] = json;
    return name;
  }
}

void main() {
  const staff = LocalUser(
    id: '1',
    name: 'Staff',
    email: 's@example.com',
    role: 'staff',
  );
  void kiosk(WidgetTester tester) {
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> selectHomeSection(WidgetTester tester, String section) async {
    final railDestination = find.byKey(Key('rail-nav-$section'));
    if (railDestination.evaluate().isNotEmpty) {
      await tester.ensureVisible(railDestination);
      await tester.tap(railDestination);
      await tester.pumpAndSettle();
      return;
    }
    await tester.tap(find.byTooltip('Open navigation'));
    await tester.pumpAndSettle();
    final drawerDestination = find.byKey(Key('nav-$section'));
    await tester.ensureVisible(drawerDestination);
    await tester.tap(drawerDestination);
    await tester.pumpAndSettle();
  }

  testWidgets('cashier fits and remains usable at 1024x600', (tester) async {
    kiosk(tester);
    final repo = await createMemoryRepository();
    final service = PosService(repo, userId: staff.id, userName: staff.name);
    for (var i = 0; i < 8; i++) {
      await service.saveProduct(
        name: 'Terminal tea $i',
        actualPrice: 1,
        salePrice: 2,
        unit: 'cup',
        initialStock: 10,
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(compact: true),
        home: HomePage(repository: repo, user: staff, onSignOut: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await selectHomeSection(tester, 'cashier');
    expect(find.byType(CashierPage), findsOneWidget);
    expect(
      tester.getSize(find.byType(CashierPage)).width,
      greaterThanOrEqualTo(expandedWidthBreakpoint),
    );
    expect(find.byKey(const Key('pos-catalog-panel')), findsOneWidget);
    expect(find.byKey(const Key('pos-order-panel')), findsOneWidget);
    expect(find.byKey(const Key('pos-number-panel')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Terminal tea 0'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('checkout-button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('username sign-in is unique, respects disabled users and supports legacy names', () async {
    final repo = await createMemoryRepository();
    final auth = LocalAuthService(repo);
    final owner = await auth.createFirstAdmin(
      name: 'Shop owner',
      username: 'Boss',
      email: 'owner@example.com',
      password: 'Strong123',
    );
    expect(
      (await auth.signIn(email: '  bOSS ', password: 'Strong123')).id,
      owner.id,
    );
    await expectLater(
      auth.createUser(
        name: 'Other',
        email: 'other@example.com',
        username: 'BOSS',
        password: 'Strong123',
      ),
      throwsA(isA<LocalAuthException>()),
    );
    final user = await auth.createUser(
      name: 'Shop owner',
      email: 'other@example.com',
      username: 'sale',
      password: 'Strong123',
    );
    await auth.updateUser(
      id: user.id,
      name: user.name,
      email: user.email,
      role: 'staff',
      active: false,
    );
    await expectLater(
      auth.signIn(email: 'sale', password: 'Strong123'),
      throwsA(isA<LocalAuthException>()),
    );
    final old = Map<String, Object?>.of(
      (await repo.findById('users', owner.id))!,
    )..remove('username');
    await repo.save('users', old);
    expect(
      (await auth.signIn(email: 'shop owner', password: 'Strong123')).id,
      owner.id,
    );
    await repo.save('users', {
      ...old,
      '_id': 'legacy',
      'email': 'legacy@example.com',
    });
    await expectLater(
      auth.signIn(email: 'shop owner', password: 'Strong123'),
      throwsA(isA<LocalAuthException>()),
    );
    expect(
      (await auth.signIn(email: owner.email, password: 'Strong123')).id,
      owner.id,
    );
  });

  testWidgets(
    'staff can reach backups, password and keyboard but cannot restore or edit store',
    (tester) async {
      kiosk(tester);
      final repo = await createMemoryRepository();
      final files = _Snapshots();
      final backups = BackupService(repo, files, MemoryJsonStorage());
      addTearDown(backups.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: FloatingKeyboardHost(
            preferences: MemoryJsonStorage(),
            child: HomePage(
              repository: repo,
              user: staff,
              onSignOut: () {},
              backups: backups,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('kiosk-time')), findsOneWidget);
      expect(find.byType(HeaderMessage), findsOneWidget);
      expect(find.byKey(const Key('rail-nav-settings')), findsOneWidget);
      expect(find.byKey(const Key('rail-nav-users')), findsNothing);
      await selectHomeSection(tester, 'settings');
      for (final key in [
        'keyboard-enabled',
        'current-password',
        'backup-now',
        'backup-daily',
      ]) {
        expect(find.byKey(Key(key)), findsOneWidget);
      }
      for (final key in [
        'restore-database',
        'setting-name',
        'setting-marquee',
      ]) {
        expect(find.byKey(Key(key)), findsNothing);
      }
      await tester.tap(find.byKey(const Key('backup-now')));
      await tester.pumpAndSettle();
      expect(files.saved, hasLength(1));
    },
  );

  testWidgets('owner can change and clear the moving kiosk header', (
    tester,
  ) async {
    kiosk(tester);
    final repo = await createMemoryRepository();
    const owner = LocalUser(
      id: 'admin',
      name: 'Owner',
      email: 'owner@shop.com',
      role: 'admin',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: HomePage(user: owner, repository: repo, onSignOut: () {}),
      ),
    );
    await tester.pumpAndSettle();
    await selectHomeSection(tester, 'settings');
    expect(find.text('Logo URL or path'), findsNothing);
    Future<void> save(String text) async {
      final field = find.byKey(const Key('setting-marquee'));
      await tester.ensureVisible(field);
      await tester.enterText(field, text);
      final button = find.byKey(const Key('save-settings-button'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    await save('Today only');
    await tester.pump(); // Start the animation ticker after the new message is laid out.
    final ticker = find.descendant(
      of: find.byType(HeaderMessage),
      matching: find.text('Today only'),
    );
    final start = tester.getTopLeft(ticker);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getTopLeft(ticker).dx, lessThan(start.dx));
    await save('');
    await tester.pumpAndSettle();
    expect(find.byType(HeaderMessage), findsNothing);
  });

  for (final label in ['Products', 'Low stock', 'Out of stock']) {
    testWidgets('dashboard $label opens the matching filter', (tester) async {
      kiosk(tester);
      final repo = await createMemoryRepository();
      final service = PosService(repo, userId: staff.id, userName: staff.name);
      for (final quantity in [0, 3, 20]) {
        await service.saveProduct(
          name: 'Tea $quantity',
          actualPrice: 2,
          salePrice: 4,
          unit: 'cup',
          initialStock: quantity,
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: HomePage(repository: repo, user: staff, onSignOut: () {}),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        label == 'Products' ? find.text(label).last : find.text(label).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Products'), findsWidgets);
      final chip = find.widgetWithText(
        ChoiceChip,
        label == 'Products' ? 'All' : label,
      );
      expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
      expect(
        find.text('Tea 0'),
        label == 'Low stock' ? findsNothing : findsOneWidget,
      );
      expect(
        find.text('Tea 3'),
        label == 'Out of stock' ? findsNothing : findsOneWidget,
      );
      expect(
        find.text('Tea 20'),
        label == 'Products' ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('vouchers scroll under fixed totals and actions', (tester) async {
    kiosk(tester);
    final service = PosService(
      await createMemoryRepository(),
      userId: staff.id,
      userName: staff.name,
    );
    final item = await service.saveProduct(
      name: 'Coffee',
      actualPrice: 1,
      salePrice: 5,
      unit: 'cup',
      initialStock: 20,
    );
    for (var i = 0; i < 15; i++) {
      await service.checkout(
        lines: [CartLine(productId: item.id, quantity: 1)],
        paymentType: 'Cash',
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: Scaffold(
          appBar: AppBar(),
          body: SalesPage(service: service),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final totals = find.text('Gross profit');
    final position = tester.getTopLeft(totals);
    final action = tester.getTopLeft(find.text('Refresh'));
    final top = find.textContaining('POS-').first;
    final voucher = tester.widget<Text>(top).data!;
    await tester.drag(
      find.byKey(const Key('record-rows')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(totals), position);
    expect(tester.getTopLeft(find.text('Refresh')), action);
    expect(find.text(voucher).hitTestable(), findsNothing);
  });

  testWidgets('brands show company and note, add button stays fixed', (
    tester,
  ) async {
    kiosk(tester);
    final service = PosService(
      await createMemoryRepository(),
      userId: '1',
      userName: 'Owner',
    );
    final category = await service.saveCategory(name: "Drinks");
    for (var i = 0; i < 18; i++) {
      await service.saveBrand(
        categoryId: category.id,
        name: 'Brand $i',
        company: 'My company',
        note: 'Example',
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: Scaffold(
          body: BrandsPage(service: service, onDataChanged: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Brand name · Brand'), findsWidgets);
    expect(find.textContaining('Company name · My company'), findsWidgets);
    final action = tester.getTopLeft(find.text('Add brand'));
    await tester.drag(
      find.byKey(const Key('record-rows')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Add brand')), action);
  });
}
