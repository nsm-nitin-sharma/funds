import 'package:encrypt/encrypt.dart' as encrypt;

// class EncryptionHelper {
//   static final _key = encrypt.Key.fromUtf8('ThisIsA32ByteKeyForEncrypt123456');
//   static final _iv = encrypt.IV.fromLength(16);
//   static final _encrypter = encrypt.Encrypter(encrypt.AES(_key));
//
//   static String encryptText(String text) {
//     return _encrypter.encrypt(text, iv: _iv).base64;
//   }
//
//   static String decryptText(String base64Text) {
//     try {
//       return _encrypter.decrypt64(base64Text, iv: _iv);
//     } catch (e) {
//       return '[Error Decrypting]';
//     }
//   }
// }

import 'package:encrypt/encrypt.dart' as encrypt;
import 'dart:convert';

class EncryptionHelper {
  static final _key = encrypt.Key.fromUtf8('ThisIsA32ByteKeyForEncrypt123456');

  /// Encrypts the [text] and returns base64 string containing [IV]:[encryptedText]
  static String encryptText(String text) {
    final iv = encrypt.IV.fromSecureRandom(16); // random IV
    final encrypter = encrypt.Encrypter(encrypt.AES(_key));
    final encrypted = encrypter.encrypt(text, iv: iv);

    final combined = '${iv.base64}:${encrypted.base64}'; // IV + encrypted
    return combined;
  }

  /// Decrypts the combined base64 string containing [IV]:[encryptedText]
  static String decryptText(String base64Combined) {
    try {
      final parts = base64Combined.split(':');
      if (parts.length != 2) return '[Error Decrypting]';

      final iv = encrypt.IV.fromBase64(parts[0]);
      final encrypted = parts[1];

      final encrypter = encrypt.Encrypter(encrypt.AES(_key));
      return encrypter.decrypt64(encrypted, iv: iv);
    } catch (e) {
      return '[Error Decrypting]';
    }
  }
}
