import AppTrackingTransparency
import FacebookCore
import Flutter
import UIKit

enum EmberTraceLog {
  static let active =
    Bundle.main.object(forInfoDictionaryKey: "DfwTraceEnabled") as? Bool ?? false
  private static let startedAt = ProcessInfo.processInfo.systemUptime

  static func record(_ line: String) {
    guard active else { return }
    let elapsed = Int((ProcessInfo.processInfo.systemUptime - startedAt) * 1000)
    NSLog("[dfw-kernel] [ios +%ldms] %@", elapsed, line)
  }
}

private enum IpcCommand {
  case queryDeviceSnapshot
  case promptAttDialog
  case activateFbAnalytics(fbId: String, fbToken: String)
  case presentStandalonePage(address: URL, closable: Bool)
  case presentPortalOverlay(address: URL, chrome: PortalChromeConfig, js: String, tag: String)
  case dismissPortalOverlay(tag: String?)

  enum ParseFailure: Error {
    case unknownMethod
    case invalidArgs(code: String, message: String)
  }

  static func decode(_ call: FlutterMethodCall) -> Result<IpcCommand, ParseFailure> {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "queryDeviceSnapshot":
      return .success(.queryDeviceSnapshot)
    case "promptAttDialog":
      return .success(.promptAttDialog)
    case "dismissPortalOverlay":
      return .success(.dismissPortalOverlay(tag: args["sessionTag"] as? String))
    case "activateFbAnalytics":
      guard let id = args["fbId"] as? String, !id.isEmpty,
            let token = args["fbToken"] as? String, !token.isEmpty else {
        return .failure(.invalidArgs(code: "missing_fb_creds", message: "Missing FB credentials."))
      }
      return .success(.activateFbAnalytics(fbId: id, fbToken: token))
    case "presentStandalonePage":
      guard let url = URL.validatedHttpWebURL(from: args["address"]) else {
        return .failure(.invalidArgs(code: "bad_address", message: "Invalid web address."))
      }
      return .success(.presentStandalonePage(address: url, closable: args["closable"] as? Bool ?? true))
    case "presentPortalOverlay":
      guard let url = URL.validatedHttpWebURL(from: args["address"]) else {
        return .failure(.invalidArgs(code: "bad_address", message: "Invalid web address."))
      }
      guard let chrome = PortalChromeConfig(dictionary: args["chrome"]),
            let js = args["bootstrapJs"] as? String,
            let tag = args["sessionTag"] as? String, !tag.isEmpty else {
        return .failure(.invalidArgs(code: "bad_chrome", message: "Invalid portal chrome options."))
      }
      return .success(.presentPortalOverlay(address: url, chrome: chrome, js: js, tag: tag))
    default:
      return .failure(.unknownMethod)
    }
  }
}

private enum BridgeDirective {
  case openExternalLink(URL)
  case recordPurchase(amount: Double, currency: String)
  case recordEvent(name: String, amount: Double, currency: String)

  static func decode(_ payload: [String: Any], requestedURL: URL?) -> BridgeDirective? {
    switch payload["directive"] as? String {
    case "openExternalLink":
      guard let url = URL.validatedHttpWebURL(from: payload["href"]), url == requestedURL else {
        return nil
      }
      return .openExternalLink(url)
    case "recordPurchase":
      guard let sum = payload["sum"] as? NSNumber, sum.doubleValue.isFinite,
            let unit = payload["unit"] as? String, !unit.isEmpty else {
        return nil
      }
      return .recordPurchase(amount: sum.doubleValue, currency: unit)
    case "recordEvent":
      guard let label = payload["label"] as? String, !label.isEmpty,
            let sum = payload["sum"] as? NSNumber, sum.doubleValue.isFinite,
            let unit = payload["unit"] as? String else {
        return nil
      }
      return .recordEvent(name: label, amount: sum.doubleValue, currency: unit)
    default:
      return nil
    }
  }
}

@MainActor
final class RuntimeIpcHost: NSObject {
  private enum AttState {
    case idle
    case prompting
  }

