import 'dart:convert';

import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:andromeda_pos/data/json_pos_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

void main() {
  group('LocalAuthService', () {
    test('creates a local owner with a salted password hash', () async {
      final storage = MemoryJsonStorage();
      final repository = await JsonPosRepository.open(storage);
      final auth = LocalAuthService(repository);

      final user = await auth.createFirstAdmin(
        name: 'Shop Owner',
        email: 'Owner@Example.com',
        password: 'strong-pass-1',
      );

      expect(user.name, 'Shop Owner');
      expect(user.email, 'owner@example.com');
      expect(user.isAdmin, isTrue);
      expect(await auth.hasUsers(), isTrue);

      final doc = (await repository.list('users')).single;
      final password = doc['password']! as Map<String, Object?>;
      expect(password['algorithm'], 'pbkdf2_hmac_sha256');
      expect(password['salt'], isNot(''));
      expect(password['hash'], isNot('strong-pass-1'));
      expect(jsonEncode(doc), isNot(contains('strong-pass-1')));

      // The repository remains fully JSON-serializable.
      expect(jsonDecode(storage.value!), isA<Map<String, dynamic>>());
    });

    test(
      'signs in with a correct password and rejects incorrect credentials',
      () async {
        final repository = await createMemoryRepository();
        final auth = LocalAuthService(repository);
        await auth.createFirstAdmin(
          name: 'Owner',
          email: 'owner@example.com',
          password: 'strong-pass-1',
        );

        final signedIn = await auth.signIn(
          email: 'OWNER@example.com',
          password: 'strong-pass-1',
        );
        expect(signedIn.role, 'admin');

        await expectLater(
          auth.signIn(email: 'owner@example.com', password: 'wrong-password'),
          throwsA(isA<LocalAuthException>()),
        );
      },
    );

    test('does not silently create another first owner', () async {
      final auth = LocalAuthService(await createMemoryRepository());
      await auth.createFirstAdmin(
        name: 'Owner',
        email: 'owner@example.com',
        password: 'strong-pass-1',
      );

      await expectLater(
        auth.createFirstAdmin(
          name: 'Another',
          email: 'another@example.com',
          password: 'strong-pass-2',
        ),
        throwsA(isA<LocalAuthException>()),
      );
    });
  });
}
