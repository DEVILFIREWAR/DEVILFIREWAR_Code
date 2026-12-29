import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel emberIpcChannel = MethodChannel('dfw.ember/runtime_ipc');

bool get isRunningOnIosDevice =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

abstract final class EmberIpcAction {
  static const String queryDeviceSnapshot = 'queryDeviceSnapshot';
  static const String promptAttDialog = 'promptAttDialog';
  static const String activateFbAnalytics = 'activateFbAnalytics';
  static const String presentStandalonePage = 'presentStandalonePage';
  static const String presentPortalOverlay = 'presentPortalOverlay';
  static const String dismissPortalOverlay = 'dismissPortalOverlay';
  static const String dispatchPortalMessage = 'dispatchPortalMessage';
  static const String notifyPortalClosed = 'notifyPortalClosed';
}

/// Dispatches standalone web sheet and portal overlay commands over IPC.
abstract final class EmberPortalGateway {
  static Future<void> openStandaloneWeb({
    required String address,
    bool closable = true,
  }) {
    if (!isRunningOnIosDevice) {
      throw UnsupportedError('Standalone web sheet requires iOS');
    }
    return emberIpcChannel.invokeMethod<void>(
      EmberIpcAction.presentStandalonePage,
      <String, Object>{'address': address, 'closable': closable},
    );
  }

  static Future<void> showPortalWeb({
    required String sessionTag,
    required String address,
    required Map chrome,
    required String bootstrapJs,
  }) async {
    if (!isRunningOnIosDevice) return;
    await emberIpcChannel.invokeMethod<void>(
      EmberIpcAction.presentPortalOverlay,
      <String, Object>{
        'sessionTag': sessionTag,
        'address': address,
        'chrome': chrome,
        'bootstrapJs': bootstrapJs,
      },
    );
  }

  static Future<void> closePortalWeb(String sessionTag) async {
    if (!isRunningOnIosDevice) return;
    await emberIpcChannel.invokeMethod<void>(
      EmberIpcAction.dismissPortalOverlay,
      <String, Object>{'sessionTag': sessionTag},
    );
  }
}
