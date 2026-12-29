import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

const String dfwEvalNamespace = 'ember_kernel_v1';
const String dfwEvalLibrary = 'package:$dfwEvalNamespace/kernel.dart';
const String dfwEvalEntry = 'startEmberKernel';

/// Decodes and verifies the trailing 64-byte Ed25519 signature on EVC bundles.
abstract final class EmberKeyMaterial {
  static const int _sigByteLen = 64;
  static const String _pubKeyHex =
      '68cb77aed2279a98e146aba214aaaa55'
      '8bc200693d2bbb9329b5b8a7c6d8341f';

  static List<int> _decodeHex(String hex) {
    final out = List<int>.filled(hex.length ~/ 2, 0);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  static String get defaultPublicKeyBase64 =>
      base64Encode(_decodeHex(_pubKeyHex));

  static Future<Uint8List> verifyTailSignature(
    Uint8List signedArchive, {
    String? customKeyBase64,
  }) async {
    if (signedArchive.length <= _sigByteLen) {
      throw const FormatException('Archive missing EVC body or Ed25519 tail');
    }
    final payloadLen = signedArchive.length - _sigByteLen;
    final body = Uint8List.sublistView(signedArchive, 0, payloadLen);
    final sigBytes = Uint8List.sublistView(signedArchive, payloadLen);
    final keyBytes = customKeyBase64 != null
        ? base64Decode(customKeyBase64)
        : _decodeHex(_pubKeyHex);
    final key = SimplePublicKey(keyBytes, type: KeyPairType.ed25519);
    final ok = await Ed25519().verify(
      body,
      signature: Signature(sigBytes, publicKey: key),
    );
    if (!ok) {
      throw const FormatException('Ed25519 tail signature check failed');
    }
    return body;
  }
}
