import UIKit
import WebKit

extension URL {
  static func validatedHttpWebURL(from candidate: Any?) -> URL? {
    guard let raw = candidate as? String else { return nil }
    let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard clean.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
          let comps = URLComponents(string: clean),
          let scheme = comps.scheme?.lowercased(),
          scheme == "https" || scheme == "http",
          let host = comps.host, !host.isEmpty,
          host.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
          (0...65535).contains(comps.port ?? 0) else {
      return nil
    }
    return comps.url
  }
}

struct PortalChromeConfig: Decodable {
  let isFullscreen: Bool
  let pinToSafeArea: Bool
  let canvasColorHex: Int
  let accentColorHex: Int
  let prefersLightStatus: Bool
  let enableScripts: Bool
  let allowSwipeHistory: Bool
  let closeCaption: String
  let retryCaption: String

  init(standaloneClosable: Bool) {
    isFullscreen = true
    pinToSafeArea = true
    canvasColorHex = 0x000000
    accentColorHex = 0xFFFFFF
    prefersLightStatus = true
    enableScripts = true
    allowSwipeHistory = true
    closeCaption = standaloneClosable ? "Close" : ""
    retryCaption = "Retry"
  }

  init?(dictionary: Any?) {
    guard let map = dictionary as? [String: Any],
          JSONSerialization.isValidJSONObject(map),
          let bytes = try? JSONSerialization.data(withJSONObject: map),
          let parsed = try? JSONDecoder().decode(Self.self, from: bytes),
          (0...0xFFFFFF).contains(parsed.canvasColorHex),
          (0...0xFFFFFF).contains(parsed.accentColorHex) else {
      return nil
    }
    self = parsed
  }

  var canvasColor: UIColor { Self.rgb(canvasColorHex) }
  var accentColor: UIColor { Self.rgb(accentColorHex) }

  private static func rgb(_ value: Int) -> UIColor {
    UIColor(
      red: CGFloat((value >> 16) & 255) / 255.0,
      green: CGFloat((value >> 8) & 255) / 255.0,
      blue: CGFloat(value & 255) / 255.0,
      alpha: 1.0
    )
  }
}

@MainActor
final class EmberScriptMessageProxy: NSObject, WKScriptMessageHandler {
  private let anchorURL: URL
  private let deliver: ([String: Any], URL?) -> Void

  init(anchorURL: URL, deliver: @escaping ([String: Any], URL?) -> Void) {
    self.anchorURL = anchorURL
    self.deliver = deliver
  }

  func matchesOrigin(mainFrame: Bool, proto: String, host: String, port: Int) -> Bool {
    guard mainFrame else { return false }
    let anchorProto = anchorURL.scheme?.lowercased() ?? ""
    let implicitPort = anchorProto == "https" ? 443 : 80
    let normalizedPort = port == 0 ? implicitPort : port
    let targetPort = anchorURL.port ?? implicitPort
    return proto.lowercased() == anchorProto
      && host.lowercased() == (anchorURL.host?.lowercased() ?? "")
      && normalizedPort == targetPort
  }

  func userContentController(
    _ userContentController: WKUserContentController,
    didReceive message: WKScriptMessage
  ) {
    let sec = message.frameInfo.securityOrigin
    guard matchesOrigin(
      mainFrame: message.frameInfo.isMainFrame,
      proto: sec.protocol,
      host: sec.host,
      port: sec.port
    ) else {
      EmberTraceLog.record("[portal-js] Denied untrusted frame/origin")
      return
    }
    guard let env = message.body as? [String: Any],
          let body = env["body"] as? [String: Any],
          JSONSerialization.isValidJSONObject(body) else {
      EmberTraceLog.record("[portal-js] Denied invalid envelope")
      return
    }
    let requested = URL.validatedHttpWebURL(from: env["requestedURL"])
    deliver(body, requested)
  }
}

