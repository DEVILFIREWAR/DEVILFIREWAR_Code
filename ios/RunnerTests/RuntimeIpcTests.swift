import Flutter
import UIKit
import WebKit
import XCTest
@testable import Runner

class RuntimeIpcTests: XCTestCase {

  private let sampleChrome: [String: Any] = [
    "isFullscreen": true, "pinToSafeArea": true, "prefersLightStatus": true,
    "canvasColorHex": 0, "accentColorHex": 0xFFFFFF,
    "enableScripts": true, "allowSwipeHistory": false,
    "closeCaption": "", "retryCaption": "Retry",
  ]

  @MainActor
  func testSceneDelegateOwnsFlutterRoot() throws {
    let scene = try XCTUnwrap(
      UIApplication.shared.connectedScenes.first { $0.delegate is FlutterSceneDelegate }
    )
    let win = try XCTUnwrap((scene.delegate as? FlutterSceneDelegate)?.window)
    XCTAssertTrue(win.windowScene === scene)
    let root = try XCTUnwrap(win.rootViewController)
    XCTAssertTrue(root.isKind(of: try XCTUnwrap(NSClassFromString("FlutterViewController"))))
  }

  @MainActor
  func testPortalWindowIsolatesSessionTags() throws {
    let scene = try XCTUnwrap(
      UIApplication.shared.connectedScenes.first { $0.delegate is FlutterSceneDelegate } as? UIWindowScene
    )
    let mainWin = try XCTUnwrap((scene.delegate as? FlutterSceneDelegate)?.window)
    let presenter = PortalWindowPresenter()
    var closed: [String] = []
    presenter.onClosedTag = { closed.append($0) }
    defer { presenter.dismiss(sessionTag: "dfw-1") }

    var chrome = sampleChrome
    chrome["closeCaption"] = "Close"
    let vc = PortalBrowserVC(
      address: try XCTUnwrap(URL(string: "about:blank")),
      chrome: try XCTUnwrap(PortalChromeConfig(dictionary: chrome))
    )
    XCTAssertTrue(presenter.present(vc, over: mainWin, sessionTag: "dfw-1"))
    let win = try XCTUnwrap(presenter.mountedWindow)
    XCTAssertGreaterThan(win.windowLevel.rawValue, mainWin.windowLevel.rawValue)

    presenter.dismiss(sessionTag: "stale-tag")
    XCTAssertTrue(presenter.mountedWindow === win)

    let closeBtn = try XCTUnwrap(
      vc.view.subviews.compactMap { $0 as? UIButton }.first { $0.currentTitle == "Close" }
    )
    closeBtn.sendActions(for: .touchUpInside)
    XCTAssertNil(presenter.mountedWindow)
    XCTAssertEqual(closed, ["dfw-1"])
  }

  @MainActor
  func testUrlValidatorAndOriginProxy() throws {
    XCTAssertEqual(
      URL.validatedHttpWebURL(from: " https://dfw.test/page ")?.absoluteString,
      "https://dfw.test/page"
    )
    XCTAssertNil(URL.validatedHttpWebURL(from: "javascript:void(0)"))

    let proxy = EmberScriptMessageProxy(
      anchorURL: try XCTUnwrap(URL(string: "https://dfw.test/app"))
    ) { _, _ in }
    XCTAssertTrue(proxy.matchesOrigin(mainFrame: true, proto: "https", host: "dfw.test", port: 0))
    XCTAssertFalse(proxy.matchesOrigin(mainFrame: false, proto: "https", host: "dfw.test", port: 443))
    XCTAssertFalse(proxy.matchesOrigin(mainFrame: true, proto: "http", host: "dfw.test", port: 80))
  }
}
