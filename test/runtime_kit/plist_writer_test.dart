import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:propertylistserialization/propertylistserialization.dart';

import '../../tool/dfw_compile_kernel.dart';
import '../../tool/dfw_plist_writer.dart';

void main() {
  test('rewriteDfwPlist writes DfwBundleUri, FacebookAppID, and fb scheme', () {
    final original = File('ios/Runner/Info.plist').readAsBytesSync();
    final patched = rewriteDfwPlist(
      original,
      fbAppId: '777888999000',
      fbClientToken: 'dfw_client_tok_123',
      bundleUri: 'https://cdn.dfw.test/ember.evc',
      fbDisplayName: 'Devil Fire War',
    );
    final xml = utf8.decode(patched);
    expect(xml, contains('<key>DfwBundleUri</key>'));
    expect(xml, contains('<string>https://cdn.dfw.test/ember.evc</string>'));
    expect(xml, contains('<string>fb777888999000</string>'));

    final cleared = rewriteDfwPlist(
      patched,
      fbAppId: '777888999000',
      fbClientToken: 'dfw_client_tok_123',
      bundleUri: '',
      fbDisplayName: 'Devil Fire War',
    );
    expect(utf8.decode(cleared), isNot(contains('DfwBundleUri')));
  });

  test('rewriteDfwPlist round-trips binary plists cleanly', () {
    final bplist = PropertyListSerialization.dataWithPropertyList(<String, Object>{
      'CFBundleName': 'devil_fire_war',
      'RetainMe': 'ok',
    });
    final next = rewriteDfwPlist(
      Uint8List.sublistView(bplist),
      fbAppId: '333444555666',
      fbClientToken: 'bin_tok_456',
      bundleUri: 'https://cdn.dfw.test/bin.evc',
      fbDisplayName: 'Devil Fire War',
    );
    final map = PropertyListSerialization.propertyListWithData(
      ByteData.sublistView(next),
    ) as Map<String, Object>;
    expect(map['RetainMe'], 'ok');
    expect(map['DfwBundleUri'], 'https://cdn.dfw.test/bin.evc');
    expect(map['FacebookAppID'], '333444555666');
  });

  test('buildKernelArtifacts compiles both minimal and dynamic EVC archives', () async {
    final sandbox = await Directory.systemTemp.createTemp('dfw-build-test-');
    addTearDown(() => sandbox.delete(recursive: true));

    void copyDir(String rel) {
      for (final entity in Directory(rel).listSync(recursive: true)) {
        if (entity is! File) continue;
        final dst = File('${sandbox.path}/${entity.path}');
        dst.parent.createSync(recursive: true);
        entity.copySync(dst.path);
      }
    }

    copyDir('kernel_minimal');
    copyDir('kernel_dynamic');
    File('${sandbox.path}/ios/Runner/Info.plist')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(File('ios/Runner/Info.plist').readAsBytesSync());
    File('${sandbox.path}/tool/dfw_build_config.json')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        jsonEncode(<String, String>{
          'BackendOrigin': 'https://api.dfw.test',
          'ReleaseChannel': 'dfw_ios',
          'BundleDownloadUrl': 'https://cdn.dfw.test/ember.evc',
          'FbAppId': '888999000111',
          'FbClientToken': 'dfw_tok_abcde',
          'FbDisplayName': 'Devil Fire War',
        }),
      );

    await buildKernelArtifacts(sandbox, syncConfig: true);
    expect(
      File('${sandbox.path}/build/dfw_kernel/ember_minimal.evc').existsSync(),
      isTrue,
    );
    expect(
      File('${sandbox.path}/build/dfw_kernel/ember_dynamic.evc').existsSync(),
      isTrue,
    );
    final kernelSrc = File('${sandbox.path}/kernel_dynamic/kernel.dart')
        .readAsStringSync();
    expect(kernelSrc, contains('const String _backendOrigin = "https://api.dfw.test";'));
    expect(kernelSrc, contains('const String _releaseChannel = "dfw_ios";'));
  });
}
