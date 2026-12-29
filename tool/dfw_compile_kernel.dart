import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:dart_eval/dart_eval.dart' show Compiler, Program;
import 'package:devil_fire_war/core/runtime_kit/dfw_kernel_spec.dart';

import 'dfw_file_txn.dart';
import 'dfw_sync_config.dart' show buildDfwSyncPlan, readDfwBuildConfig;

enum KernelArtifactKind {
  minimal('kernel_minimal', 'ember_minimal.evc'),
  dynamic('kernel_dynamic', 'ember_dynamic.evc');

  const KernelArtifactKind(this.folder, this.fileName);
  final String folder;
  final String fileName;
}

Future<void> main(List<String> args) async {
  if (args.any((a) => !const <String>{'--dynamic-only', '--sign'}.contains(a))) {
    stderr.writeln(
      'Usage: dart run tool/dfw_compile_kernel.dart [--dynamic-only] [--sign]',
    );
    exitCode = 64;
    return;
  }
  try {
    await buildKernelArtifacts(
      File.fromUri(Platform.script).parent.parent,
      dynamicOnly: args.contains('--dynamic-only'),
      withSignature: args.contains('--sign'),
    );
  } catch (err) {
    stderr.writeln('DFW kernel compilation failed ($err)');
    exitCode = 1;
  }
}

Future<void> buildKernelArtifacts(
  Directory workspace, {
  bool syncConfig = false,
  bool dynamicOnly = false,
  bool withSignature = false,
}) => withDfwWorkspaceLock(workspace, () async {
  final rootUri = workspace.absolute.uri;
  final cfg = readDfwBuildConfig(workspace);
  final syncPlan = syncConfig ? buildDfwSyncPlan(workspace, cfg) : null;
  final signer = withSignature || cfg.bundleDownloadUri?.scheme == 'http'
      ? await _readPublisherSeed()
      : null;

  final writes = <File, List<int>>{};
  for (final kind in KernelArtifactKind.values) {
    if (dynamicOnly && kind != KernelArtifactKind.dynamic) continue;
    final srcMap = loadKernelDartFiles(
      Directory.fromUri(rootUri.resolve(kind.folder)),
    );
    if (kind == KernelArtifactKind.dynamic && syncPlan != null) {
      srcMap['kernel.dart'] = syncPlan.dynamicKernelSource.replaceAll(
        '\r\n',
        '\n',
      );
    }
    final compiled = compileEmberKernel(srcMap);
    final prog = Program.read(Uint8List.fromList(compiled).buffer);
    final ok = prog.typedProgram.exports.any(
      (e) => e.library == dfwEvalLibrary && e.name == dfwEvalEntry,
    );
    if (!ok) {
      throw FormatException(
        'Missing $dfwEvalEntry in ${kind.folder}/kernel.dart',
      );
    }
    File dest(String sub) =>
        File.fromUri(rootUri.resolve('build/$sub/${kind.fileName}'));
    writes[dest('dfw_kernel')] = compiled;
    if (signer != null) {
      writes[dest('dfw_signed')] = await attachEd25519Tail(compiled, signer);
    }
  }

  applyTransactionalWrites(<File, List<int>>{...?syncPlan?.writes, ...writes});
  if (syncPlan != null) {
    stdout.writeln('Updated ios/Runner/Info.plist and kernel_dynamic/kernel.dart');
  }
  for (final f in writes.keys) {
    stdout.writeln('Built ${f.path}');
  }
});

Future<SimpleKeyPair> _readPublisherSeed() async {
  final env = Platform.environment;
  final seedPath =
      env['PLATFORM_PATCH_SIGNING_KEY'] ??
      env['PLATFORM_EVC_SIGNING_KEY'] ??
      (Platform.isWindows
          ? '${env['LOCALAPPDATA']}/ios_flutter/evc-signing/ed25519.seed'
          : '${env['HOME']}/.config/ios_flutter/evc-signing/ed25519.seed');
  final rawSeed = await File(seedPath).readAsBytes();
  if (rawSeed.length != 32) {
    throw const FormatException('Expected 32-byte Ed25519 seed file');
  }
  final kp = await Ed25519().newKeyPairFromSeed(rawSeed);
  final pub = await kp.extractPublicKey();
  if (base64Encode(pub.bytes) != EmberKeyMaterial.defaultPublicKeyBase64) {
    throw StateError('Seed public key does not match embedded key material');
  }
  return kp;
}

Future<List<int>> attachEd25519Tail(
  List<int> payload,
  SimpleKeyPair keyPair,
) async {
  final sig = await Ed25519().sign(payload, keyPair: keyPair);
  return <int>[...payload, ...sig.bytes];
}

Map<String, String> loadKernelDartFiles([Directory? dir]) {
  final folder = (dir ?? Directory(KernelArtifactKind.dynamic.folder)).absolute;
  final items = folder
      .listSync(recursive: true, followLinks: false)
      .whereType<File>();
  return <String, String>{
    for (final file in items)
      if (file.path.endsWith('.dart'))
        Uri.decodeComponent(file.uri.path.substring(folder.uri.path.length)):
            file.readAsStringSync().replaceAll('\r\n', '\n'),
  };
}

List<int> compileEmberKernel(Map<String, String> files) {
  if (!files.containsKey('kernel.dart')) {
    throw const FormatException('Missing kernel.dart');
  }
  final compiler = Compiler()..entrypoints.add(dfwEvalLibrary);
  return compiler.compile(<String, Map<String, String>>{
    dfwEvalNamespace: files,
  }).write();
}
