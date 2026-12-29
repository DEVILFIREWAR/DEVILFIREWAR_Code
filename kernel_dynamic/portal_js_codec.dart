part of 'kernel.dart';

const String _portalBootstrapJs = r'''
(function () {
  var api = window.iosapp;
  if (!api) {
    api = {};
    window.iosapp = api;
  }
  api.postMessage = function (action, args) {
    if (typeof action !== 'string') return;
    if (!action.trim()) return;
    if (typeof args === 'string') {
      try { args = JSON.parse(args); } catch (err) { return; }
    }
    var params = args || {};
    if (typeof params !== 'object' || Array.isArray(params)) return;
    var msg = { body: { name: action, parameters: params } };
    if (action === 'openWindow' && typeof params.url === 'string') {
      msg.requestedURL = params.url;
    }
    window.webkit.messageHandlers.emberPortal.postMessage(msg);
  };
})();
''';

Map<String, Object> _ignorePortalMsg(String cause) {
  _traceOut?.call('[portal-js] Skipped: $cause');
  return <String, Object>{};
}

Map<String, Object> _translatePortalMessage(Map<Object?, Object?> input) {
  final rawEvent = input['name'];
  final rawMap = input['parameters'];
  if (rawEvent is! String || rawMap is! Map) {
    return _ignorePortalMsg('missing name or parameters');
  }
  if (rawEvent == 'openWindow') {
    final link = rawMap['url'];
    if (link is! String || link.isEmpty) {
      return _ignorePortalMsg('openWindow missing url');
    }
    _traceOut?.call('[portal-js] -> openExternalLink');
    return <String, Object>{'directive': 'openExternalLink', 'href': link};
  }

  final amountField = rawMap['value'] ?? 0;
  if (amountField is! num && amountField is! String) {
    return _ignorePortalMsg('bad value type');
  }
  final numeric = num.tryParse(amountField.toString());
  if (numeric == null || !numeric.isFinite) {
    return _ignorePortalMsg('non-finite value');
  }

  final key = rawEvent.trim().toLowerCase();
  if (key.isEmpty) return _ignorePortalMsg('empty event key');

  final curr = rawMap['currency'];
  if (key == 'purchased') {
    if (curr is! String || curr.isEmpty) {
      return _ignorePortalMsg('purchased missing currency');
    }
    _traceOut?.call('[portal-js] -> recordPurchase');
    return <String, Object>{
      'directive': 'recordPurchase',
      'label': key,
      'sum': numeric,
      'unit': curr,
    };
  }

  const aliases = <String, String>{
    'completeregistration': 'fb_mobile_complete_registration',
    'addtowishlist': 'fb_mobile_add_to_wishlist',
    'addtocart': 'fb_mobile_add_to_cart',
  };
  _traceOut?.call('[portal-js] -> recordEvent');
  return <String, Object>{
    'directive': 'recordEvent',
    'label': aliases[key] ?? key,
    'sum': numeric,
    'unit': curr is String ? curr : '',
  };
}