final class PortalBrowserVC: UIViewController,
  WKNavigationDelegate,
  UIAdaptivePresentationControllerDelegate
{
  private let chrome: PortalChromeConfig
  private var activeURL: URL
  private let wkView: WKWebView
  private let spinner = UIActivityIndicatorView(style: .large)
  private let retryActionButton = UIButton(type: .system)

  var onFinished: (() -> Void)?
  var onNavEvent: ((String) -> Void)?

  init(
    address: URL,
    chrome: PortalChromeConfig,
    bootstrapJs: String = "",
    onMessage: @escaping ([String: Any], URL?) -> Void = { _, _ in }
  ) {
    self.chrome = chrome
    self.activeURL = address

    let config = WKWebViewConfiguration()
    config.allowsInlineMediaPlayback = true
    config.mediaTypesRequiringUserActionForPlayback = []
    if chrome.enableScripts && !bootstrapJs.isEmpty {
      let proxy = EmberScriptMessageProxy(anchorURL: address, deliver: onMessage)
      config.userContentController.add(proxy, name: "emberPortal")
      config.userContentController.addUserScript(
        WKUserScript(
          source: bootstrapJs,
          injectionTime: .atDocumentStart,
          forMainFrameOnly: true
        )
      )
    }
    if #available(iOS 14, *) {
      config.defaultWebpagePreferences.allowsContentJavaScript = chrome.enableScripts
    } else {
      config.preferences.javaScriptEnabled = chrome.enableScripts
    }
    wkView = WKWebView(frame: .zero, configuration: config)
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = chrome.isFullscreen ? .fullScreen : .pageSheet
    if #available(iOS 13, *) {
      isModalInPresentation = chrome.closeCaption.isEmpty
    }
  }

  required init?(coder: NSCoder) { fatalError("Unsupported") }

  override var preferredStatusBarStyle: UIStatusBarStyle {
    if chrome.prefersLightStatus { return .lightContent }
    if #available(iOS 13, *) { return .darkContent }
    return .default
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    let bg = chrome.canvasColor
    let fg = chrome.accentColor
    view.backgroundColor = bg

    wkView.navigationDelegate = self
    wkView.allowsBackForwardNavigationGestures = chrome.allowSwipeHistory
    wkView.isOpaque = false
    wkView.backgroundColor = bg
    wkView.scrollView.backgroundColor = bg
    wkView.scrollView.contentInsetAdjustmentBehavior = .never
    if #available(iOS 15, *) {
      wkView.underPageBackgroundColor = bg
    }
    wkView.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(wkView)

    retryActionButton.setTitle(chrome.retryCaption, for: .normal)
    retryActionButton.setTitleColor(fg, for: .normal)
    retryActionButton.addTarget(self, action: #selector(triggerLoad), for: .touchUpInside)
    retryActionButton.translatesAutoresizingMaskIntoConstraints = false
    retryActionButton.isHidden = true
    view.addSubview(retryActionButton)

    spinner.color = fg
    spinner.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(spinner)

    let guide = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      wkView.topAnchor.constraint(equalTo: chrome.pinToSafeArea ? guide.topAnchor : view.topAnchor),
      wkView.bottomAnchor.constraint(equalTo: chrome.pinToSafeArea ? guide.bottomAnchor : view.bottomAnchor),
      wkView.leadingAnchor.constraint(equalTo: chrome.pinToSafeArea ? guide.leadingAnchor : view.leadingAnchor),
      wkView.trailingAnchor.constraint(equalTo: chrome.pinToSafeArea ? guide.trailingAnchor : view.trailingAnchor),
      retryActionButton.centerXAnchor.constraint(equalTo: guide.centerXAnchor),
      retryActionButton.centerYAnchor.constraint(equalTo: guide.centerYAnchor),
      retryActionButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 64),
      retryActionButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
      spinner.centerXAnchor.constraint(equalTo: guide.centerXAnchor),
      spinner.centerYAnchor.constraint(equalTo: guide.centerYAnchor),
    ])

    if !chrome.closeCaption.isEmpty {
      let closeBtn = UIButton(type: .system)
      closeBtn.setTitle(chrome.closeCaption, for: .normal)
      closeBtn.setTitleColor(fg, for: .normal)
      closeBtn.backgroundColor = bg
      closeBtn.addTarget(self, action: #selector(triggerClose), for: .touchUpInside)
      closeBtn.translatesAutoresizingMaskIntoConstraints = false
      view.addSubview(closeBtn)
      NSLayoutConstraint.activate([
        closeBtn.topAnchor.constraint(equalTo: guide.topAnchor),
        closeBtn.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -8),
        closeBtn.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
        closeBtn.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
      ])
    }

    triggerLoad()
  }

  @objc private func triggerClose() {
    if presentingViewController != nil {
      dismiss(animated: true, completion: onFinished)
    } else {
      onFinished?()
    }
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    onFinished?()
  }

  @objc private func triggerLoad() {
    if !retryActionButton.isHidden {
      onNavEvent?("Retrying portal load")
    }
    retryActionButton.isHidden = true
    wkView.isHidden = false
    wkView.load(URLRequest(url: activeURL))
  }

  private func presentRetry(forURL failedURL: URL?) {
    spinner.stopAnimating()
    guard !chrome.retryCaption.isEmpty else { return }
    if let valid = URL.validatedHttpWebURL(from: failedURL?.absoluteString) {
      activeURL = valid
    }
    wkView.isHidden = true
    retryActionButton.isHidden = false
    onNavEvent?("Retry button visible")
  }

  private func reportFailure(_ error: Error) {
    let ns = error as NSError
    if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
    onNavEvent?("Portal failed (\(ns.domain), code=\(ns.code))")
    presentRetry(forURL: ns.userInfo[NSURLErrorFailingURLErrorKey] as? URL)
  }

  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    onNavEvent?("Portal nav start")
    spinner.startAnimating()
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    onNavEvent?("Portal nav finish")
    spinner.stopAnimating()
  }

  func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationResponse: WKNavigationResponse,
    decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
  ) {
    guard navigationResponse.isForMainFrame,
          let res = navigationResponse.response as? HTTPURLResponse else {
      decisionHandler(.allow)
      return
    }
    onNavEvent?("Main frame HTTP \(res.statusCode)")
    if !chrome.retryCaption.isEmpty && res.statusCode >= 400 {
      presentRetry(forURL: res.url)
      decisionHandler(.cancel)
    } else {
      decisionHandler(.allow)
    }
  }

  func webView(
    _ webView: WKWebView,
    didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: Error
  ) {
    reportFailure(error)
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    reportFailure(error)
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    onNavEvent?("WebKit content process died")
    presentRetry(forURL: webView.url)
  }
}
