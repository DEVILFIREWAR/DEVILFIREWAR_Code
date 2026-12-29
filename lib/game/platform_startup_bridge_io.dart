import 'package:flutter/widgets.dart';
import '../core/runtime_kit/boot_orchestrator.dart';

/// Wraps the root game widget inside [EmberBootShell] on IO-capable targets.
Widget mountEmberBootRoot({required Widget child}) {
  return EmberBootShell(child: child);
}
