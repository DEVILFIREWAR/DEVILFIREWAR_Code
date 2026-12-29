import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

import 'dfw_file_txn.dart';
import 'dfw_plist_writer.dart';

Future<void> main(List<String> args) async {
  if (args.isNotEmpty) {
    stderr.writeln('Usage: dart run tool/dfw_sync_config.dart');
    exitCode = 64;
    return;
  }
  try {
    await runDfwConfigSync(File.fromUri(Platform.script).parent.parent);
  } catch (err) {
    stderr.writeln('DFW config sync failed ($err)');
    exitCode = 1;
  }
}

Future<void> runDfwConfigSync(Directory workspace) =>
    withDfwWorkspaceLock(workspace, () async {
      final plan = buildDfwSyncPlan(workspace, readDfwBuildConfig(workspace));
      applyTransactionalWrites(plan.writes);
      stdout.writeln(
        'Synced ios/Runner/Info.plist and kernel_dynamic/kernel.dart.',
      );
    });

typedef DfwBuildConfig = ({
  String fbAppId,
  String fbClientToken,
  String fbDisplayName,
  String? backendOrigin,
  String? releaseChannel,
  Uri? bundleDownloadUri,
});

DfwBuildConfig readDfwBuildConfig(Directory workspace) {
  final cfgFile = File.fromUri(
    workspace.absolute.uri.resolve('tool/dfw_build_config.json'),
  );
  final Object? raw;
  try {
    raw = jsonDecode(cfgFile.readAsStringSync());
  } on FormatException catch (e) {
    throw FormatException(
      'Malformed JSON in tool/dfw_build_config.json',
      null,
      e.offset,
    );
  }
  if (raw is! Map<String, dynamic>) {
    throw const FormatException(
      'tool/dfw_build_config.json must contain an object',
    );
  }
  final obj = raw;
  String pickString(String key, {bool optional = false}) {
    final val = obj.containsKey(key) ? obj[key] : (optional ? '' : null);
    if (val is! String) throw FormatException('$key must be a string');
    return val.trim();
  }

  final fbAppId = pickString('FbAppId', optional: true);
  if (fbAppId.isNotEmpty && !RegExp(r'^[0-9]+$').hasMatch(fbAppId)) {
    throw const FormatException('FbAppId must contain digits only');
  }
  final origin = obj.containsKey('BackendOrigin')
      ? pickString('BackendOrigin')
      : null;
  if (origin != null && origin.isNotEmpty) {
    final u = _validateHttpUrl(origin, 'BackendOrigin');
    if (u.hasQuery || u.hasFragment || u.userInfo.isNotEmpty) {
      throw const FormatException(
        'BackendOrigin must only include scheme, host, optional port, and path',
      );
    }
  }
  final channel = obj.containsKey('ReleaseChannel')
      ? pickString('ReleaseChannel')
      : null;
  final bundleStr = pickString('BundleDownloadUrl');
  final bundleUri = bundleStr.isEmpty
      ? null
      : _validateHttpUrl(bundleStr, 'BundleDownloadUrl');

  return (
    fbAppId: fbAppId,
    fbClientToken: pickString('FbClientToken', optional: true),
    fbDisplayName: pickString('FbDisplayName', optional: true),
    backendOrigin: origin?.replaceFirst(RegExp(r'/+$'), ''),
    releaseChannel: channel,
    bundleDownloadUri: bundleUri,
  );
}

({String dynamicKernelSource, Map<File, List<int>> writes}) buildDfwSyncPlan(
  Directory workspace,
  DfwBuildConfig cfg,
) {
  final rootUri = workspace.absolute.uri;
  final plistFile = File.fromUri(rootUri.resolve('ios/Runner/Info.plist'));
  final patchedPlist = rewriteDfwPlist(
    plistFile.readAsBytesSync(),
    fbAppId: cfg.fbAppId,
    fbClientToken: cfg.fbClientToken,
    bundleUri: cfg.bundleDownloadUri?.toString() ?? '',
    fbDisplayName: cfg.fbDisplayName,
  );
  final kernelFile = File.fromUri(rootUri.resolve('kernel_dynamic/kernel.dart'));
  final prevSrc = kernelFile.readAsStringSync();
  final nextSrc = patchKernelConstants(
    prevSrc,
    backendOrigin: cfg.backendOrigin,
    releaseChannel: cfg.releaseChannel,
  );
  return (
    dynamicKernelSource: nextSrc,
    writes: <File, List<int>>{
      plistFile: patchedPlist,
      if (nextSrc != prevSrc) kernelFile: utf8.encode(nextSrc),
    },
  );
}

Uri _validateHttpUrl(String text, String field) {
  try {
    final u = Uri.parse(text);
    if ((u.scheme == 'http' || u.scheme == 'https') &&
        u.host.isNotEmpty &&
        !RegExp(r'[\s\\]').hasMatch(text) &&
        u.port > 0 &&
        u.port <= 65535) {
      return u;
    }
  } on FormatException {
    // Fall through to safe error below.
  }
  throw FormatException('$field must be an HTTP or HTTPS URL');
}

String patchKernelConstants(
  String source, {
  String? backendOrigin,
  String? releaseChannel,
}) {
  final targets = <String, String>{
    '_backendOrigin': ?backendOrigin,
    '_releaseChannel': ?releaseChannel,
  };
  if (targets.isEmpty) return source;

  final ast = parseString(content: source, path: 'kernel.dart').unit;
  final edits = <({Expression expr, String nextVal})>[];
  for (final decl in ast.declarations.whereType<TopLevelVariableDeclaration>()) {
    for (final v in decl.variables.variables) {
      final name = v.name.lexeme;
      final nextVal = targets.remove(name);
      if (nextVal == null) continue;
      final init = v.initializer;
      if (!decl.variables.isConst || init is! StringLiteral) {
        throw FormatException(
          '$name must be a top-level const String in kernel_dynamic/kernel.dart',
        );
      }
      if (init.stringValue != nextVal) {
        edits.add((expr: init, nextVal: nextVal));
      }
    }
  }
  if (targets.isNotEmpty) {
    throw FormatException(
      'Missing ${targets.keys.join(', ')} in kernel_dynamic/kernel.dart',
    );
  }
  var updated = source;
  for (final e in edits.reversed) {
    final quoted = jsonEncode(e.nextVal).replaceAll(r'$', r'\$');
    updated = updated.replaceRange(e.expr.offset, e.expr.end, quoted);
  }
  return updated;
}
