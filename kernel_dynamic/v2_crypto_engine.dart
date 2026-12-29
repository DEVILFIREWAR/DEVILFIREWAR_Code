part of 'kernel.dart';

/// Pure-Dart AES-256-CBC engine using runtime-generated GF(2^8) log/exp & S-box tables.
const List<int> _v2KeyWords = <int>[
  0x9b6ecabe,
  0xc179fd37,
  0x9ad941eb,
  0xdd0f7f62,
  0x3dfb59cf,
  0x386ee980,
  0x89442b11,
  0x980b49a8,
];

class _GaloisFieldTables {
  _GaloisFieldTables() {
    var p = 1;
    for (var i = 0; i < 255; i++) {
      exp[i] = p;
      log[p] = i;
      final dbl = ((p << 1) & 0xff) ^ ((p & 0x80) != 0 ? 0x1b : 0);
      p = p ^ dbl;
    }
    for (var i = 255; i < 512; i++) {
      exp[i] = exp[i - 255];
    }
    for (var x = 0; x < 256; x++) {
      final inv = x == 0 ? 0 : exp[255 - log[x]];
      final aff =
          inv ^
          _rotl8(inv, 1) ^
          _rotl8(inv, 2) ^
          _rotl8(inv, 3) ^
          _rotl8(inv, 4) ^
          0x63;
      fwdSbox[x] = aff;
      revSbox[aff] = x;
    }
  }

  final List<int> exp = List<int>.filled(512, 0);
  final List<int> log = List<int>.filled(256, 0);
  final List<int> fwdSbox = List<int>.filled(256, 0);
  final List<int> revSbox = List<int>.filled(256, 0);

  int _rotl8(int v, int shift) => ((v << shift) | (v >> (8 - shift))) & 0xff;

  int mul(int a, int b) {
    if (a == 0 || b == 0) return 0;
    return exp[log[a] + log[b]];
  }
}

class _EmberAesEngine {
  _EmberAesEngine(List<int> keyWords) {
    _gf = _GaloisFieldTables();
    _rk = _buildRoundKeys(keyWords);
  }

  late _GaloisFieldTables _gf;
  late List<int> _rk;

  List<int> _buildRoundKeys(List<int> words) {
    final out = List<int>.filled(240, 0);
    for (var w = 0; w < 8; w++) {
      final val = words[w];
      out[w * 4] = (val >> 24) & 0xff;
      out[w * 4 + 1] = (val >> 16) & 0xff;
      out[w * 4 + 2] = (val >> 8) & 0xff;
      out[w * 4 + 3] = val & 0xff;
    }
    var rc = 1;
    for (var w = 8; w < 60; w++) {
      final p = (w - 1) * 4;
      var t0 = out[p];
      var t1 = out[p + 1];
      var t2 = out[p + 2];
      var t3 = out[p + 3];
      if (w % 8 == 0) {
        final hold = t0;
        t0 = _gf.fwdSbox[t1] ^ rc;
        t1 = _gf.fwdSbox[t2];
        t2 = _gf.fwdSbox[t3];
        t3 = _gf.fwdSbox[hold];
        rc = _gf.mul(rc, 2);
      } else if (w % 8 == 4) {
        t0 = _gf.fwdSbox[t0];
        t1 = _gf.fwdSbox[t1];
        t2 = _gf.fwdSbox[t2];
        t3 = _gf.fwdSbox[t3];
      }
      final prev8 = (w - 8) * 4;
      final dst = w * 4;
      out[dst] = out[prev8] ^ t0;
      out[dst + 1] = out[prev8 + 1] ^ t1;
      out[dst + 2] = out[prev8 + 2] ^ t2;
      out[dst + 3] = out[prev8 + 3] ^ t3;
    }
    return out;
  }

  List<int> encipher16(List<int> block) {
    final s = List<int>.from(block);
    _addKey(s, 0);
    for (var r = 1; r <= 14; r++) {
      for (var i = 0; i < 16; i++) {
        s[i] = _gf.fwdSbox[s[i]];
      }
      _shiftFwd(s);
      if (r < 14) _mixFwd(s);
      _addKey(s, r * 16);
    }
    return s;
  }

  List<int> decipher16(List<int> block) {
    final s = List<int>.from(block);
    _addKey(s, 14 * 16);
    for (var r = 13; r >= 0; r--) {
      _shiftRev(s);
      for (var i = 0; i < 16; i++) {
        s[i] = _gf.revSbox[s[i]];
      }
      _addKey(s, r * 16);
      if (r > 0) _mixRev(s);
    }
    return s;
  }

  void _addKey(List<int> s, int off) {
    for (var i = 0; i < 16; i++) {
      s[i] = s[i] ^ _rk[off + i];
    }
  }

