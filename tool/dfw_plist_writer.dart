import 'dart:convert';
import 'dart:typed_data';

import 'package:propertylistserialization/propertylistserialization.dart';
import 'package:xml/xml.dart';

const FormatException _binaryPrecisionLoss = FormatException(
  'Binary plist contains subsecond date values that cannot be round-tripped.',
);

/// Updates Devil Fire War managed keys in XML or binary Info.plist.
Uint8List rewriteDfwPlist(
  Uint8List rawBytes, {
  required String fbAppId,
  required String fbClientToken,
  required String bundleUri,
  required String fbDisplayName,
}) {
  try {
    final isBplist =
        rawBytes.length >= 8 &&
        ascii.decode(rawBytes.sublist(0, 6), allowInvalid: true) == 'bplist';
    final xmlString = isBplist ? null : utf8.decode(rawBytes);
    final doc = xmlString == null ? null : XmlDocument.parse(xmlString);
    final before =
        (isBplist
                ? PropertyListSerialization.propertyListWithData(
                    ByteData.sublistView(rawBytes),
                  )
                : _parsePlistElement(doc!.rootElement.childElements.single))
            as Map<String, Object>;

    final after = Map<String, Object>.of(before);
    if (fbAppId.isNotEmpty) {
      _mergeFacebookScheme(after, fbAppId);
      after['FacebookAppID'] = fbAppId;
    }
    if (fbClientToken.isNotEmpty) {
      after['FacebookClientToken'] = fbClientToken;
    }
    final namePool = <Object?>[
      fbDisplayName,
      before['FacebookDisplayName'],
      before['CFBundleDisplayName'],
      before['CFBundleName'],
    ];
    after['FacebookDisplayName'] = namePool.whereType<String>().firstWhere(
      (s) => s.isNotEmpty,
      orElse: () => before['CFBundleName'] as String,
    );
    if (bundleUri.isEmpty) {
      after.remove('DfwBundleUri');
    } else {
      after['DfwBundleUri'] = bundleUri;
    }
    after.remove('PlatformPatchURL');
    after.remove('PlatformPatchSHA256');

    if (before.length == after.length &&
        after.entries.every((kv) => before[kv.key] == kv.value)) {
      return rawBytes;
    }
    if (doc == null) {
      _verifyBinaryDatesWhole(rawBytes);
      return Uint8List.sublistView(
        PropertyListSerialization.dataWithPropertyList(after),
      );
    }
    _patchXmlDictionary(doc.rootElement.childElements.single, before, after);
    final rendered = doc.toXmlString().replaceAll('\r\n', '\n');
    return utf8.encode(
      xmlString!.contains('\r\n')
          ? rendered.replaceAll('\n', '\r\n')
          : rendered,
    );
  } catch (err) {
    if (identical(err, _binaryPrecisionLoss)) rethrow;
    throw const FormatException(
      'Unable to rewrite Info.plist. Inspect XML syntax and URL scheme entries.',
    );
  }
}

void _verifyBinaryDatesWhole(Uint8List data) {
  final bd = ByteData.sublistView(data);
  final trailer = bd.lengthInBytes - 32;
  final offBytes = bd.getUint8(trailer + 6);
  final totalObjects = bd.getUint64(trailer + 8);
  var cursor = bd.getUint64(trailer + 24);
  for (var idx = 0; idx < totalObjects; idx++) {
    var pos = 0;
    for (var b = 0; b < offBytes; b++) {
      pos = (pos << 8) | bd.getUint8(cursor++);
    }
    if (bd.getUint8(pos) != 0x33) continue;
    final val = bd.getFloat64(pos + 1);
    if (val != val.truncateToDouble()) throw _binaryPrecisionLoss;
  }
}

