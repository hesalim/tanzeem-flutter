import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';

import 'dart:convert';

class AuthSession {
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(migrateWithBackup: true),
  );

  static String? token;
  static String? refreshToken;
  static final ValueNotifier<bool> sessionExpired = ValueNotifier<bool>(false);
  static int? userId;
  static int? businessId;
  static int? staffId;

  static String? firstName;
  static String? lastName;
  static String? email;
  static String? role;

  static bool get isLoggedIn => token != null;
  static bool get canScheduleTeam => role == 'OWNER' || role == 'RECEPTIONIST';

  static Future<void> saveSession({
    required String newToken,
    String? newRefreshToken,
    int? newUserId,
    int? newBusinessId,
    int? newStaffId,
    String? newFirstName,
    String? newLastName,
    String? newEmail,
    String? newRole,
  }) async {
    token = newToken;
    sessionExpired.value = false;
    if (newRefreshToken != null) {
      refreshToken = newRefreshToken;
    }

    userId = newUserId;
    businessId = newBusinessId;
    staffId = newStaffId;

    firstName = newFirstName;
    lastName = newLastName;
    email = newEmail;
    role = newRole;

    await _storage.write(key: 'token', value: newToken);
    if (newRefreshToken != null) {
      await _storage.write(key: 'refreshToken', value: newRefreshToken);
    }
    await _storage.write(key: 'userId', value: newUserId?.toString());

    await _storage.write(key: 'businessId', value: newBusinessId?.toString());

    await _storage.write(key: 'staffId', value: newStaffId?.toString());

    await _storage.write(key: 'firstName', value: newFirstName);

    await _storage.write(key: 'lastName', value: newLastName);

    await _storage.write(key: 'email', value: newEmail);

    await _storage.write(key: 'role', value: newRole);
  }

  static bool get isAccessTokenExpired {
    final currentToken = token;

    if (currentToken == null) return true;

    try {
      final parts = currentToken.split('.');

      if (parts.length != 3) return true;

      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );

      final data = jsonDecode(payload);

      final exp = data['exp'];

      if (exp is! num) return true;

      final expiryDate = DateTime.fromMillisecondsSinceEpoch(
        exp.toInt() * 1000,
        isUtc: true,
      );

      return !expiryDate.isAfter(
        DateTime.now().toUtc().add(const Duration(seconds: 30)),
      );
    } catch (_) {
      return true;
    }
  }

  static Future<bool> restoreSession() async {
    token = await _storage.read(key: 'token');

    refreshToken = await _storage.read(key: 'refreshToken');

    if (token == null) {
      return false;
    }

    final storedUserId = await _storage.read(key: 'userId');

    final storedBusinessId = await _storage.read(key: 'businessId');

    final storedStaffId = await _storage.read(key: 'staffId');

    userId = storedUserId == null ? null : int.tryParse(storedUserId);

    businessId = storedBusinessId == null
        ? null
        : int.tryParse(storedBusinessId);

    staffId = storedStaffId == null ? null : int.tryParse(storedStaffId);

    firstName = await _storage.read(key: 'firstName');

    lastName = await _storage.read(key: 'lastName');

    email = await _storage.read(key: 'email');

    role = await _storage.read(key: 'role');

    return true;
  }

  static Future<void> expireSession() async {
    await clear();

    sessionExpired.value = true;
  }

  static Future<void> clear() async {
    token = null;
    refreshToken = null;
    userId = null;
    businessId = null;
    staffId = null;

    firstName = null;
    lastName = null;
    email = null;
    role = null;

    await _storage.deleteAll();
  }
}

