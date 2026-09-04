import 'dart:convert';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart';
import 'package:house_of_talent/config/primary_config_data.dart';

/// AES ticket QR: base64( 16-byte IV + ciphertext ).
/// Scanner: [EventTicketQrCrypto.decodeQrPayload] or [decryptToMap].
class EventTicketQrCrypto {
  EventTicketQrCrypto._();

  static const int _ivLength = 16;

  static final Key _key = Key.fromUtf8(PrimaryConfigData.ticketQrAesKey);
  static final Encrypter _encrypter = Encrypter(AES(_key));

  /// Legacy tickets: ciphertext only, all-zero IV (short base64, e.g. starts with ALYC).
  static final IV _legacyZeroIv = IV.allZerosOfLength(_ivLength);

  /// Encrypt JSON → single base64 string for QR (IV included).
  static String encryptJson(String plainJson) {
    final iv = IV.fromSecureRandom(_ivLength);
    final encrypted = _encrypter.encrypt(plainJson, iv: iv);
    final combined = Uint8List(_ivLength + encrypted.bytes.length);
    combined.setRange(0, _ivLength, iv.bytes);
    combined.setRange(_ivLength, combined.length, encrypted.bytes);
    return base64.encode(combined);
  }

  /// Scanner entry point: base64 from QR → JSON string.
  static String decodeQrPayload(String scannedBase64) {
    return decryptToJson(scannedBase64);
  }

  /// base64 → JSON string (new IV+cipher format, then legacy zero-IV cipher-only).
  static String decryptToJson(String scannedBase64) {
    final bytes = base64.decode(scannedBase64.trim());
    if (bytes.isEmpty) {
      throw const FormatException('Empty QR payload');
    }

    // New format: first 16 bytes = IV, rest = ciphertext.
    if (bytes.length > _ivLength) {
      try {
        final iv = IV(Uint8List.fromList(bytes.sublist(0, _ivLength)));
        final encrypted = Encrypted(
          Uint8List.fromList(bytes.sublist(_ivLength)),
        );
        return _encrypter.decrypt(encrypted, iv: iv);
      } on Object {
        // Fall through to legacy (very old QRs).
      }
    }

    // Legacy: entire base64 is ciphertext, fixed zero IV.
    return _encrypter.decrypt(Encrypted(bytes), iv: _legacyZeroIv);
  }

  /// Scanner: base64 → `{ event_id, event_date, seat_number: [int], tier: [string] }`.
  static Map<String, dynamic> decryptToMap(String scannedBase64) {
    final decoded = jsonDecode(decryptToJson(scannedBase64));
    if (decoded is! Map<String, dynamic>) {
      return Map<String, dynamic>.from(decoded as Map);
    }
    return decoded;
  }

  /// After camera scan (or tap-to-test): decode and return map, or null on failure.
  static Map<String, dynamic>? tryDecryptToMap(String scannedBase64) {
    try {
      return decryptToMap(scannedBase64);
    } on Object {
      return null;
    }
  }
}
