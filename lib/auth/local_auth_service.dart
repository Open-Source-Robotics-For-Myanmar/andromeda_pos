import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../data/json_pos_repository.dart';
import '../data/pos_repository.dart';

class LocalUser {
  const LocalUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.username = '',
    this.phone = '',
    this.active = true,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final String username;
  final String phone;
  final bool active;

  bool get isAdmin => role == 'admin';
}

class LocalAuthException implements Exception {
  const LocalAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LocalAuthService {
  LocalAuthService(this._repository);

  static const invalidCredentials = 'Invalid email, username or password.';
  static const _iterations = 50000;
  static const _hashBytes = 32;

  static final _passwordHasher = Pbkdf2.hmacSha256(
    iterations: _iterations,
    bits: _hashBytes * 8,
  );

  final PosRepository _repository;

  Future<bool> hasUsers() async => (await _repository.list('users')).isNotEmpty;

  Future<List<LocalUser>> listUsers() async {
    final users = (await _repository.list('users'))
        .map(_toUser)
        .toList(growable: false);
    return users;
  }

  static String _username(PosDocument user) {
    final value = user['username'];
    return value is String && value.trim().isNotEmpty
        ? value.trim()
        : (user['name'] as String).trim();
  }

  String _checkUsername(
    String? username,
    String name,
    Iterable<PosDocument> others,
  ) {
    final value = username?.trim() ?? '';
    final login = value.isEmpty ? name.trim() : value;
    if (login.contains('@')) {
      throw const LocalAuthException('Choose a username without @.');
    }
    if (others.any(
      (user) => _username(user).toLowerCase() == login.toLowerCase(),
    )) {
      throw const LocalAuthException('That username is already taken.');
    }
    return login;
  }

  Future<LocalUser> createFirstAdmin({
    required String name,
    String? username,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (name.trim().isEmpty) {
      throw const LocalAuthException('Enter the owner name.');
    }
    if (!_isValidEmail(normalizedEmail)) {
      throw const LocalAuthException('Enter a valid email address.');
    }
    if (password.length < 6) {
      throw const LocalAuthException('Password must be at least 6 characters.');
    }
    if (await hasUsers()) {
      throw const LocalAuthException(
        'An account already exists. Sign in instead.',
      );
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final document = <String, Object?>{
      '_id': newDocumentId(),
      'name': name.trim(),
      'username': _checkUsername(username, name, const []),
      'email': normalizedEmail,
      'phone': '',
      'role': 'admin',
      'active': true,
      'password': await _hashPassword(password),
      'createdAt': now,
      'updatedAt': now,
    };

    // Re-check inside the operation boundary before inserting the first user.
    if (await hasUsers()) {
      throw const LocalAuthException(
        'An account already exists. Sign in instead.',
      );
    }
    await _repository.save('users', document);
    return _toUser(document);
  }

  Future<LocalUser> createUser({
    required String name,
    String? username,
    required String email,
    required String password,
    String role = 'staff',
    String phone = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const LocalAuthException('Enter the user name.');
    }
    final normalizedEmail = email.trim().toLowerCase();
    if (!_isValidEmail(normalizedEmail)) {
      throw const LocalAuthException('Enter a valid email address.');
    }
    if (password.length < 6) {
      throw const LocalAuthException('Password must be at least 6 characters.');
    }
    if (role != 'admin' && role != 'staff') {
      throw const LocalAuthException('Select a valid role.');
    }
    final existing = await _repository.list('users');
    if (existing.any((user) => user['email'] == normalizedEmail)) {
      throw const LocalAuthException('An account with this email exists.');
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final document = <String, Object?>{
      '_id': newDocumentId(),
      'name': cleanName,
      'username': _checkUsername(username, cleanName, existing),
      'email': normalizedEmail,
      'phone': phone.trim(),
      'role': role,
      'active': true,
      'password': await _hashPassword(password),
      'createdAt': now,
      'updatedAt': now,
    };
    await _repository.save('users', document);
    return _toUser(document);
  }

  Future<LocalUser> updateUser({
    required String id,
    required String name,
    String? username,
    required String email,
    required String role,
    String phone = '',
    bool active = true,
    String newPassword = '',
  }) async {
    final documents = await _repository.list('users');
    PosDocument? existing;
    for (final user in documents) {
      if (user['_id'] == id) {
        existing = Map<String, Object?>.from(user);
        break;
      }
    }
    if (existing == null) {
      throw const LocalAuthException('User not found.');
    }
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const LocalAuthException('Enter the user name.');
    }
    final normalizedEmail = email.trim().toLowerCase();
    if (!_isValidEmail(normalizedEmail)) {
      throw const LocalAuthException('Enter a valid email address.');
    }
    if (role != 'admin' && role != 'staff') {
      throw const LocalAuthException('Select a valid role.');
    }
    if (documents.any(
      (user) => user['_id'] != id && user['email'] == normalizedEmail,
    )) {
      throw const LocalAuthException('An account with this email exists.');
    }
    if (newPassword.isNotEmpty && newPassword.length < 6) {
      throw const LocalAuthException('Password must be at least 6 characters.');
    }

    final wasActiveAdmin =
        existing['role'] == 'admin' && existing['active'] != false;
    final willBeActiveAdmin = role == 'admin' && active;
    if (wasActiveAdmin && !willBeActiveAdmin) {
      final otherActiveAdmins = documents.where(
        (user) =>
            user['_id'] != id &&
            user['role'] == 'admin' &&
            user['active'] != false,
      );
      if (otherActiveAdmins.isEmpty) {
        throw const LocalAuthException(
          'At least one active owner account is required.',
        );
      }
    }

    existing['username'] = _checkUsername(
      username ?? _username(existing),
      cleanName,
      documents.where((user) => user['_id'] != id),
    );
    existing['name'] = cleanName;
    existing['email'] = normalizedEmail;
    existing['phone'] = phone.trim();
    existing['role'] = role;
    existing['active'] = active;
    existing['updatedAt'] = DateTime.now().toUtc().toIso8601String();
    if (newPassword.isNotEmpty) {
      existing['password'] = await _hashPassword(newPassword);
    }
    await _repository.save('users', existing);
    return _toUser(existing);
  }

  Future<void> changePassword({
    required String userId,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const LocalAuthException('Password must be at least 6 characters.');
    }
    final documents = await _repository.list('users');
    PosDocument? existing;
    for (final user in documents) {
      if (user['_id'] == userId) {
        existing = Map<String, Object?>.from(user);
        break;
      }
    }
    if (existing == null) throw const LocalAuthException('User not found.');
    existing['password'] = await _hashPassword(newPassword);
    existing['updatedAt'] = DateTime.now().toUtc().toIso8601String();
    await _repository.save('users', existing);
  }

  Future<LocalUser> signIn({
    required String email,
    required String password,
  }) async {
    final login = email.trim().toLowerCase();
    final users = await _repository.list('users');
    final matches = users.where((user) {
      final identifier = login.contains('@')
          ? user['email'] as String
          : _username(user);
      return identifier.trim().toLowerCase() == login;
    }).toList();
    // Older databases can contain duplicate display names. Email still works.
    if (login.isEmpty ||
        matches.length != 1 ||
        matches.single['active'] == false) {
      throw const LocalAuthException(invalidCredentials);
    }
    final match = matches.single;

    final passwordData = match['password'];
    if (passwordData is! Map<String, Object?>) {
      throw const LocalAuthException('This account needs a password reset.');
    }

    final saltValue = passwordData['salt'];
    final hashValue = passwordData['hash'];
    if (saltValue is! String || hashValue is! String) {
      throw const LocalAuthException('This account needs a password reset.');
    }

    try {
      final expectedHash = base64Decode(hashValue);
      final actualHash = await _deriveHash(password, base64Decode(saltValue));
      if (!_constantTimeEquals(actualHash, expectedHash)) {
        throw const LocalAuthException(invalidCredentials);
      }
    } on FormatException {
      throw const LocalAuthException('This account needs a password reset.');
    }

    return _toUser(match);
  }

  Future<void> factoryReset({
    required String adminUserId,
    required String password,
  }) async {
    final document = await _repository.findById('users', adminUserId);
    if (document == null ||
        document['role'] != 'admin' ||
        document['active'] == false ||
        document['email'] is! String) {
      throw const LocalAuthException(invalidCredentials);
    }

    final authenticated = await signIn(
      email: document['email']! as String,
      password: password,
    );
    if (!authenticated.isAdmin || authenticated.id != adminUserId) {
      throw const LocalAuthException(invalidCredentials);
    }
    await _repository.factoryResetKeepingAdmin(adminUserId);
  }

  Future<Map<String, Object?>> _hashPassword(String password) async {
    final salt = _randomBytes(16);
    final passwordHash = await _deriveHash(password, salt);
    return {
      'algorithm': 'pbkdf2_hmac_sha256',
      'iterations': _iterations,
      'salt': base64Encode(salt),
      'hash': base64Encode(passwordHash),
    };
  }

  Future<List<int>> _deriveHash(String password, List<int> salt) async {
    final derived = await _passwordHasher.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    return derived.extractBytes();
  }

  static bool _isValidEmail(String email) {
    final at = email.indexOf('@');
    return at > 0 && at < email.length - 1 && email.lastIndexOf('.') > at + 1;
  }

  static List<int> _randomBytes(int length) {
    final random = Random.secure();
    return List<int>.generate(length, (_) => random.nextInt(256));
  }

  static bool _constantTimeEquals(List<int> left, List<int> right) {
    if (left.length != right.length) return false;
    var difference = 0;
    for (var index = 0; index < left.length; index++) {
      difference |= left[index] ^ right[index];
    }
    return difference == 0;
  }

  static LocalUser _toUser(PosDocument document) => LocalUser(
    id: document['_id']! as String,
    name: document['name']! as String,
    username: _username(document),
    email: document['email']! as String,
    role: document['role']! as String,
    phone: document['phone'] is String ? document['phone']! as String : '',
    active: document['active'] != false,
  );
}
