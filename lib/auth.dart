import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

final Random _secureRandom = Random.secure();
final RegExp _pinRegex = RegExp(r'^\d{6}$');

String _generateSalt({int lengthBytes = 16}) {
  final bytes = List<int>.generate(
    lengthBytes,
    (_) => _secureRandom.nextInt(256),
  );
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

String _computeDigest(String salt, String value) {
  final bytes = utf8.encode('$salt$value');
  return sha256.convert(bytes).toString();
}

bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

String hashSecret(String value) {
  final salt = _generateSalt();
  final digest = _computeDigest(salt, value);
  return '$salt:$digest';
}

bool verifySecret(String value, String storedHash) {
  final parts = storedHash.split(':');
  if (parts.length != 2) return false;
  final salt = parts[0];
  final expectedDigest = parts[1];
  if (salt.isEmpty || expectedDigest.isEmpty) return false;
  final actualDigest = _computeDigest(salt, value);
  return _constantTimeEquals(actualDigest, expectedDigest);
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) {
    return 'Password wajib diisi';
  }
  if (value.length < 6) {
    return 'Password minimal 6 karakter';
  }
  return null;
}

String? validatePin(String? value) {
  if (value == null || value.isEmpty) {
    return 'PIN wajib diisi';
  }
  if (!_pinRegex.hasMatch(value)) {
    return 'PIN harus 6 digit angka';
  }
  return null;
}