  private var capturedLaunchOptions: [UIApplication.LaunchOptionsKey: Any]?
  private var fbReady = false
  private var attState: AttState = .idle
  private var attListeners: [FlutterResult] = []
  private var channel: FlutterMethodChannel?
  private let portalPresenter = PortalWindowPresenter()

  func captureLaunch(_ launchOptions: [UIApplication.LaunchOptionsKey: Any]?) {
    capturedLaunchOptions = launchOptions
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleDidBecomeActive),
      name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
  }

  func install(onto registry: FlutterPluginRegistry) {
    guard channel == nil else { return }
    guard let registrar = registry.registrar(forPlugin: "dfw.ember/runtime_ipc") else { return }
    let ipc = FlutterMethodChannel(
      name: "dfw.ember/runtime_ipc",
      binaryMessenger: registrar.messenger()
    )
    channel = ipc
    portalPresenter.onClosedTag = { [weak self] tag in
      self?.channel?.invokeMethod("notifyPortalClosed", arguments: tag)
    }
    ipc.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "ipc_closed", message: "Runtime host released.", details: nil))
        return
      }
      self.dispatch(call, reply: result, presenter: registrar.viewController)
    }
  }

  private func dispatch(
    _ call: FlutterMethodCall,
    reply: @escaping FlutterResult,
    presenter: UIViewController?
  ) {
    switch IpcCommand.decode(call) {
    case .failure(.unknownMethod):
      reply(FlutterMethodNotImplemented)
    case .failure(.invalidArgs(let code, let message)):
      reply(FlutterError(code: code, message: message, details: nil))
    case .success(.queryDeviceSnapshot):
      reply(buildDeviceSnapshot())
    case .success(.promptAttDialog):
      attListeners.append(reply)
      advanceAttMachine()
    case .success(.dismissPortalOverlay(let tag)):
      if let tag = tag { portalPresenter.dismiss(sessionTag: tag) }
      reply(nil)
    case .success(.activateFbAnalytics(let fbId, let fbToken)):
      if !fbReady {
        Settings.shared.appID = fbId
        Settings.shared.clientToken = fbToken
        _ = ApplicationDelegate.shared.application(
          UIApplication.shared,
          didFinishLaunchingWithOptions: capturedLaunchOptions
        )
        propagateAttConsent(ATTrackingManager.trackingAuthorizationStatus)
        fbReady = true
        AppEvents.shared.activateApp()
        EmberTraceLog.record("[fb] Configured and activated")
      }
      reply(nil)
    case .success(.presentStandalonePage(let address, let closable)):
      guard let presenter = presenter, locateWindow(from: presenter) != nil else {
        reply(FlutterError(code: "no_host_window", message: "No active window.", details: nil))
        return
      }
      guard presenter.presentedViewController == nil else {
        reply(FlutterError(code: "modal_in_use", message: "Another modal is active.", details: nil))
        return
      }
      let browser = PortalBrowserVC(
        address: address,
        chrome: PortalChromeConfig(standaloneClosable: closable)
      )
      presenter.present(browser, animated: true) { reply(nil) }
    case .success(.presentPortalOverlay(let address, let chrome, let js, let tag)):
      guard let presenter = presenter, let hostWin = locateWindow(from: presenter) else {
        reply(FlutterError(code: "no_host_window", message: "No active window.", details: nil))
        return
      }
      if portalPresenter.currentTag == tag {
        reply(nil)
        return
      }
      let browser = PortalBrowserVC(address: address, chrome: chrome, bootstrapJs: js) {
        [weak self] message, requestedURL in
        guard self?.portalPresenter.currentTag == tag else { return }
        self?.channel?.invokeMethod("dispatchPortalMessage", arguments: message) { res in
          guard self?.portalPresenter.currentTag == tag,
                let map = res as? [String: Any],
                let directive = BridgeDirective.decode(map, requestedURL: requestedURL) else {
            return
          }
          self?.applyDirective(directive)
        }
      }
      guard portalPresenter.present(browser, over: hostWin, sessionTag: tag) else {
        reply(FlutterError(code: "portal_busy", message: "Cannot create portal window.", details: nil))
        return
      }
      reply(nil)
    }
  }

  private func applyDirective(_ directive: BridgeDirective) {
    switch directive {
    case .openExternalLink(let url):
      UIApplication.shared.open(url, options: [:]) { ok in
        EmberTraceLog.record("[portal-js] External open=\(ok)")
      }
    case .recordPurchase(let amount, let currency):
      guard fbReady else { return }
      AppEvents.shared.logPurchase(amount: amount, currency: currency)
    case .recordEvent(let name, let amount, let currency):
      guard fbReady else { return }
      let params: [AppEvents.ParameterName: Any] = currency.isEmpty ? [:] : [.currency: currency]
      AppEvents.shared.logEvent(
        AppEvents.Name(rawValue: name),
        valueToSum: amount,
        parameters: params
      )
    }
  }

  private func locateWindow(from vc: UIViewController) -> UIWindow? {
    var node: UIViewController? = vc
    while let current = node {
      if let win = current.viewIfLoaded?.window { return win }
      node = current.presentedViewController
    }
    return nil
  }

  private func buildDeviceSnapshot() -> [String: String] {
    let tz = TimeZone.autoupdatingCurrent
    let lang = Locale.preferredLanguages.first ?? Locale.current.identifier
    var snap: [String: String] = [
      "language": lang,
      "region": Locale(identifier: lang).regionCode ?? Locale.current.regionCode ?? "",
      "timezone": tz.identifier,
      "offsetMinutes": String(tz.secondsFromGMT() / 60),
      "DfwTraceEnabled": String(EmberTraceLog.active),
    ]
    for key in [
      "DfwBundleUri",
      "DfwSandboxPreviewUrl",
      "DfwLegalUrl",
      "FacebookAppID",
      "FacebookClientToken",
    ] {
      snap[key] = Bundle.main.object(forInfoDictionaryKey: key) as? String
    }
    if let bid = Bundle.main.bundleIdentifier,
       let domain = UserDefaults.standard.persistentDomain(forName: bid) {
      for (k, v) in domain where k.hasPrefix("dfw_prev.") {
        snap[k] = v as? String
      }
    }
    do {
      snap["cacheDir"] = try prepareKernelCacheDir().path
    } catch {
      EmberTraceLog.record("[cache] Failed to prepare dir (\((error as NSError).code))")
    }
    return snap
  }

  private func prepareKernelCacheDir() throws -> URL {
    let fm = FileManager.default
    let support = try fm.url(
      for: .applicationSupportDirectory,
      in: .userDomainMask,
      appropriateFor: nil,
      create: true
    )
    let target = support.appendingPathComponent("DfwKernelCache", isDirectory: true)
    try fm.createDirectory(at: target, withIntermediateDirectories: true)
    return target
  }

  @objc private func handleDidBecomeActive() {
    if fbReady {
      propagateAttConsent(ATTrackingManager.trackingAuthorizationStatus)
    }
    advanceAttMachine()
  }

  private func advanceAttMachine() {
    guard !attListeners.isEmpty, attState == .idle else { return }
    let status = ATTrackingManager.trackingAuthorizationStatus
    guard status == .notDetermined else {
      resolveAttListeners(status)
      return
    }
    guard UIApplication.shared.applicationState == .active else {
      EmberTraceLog.record("[att] Waiting for active scene")
      return
    }
    attState = .prompting
    ATTrackingManager.requestTrackingAuthorization { [weak self] outcome in
      DispatchQueue.main.async {
        guard let self = self else { return }
        self.attState = .idle
        if outcome == .notDetermined && UIApplication.shared.applicationState != .active {
          return
        }
        self.resolveAttListeners(outcome)
      }
    }
  }

  private func resolveAttListeners(_ status: ATTrackingManager.AuthorizationStatus) {
    let batch = attListeners
    attListeners.removeAll()
    for cb in batch { cb(Int(status.rawValue)) }
  }

  private func propagateAttConsent(_ status: ATTrackingManager.AuthorizationStatus) {
    let ok = status == .authorized
    Settings.shared.isAdvertiserIDCollectionEnabled = ok
    if #unavailable(iOS 17.0) {
      Settings.shared.isAdvertiserTrackingEnabled = ok
    }
  }
}
