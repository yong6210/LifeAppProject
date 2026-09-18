import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// A generated 256-bit key, not a user-chosen password. Never log or persist it.
class BackupRecoveryCode {
  BackupRecoveryCode._();

  static String generate() {
    final random = Random.secure();
    final hex = List.generate(
            32, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
    return List.generate(8, (i) => hex.substring(i * 8, i * 8 + 8))
        .join('-')
        .toUpperCase();
  }

  static String normalize(String code) =>
      code.replaceAll(RegExp(r'[\s-]'), '').toLowerCase();

  static SecretKey parse(String code) {
    final normalized = normalize(code);
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(normalized)) {
      // Never include the supplied value in an error or telemetry event.
      throw const FormatException('Invalid recovery code format.');
    }
    return SecretKey(List.generate(32,
        (i) => int.parse(normalized.substring(i * 2, i * 2 + 2), radix: 16)));
  }
}
