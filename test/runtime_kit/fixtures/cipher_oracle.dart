import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';

/// Independent AES-256-CBC oracle used to cross-check GF(2^8) EVC codec output.
abstract final class CipherOracle {
  static final Random _entropy = Random.secure();

  static Uint8List _transform(
    String secret,
    bool forEncrypt,
    Uint8List data,
    Uint8List iv,
  ) {
    final keyBytes = Uint8List.fromList(
      sha256.convert(utf8.encode(secret)).bytes,
    );
    final padded = PaddedBlockCipherImpl(
      PKCS7Padding(),
      CBCBlockCipher(AESEngine()),
    );
    padded.init(
      forEncrypt,
      PaddedBlockCipherParameters(
        ParametersWithIV(KeyParameter(keyBytes), iv),
        null,
      ),
    );
    return padded.process(data);
  }

  static String seal(String secret, String text) {
    final iv = Uint8List.fromList(
      List<int>.generate(16, (_) => _entropy.nextInt(256)),
    );
    final cipher = _transform(secret, true, utf8.encode(text), iv);
    return base64Url.encode(<int>[...iv, ...cipher]).replaceAll('=', '');
  }

  static String open(String secret, String token) {
    final raw = base64Url.decode(base64Url.normalize(token));
    if (raw.length < 32 || raw.length % 16 != 0) {
      throw const FormatException('Bad oracle envelope size');
    }
    return utf8.decode(
      _transform(
        secret,
        false,
        Uint8List.sublistView(raw, 16),
        Uint8List.sublistView(raw, 0, 16),
      ),
    );
  }
}
