import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  group('Local user management', () {
    test('owner creates staff, updates details and password', () async {
      final auth = LocalAuthService(await createMemoryRepository());
      final owner = await auth.createFirstAdmin(
        name: 'Owner',
        email: 'owner@example.com',
        password: 'strong-pass-1',
      );
      final staff = await auth.createUser(
        name: 'Cashier',
        email: 'staff@example.com',
        password: 'staff-pass-1',
        role: 'staff',
        phone: '0912345',
      );
      expect(await auth.listUsers(), hasLength(2));
      expect(staff.isAdmin, isFalse);

      final updated = await auth.updateUser(
        id: staff.id,
        name: 'Senior Cashier',
        email: 'staff@example.com',
        role: 'admin',
        phone: '099999',
        active: true,
        newPassword: 'new-pass-1',
      );
      expect(updated.name, 'Senior Cashier');
      expect(updated.isAdmin, isTrue);

      await expectLater(
        auth.signIn(email: 'staff@example.com', password: 'staff-pass-1'),
        throwsA(isA<LocalAuthException>()),
      );
      final signedIn = await auth.signIn(
        email: 'staff@example.com',
        password: 'new-pass-1',
      );
      expect(signedIn.name, 'Senior Cashier');

      await auth.changePassword(userId: staff.id, newPassword: 'another-1');
      final afterChange = await auth.signIn(
        email: 'staff@example.com',
        password: 'another-1',
      );
      expect(afterChange.id, staff.id);
      expect(owner.isAdmin, isTrue);
    });

    test('cannot disable the last active owner or disable sign-in', () async {
      final auth = LocalAuthService(await createMemoryRepository());
      final owner = await auth.createFirstAdmin(
        name: 'Owner',
        email: 'owner@example.com',
        password: 'strong-pass-1',
      );
      await expectLater(
        auth.updateUser(
          id: owner.id,
          name: 'Owner',
          email: 'owner@example.com',
          role: 'staff',
          active: true,
        ),
        throwsA(isA<LocalAuthException>()),
      );

      await auth.createUser(
        name: 'Cashier',
        email: 'staff@example.com',
        password: 'staff-pass-1',
      );
      final staff = (await auth.listUsers()).firstWhere(
        (user) => !user.isAdmin,
      );
      await auth.updateUser(
        id: staff.id,
        name: 'Cashier',
        email: 'staff@example.com',
        role: 'staff',
        active: false,
      );
      await expectLater(
        auth.signIn(email: 'staff@example.com', password: 'staff-pass-1'),
        throwsA(isA<LocalAuthException>()),
      );
    });

    test(
      'factory reset verifies the owner and keeps only that admin',
      () async {
        final repository = await createMemoryRepository();
        final auth = LocalAuthService(repository);
        final owner = await auth.createFirstAdmin(
          name: 'Owner',
          email: 'owner@example.com',
          password: 'strong-pass-1',
        );
        final staff = await auth.createUser(
          name: 'Cashier',
          email: 'staff@example.com',
          password: 'staff-pass-1',
        );
        await repository.save('products', {'_id': 'product-1', 'name': 'Tea'});
        await repository.save('sales', {'_id': 'sale-1'});
        await repository.save('settings', {'_id': 'store', 'name': 'Shop'});

        await expectLater(
          auth.factoryReset(adminUserId: owner.id, password: 'wrong-password'),
          throwsA(isA<LocalAuthException>()),
        );
        expect(await repository.list('products'), hasLength(1));
        expect(await repository.list('users'), hasLength(2));

        await auth.factoryReset(
          adminUserId: owner.id,
          password: 'strong-pass-1',
        );
        expect(await repository.list('users'), hasLength(1));
        expect((await repository.list('users')).single['_id'], owner.id);
        for (final collection in [
          'products',
          'sales',
          'settings',
          'categories',
          'brands',
          'suppliers',
          'stock_movements',
          'sale_items',
          'expenses',
          'photos',
        ]) {
          expect(
            await repository.list(collection),
            isEmpty,
            reason: collection,
          );
        }
        expect(staff.isAdmin, isFalse);
        expect(
          (await auth.signIn(email: owner.email, password: 'strong-pass-1')).id,
          owner.id,
        );
      },
    );
  });
}