void _mergeFacebookScheme(Map<String, Object> map, String fbAppId) {
  final desired = 'fb$fbAppId';
  final oldAppId = map['FacebookAppID'];
  final tracked = <Object>{
    desired,
    if (oldAppId != null && oldAppId != '') 'fb$oldAppId',
  };
  final urlTypes = map['CFBundleURLTypes'] as List? ?? <Object>[];
  final nextTypes = <Object>[];
  var placed = false;
  var dirty = false;

  for (final group in urlTypes.cast<Map<String, Object>>()) {
    final currentSchemes = group['CFBundleURLSchemes'] as List? ?? <Object>[];
    final filtered = <Object>[];
    for (final item in currentSchemes.cast<Object>()) {
      if (!tracked.contains(item)) {
        filtered.add(item);
      } else if (!placed) {
        filtered.add(desired);
        placed = true;
      }
    }
    final same =
        filtered.length == currentSchemes.length &&
        filtered.indexed.every((it) => it.$2 == currentSchemes[it.$1]);
    if (same) {
      nextTypes.add(group);
    } else {
      dirty = true;
      if (filtered.isNotEmpty) {
        nextTypes.add(<String, Object>{
          ...group,
          'CFBundleURLSchemes': filtered,
        });
      }
    }
  }
  if (!placed) {
    nextTypes.add(<String, Object>{
      'CFBundleURLSchemes': <Object>[desired],
    });
  }
  if (!placed || dirty) {
    map['CFBundleURLTypes'] = nextTypes;
  }
}

Object _parsePlistElement(XmlElement el) {
  switch (el.name.local) {
    case 'string':
      return el.innerText;
    case 'integer':
      return int.parse(el.innerText.trim());
    case 'dict':
      final out = <String, Object>{};
      final cursor = el.childElements.iterator;
      while (cursor.moveNext()) {
        final k = cursor.current;
        if (k.name.local != 'key' || !cursor.moveNext()) {
          throw const FormatException('Corrupt plist dict');
        }
        out[k.innerText] = _parsePlistElement(cursor.current);
      }
      return out;
    case 'array':
      return el.childElements.map(_parsePlistElement).toList();
    default:
      return el;
  }
}

XmlElement _xmlTag(String name, [Iterable<XmlNode> kids = const []]) =>
    XmlElement(XmlName(name), <XmlAttribute>[], kids);

XmlElement _serializePlistValue(Object value) => switch (value) {
  String() => _xmlTag('string', <XmlNode>[XmlText(value)]),
  int() => _xmlTag('integer', <XmlNode>[XmlText(value.toString())]),
  List() => _xmlTag('array', value.cast<Object>().map(_serializePlistValue)),
  Map<String, Object>() => _xmlTag('dict', <XmlNode>[
    for (final kv in value.entries) ...<XmlNode>[
      _xmlTag('key', <XmlNode>[XmlText(kv.key)]),
      _serializePlistValue(kv.value),
    ],
  ]),
  XmlElement() => value.copy(),
  _ => throw const FormatException('Unsupported plist element type'),
};

void _patchXmlDictionary(
  XmlElement rootDict,
  Map<String, Object> before,
  Map<String, Object> after,
) {
  final existing = <String, XmlElement>{
    for (final k in rootDict.findElements('key')) k.innerText: k,
  };
  for (final gone in before.keys.where((k) => !after.containsKey(k))) {
    final kEl = existing[gone]!;
    final vEl = kEl.nextElementSibling!;
    for (final n in <XmlElement>[kEl, vEl]) {
      final ws = n.previousSibling;
      if (ws is XmlText && ws.value.trim().isEmpty) ws.remove();
      n.remove();
    }
  }
  for (final kv in after.entries) {
    if (before[kv.key] == kv.value) continue;
    final pretty = _serializePlistValue(kv.value).toXmlString(
      pretty: true,
      level: 1,
      indent: '\t',
      preserveWhitespace: (n) => n is XmlElement && n.childElements.isEmpty,
    );
    final replacement = XmlDocument.parse(pretty).rootElement.copy();
    final keyNode = existing[kv.key];
    if (keyNode != null) {
      keyNode.nextElementSibling!.replace(replacement);
    } else {
      final list = rootDict.children;
      final last = list.isEmpty ? null : list.last;
      final pos = last is XmlText && last.value.trim().isEmpty
          ? list.length - 1
          : list.length;
      list.insertAll(pos, <XmlNode>[
        XmlText('\n\t'),
        _xmlTag('key', <XmlNode>[XmlText(kv.key)]),
        XmlText('\n\t'),
        replacement,
      ]);
    }
  }
}
