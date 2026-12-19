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
  });
}
