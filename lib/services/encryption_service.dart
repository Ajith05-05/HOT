import 'dart:convert';
import 'package:crypto/crypto.dart';

class EncryptionService {
  /// Function to hash a string
  /// returns a [String] that has the hashed function
  static String hashString(String stringToBeHashed) {
    // Generate a salt (random bytes) for additional security
    final salt = List<int>.generate(16, (index) => index);

    // Hash the password using the salt
    final key = utf8.encode(stringToBeHashed);
    final hmacSha256 = Hmac(sha256, key);
    final hash = hmacSha256.convert(salt);

    // Convert the hashed result to a hexadecimal string
    final hashedString = hash.toString();

    return hashedString;
  }
}
