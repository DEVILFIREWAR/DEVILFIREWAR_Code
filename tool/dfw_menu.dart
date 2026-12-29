import 'dart:io';

import 'dfw_compile_kernel.dart' as compile_cmd;
import 'dfw_prepare_ios.dart' as prepare_cmd;
import 'dfw_sync_config.dart' as sync_cmd;

Future<void> main() async {
  final items = <String, ({String name, Future<void> Function() call})>{
    '1': (
      name: '同步配置并编译 minimal + dynamic 内核',
      call: () => prepare_cmd.main(<String>[]),
    ),
    '2': (
      name: '仅同步 tool/dfw_build_config.json',
      call: () => sync_cmd.main(<String>[]),
    ),
    '3': (
      name: '仅编译动态内核 ember_dynamic.evc',
      call: () => compile_cmd.main(<String>['--dynamic-only']),
    ),
    '4': (
      name: '直接编译两个内核 EVC',
      call: () => compile_cmd.main(<String>[]),
    ),
  };

  while (true) {
    stdout.writeln('\n=== Devil Fire War iOS 内核工具 ===');
    for (final kv in items.entries) {
      stdout.writeln('  ${kv.key}. ${kv.value.name}');
    }
    stdout.writeln('  0. 退出');
    stdout.write('输入选项 > ');
    await stdout.flush();
    final raw = stdin.readLineSync()?.trim();
    if (raw == null || raw == '0' || raw.toLowerCase() == 'q') return;
    final found = items[raw];
    if (found == null) {
      stderr.writeln('无效选项。');
      continue;
    }
    exitCode = 0;
    await found.call();
    stdout.writeln(exitCode == 0 ? '成功。' : '失败（code=$exitCode）。');
  }
}
