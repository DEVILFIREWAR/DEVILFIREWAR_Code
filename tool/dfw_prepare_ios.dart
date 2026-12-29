import 'dart:io';

import 'dfw_compile_kernel.dart' show buildKernelArtifacts;

Future<void> main(List<String> args) async {
  if (args.any((a) => !const <String>{'--sign'}.contains(a))) {
    stderr.writeln('Usage: dart run tool/dfw_prepare_ios.dart [--sign]');
    exitCode = 64;
    return;
  }
  final workspace = File.fromUri(Platform.script).parent.parent;
  try {
    await buildKernelArtifacts(
      workspace,
      syncConfig: true,
      withSignature: args.contains('--sign'),
    );
    stdout.writeln('Devil Fire War iOS configuration and kernel EVC files ready.');
  } catch (err) {
    stderr.writeln('DFW iOS preparation failed ($err)');
    exitCode = 1;
  }
}