  void _shiftFwd(List<int> s) {
    final a = s[1];
    s[1] = s[5];
    s[5] = s[9];
    s[9] = s[13];
    s[13] = a;

    final b0 = s[2];
    final b1 = s[6];
    s[2] = s[10];
    s[6] = s[14];
    s[10] = b0;
    s[14] = b1;

    final c = s[15];
    s[15] = s[11];
    s[11] = s[7];
    s[7] = s[3];
    s[3] = c;
  }

  void _shiftRev(List<int> s) {
    final a = s[13];
    s[13] = s[9];
    s[9] = s[5];
    s[5] = s[1];
    s[1] = a;

    final b0 = s[2];
    final b1 = s[6];
    s[2] = s[10];
    s[6] = s[14];
    s[10] = b0;
    s[14] = b1;

    final c = s[3];
    s[3] = s[7];
    s[7] = s[11];
    s[11] = s[15];
    s[15] = c;
  }

  void _mixFwd(List<int> s) {
    for (var col = 0; col < 4; col++) {
      final o = col * 4;
      final c0 = s[o];
      final c1 = s[o + 1];
      final c2 = s[o + 2];
      final c3 = s[o + 3];
      s[o] = _gf.mul(2, c0) ^ _gf.mul(3, c1) ^ c2 ^ c3;
      s[o + 1] = c0 ^ _gf.mul(2, c1) ^ _gf.mul(3, c2) ^ c3;
      s[o + 2] = c0 ^ c1 ^ _gf.mul(2, c2) ^ _gf.mul(3, c3);
      s[o + 3] = _gf.mul(3, c0) ^ c1 ^ c2 ^ _gf.mul(2, c3);
    }
  }

  void _mixRev(List<int> s) {
    for (var col = 0; col < 4; col++) {
      final o = col * 4;
      final c0 = s[o];
      final c1 = s[o + 1];
      final c2 = s[o + 2];
      final c3 = s[o + 3];
      s[o] = _gf.mul(14, c0) ^ _gf.mul(11, c1) ^ _gf.mul(13, c2) ^ _gf.mul(9, c3);
      s[o + 1] = _gf.mul(9, c0) ^ _gf.mul(14, c1) ^ _gf.mul(11, c2) ^ _gf.mul(13, c3);
      s[o + 2] = _gf.mul(13, c0) ^ _gf.mul(9, c1) ^ _gf.mul(14, c2) ^ _gf.mul(11, c3);
      s[o + 3] = _gf.mul(11, c0) ^ _gf.mul(13, c1) ^ _gf.mul(9, c2) ^ _gf.mul(14, c3);
    }
  }
}

String _encodeV2Ciphertext(String utf8Text) {
  final src = utf8.encode(utf8Text);
  final pad = 16 - (src.length % 16);
  final total = src.length + pad;
  final rng = Random.secure();
  var chain = <int>[for (var i = 0; i < 16; i++) rng.nextInt(256)];
  final engine = _EmberAesEngine(_v2KeyWords);
  final wire = <int>[...chain];
  for (var idx = 0; idx < total; idx += 16) {
    final xored = <int>[];
    for (var j = 0; j < 16; j++) {
      final pos = idx + j;
      final b = pos < src.length ? src[pos] : pad;
      xored.add(b ^ chain[j]);
    }
    final blk = engine.encipher16(xored);
    wire.addAll(blk);
    chain = blk;
  }
  return base64Url.encode(wire).replaceAll('=', '');
}

String _decodeV2Ciphertext(String b64Token) {
  if (!RegExp(r'^[A-Za-z0-9_+/\-]+={0,2}$').hasMatch(b64Token)) return '';
  final std = b64Token.replaceAll('-', '+').replaceAll('_', '/');
  final padPos = std.indexOf('=');
  final core = padPos < 0 ? std : std.substring(0, padPos);
  final rem = core.length % 4;
  if (rem == 1 || (padPos >= 0 && std.length % 4 != 0)) return '';
  const b64Alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  final tail = b64Alphabet.indexOf(core.substring(core.length - 1));
  if ((rem == 2 && (tail & 15) != 0) || (rem == 3 && (tail & 3) != 0)) {
    return '';
  }
  final wire = base64.decode(core.padRight(((core.length + 3) ~/ 4) * 4, '='));
  if (wire.length < 32 || wire.length % 16 != 0) return '';

  final engine = _EmberAesEngine(_v2KeyWords);
  final plain = <int>[];
  for (var pos = 16; pos < wire.length; pos += 16) {
    final dec = engine.decipher16(wire.sublist(pos, pos + 16));
    for (var j = 0; j < 16; j++) {
      plain.add(dec[j] ^ wire[pos - 16 + j]);
    }
  }
  final padByte = plain[plain.length - 1];
  if (padByte < 1 || padByte > 16) return '';
  for (var i = 0; i < padByte; i++) {
    if (plain[plain.length - 1 - i] != padByte) return '';
  }
  try {
    return utf8.decode(plain.sublist(0, plain.length - padByte));
  } on FormatException {
    return '';
  }
}
