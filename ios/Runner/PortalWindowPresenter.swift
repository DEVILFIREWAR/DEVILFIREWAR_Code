import UIKit

/// Manages the dedicated UIWindow hosting a portal browser above the main game window.
@MainActor
final class PortalWindowPresenter {
  private(set) var mountedWindow: UIWindow?
  private(set) var currentTag: String?
  private weak var baseWindow: UIWindow?
  var onClosedTag: ((String) -> Void)?

  func present(
    _ controller: PortalBrowserVC,
    over mainWindow: UIWindow,
    sessionTag: String
  ) -> Bool {
    guard mountedWindow == nil, let windowScene = mainWindow.windowScene else {
      return false
    }
    let layer = UIWindow(windowScene: windowScene)
    layer.windowLevel = UIWindow.Level(rawValue: mainWindow.windowLevel.rawValue + 1)
    baseWindow = mainWindow
    mountedWindow = layer
    currentTag = sessionTag

    controller.onFinished = { [weak self] in
      self?.dismiss(sessionTag: sessionTag)
    }
    if EmberTraceLog.active {
      controller.onNavEvent = { EmberTraceLog.record("[portal] \($0)") }
    }

    if controller.modalPresentationStyle == .fullScreen {
      layer.rootViewController = controller
      layer.makeKeyAndVisible()
    } else {
      let hostVC = UIViewController()
      layer.rootViewController = hostVC
      layer.makeKeyAndVisible()
      hostVC.present(controller, animated: false)
      controller.presentationController?.delegate = controller
    }
    return true
  }

  func dismiss(sessionTag: String) {
    guard sessionTag == currentTag, let layer = mountedWindow else { return }
    let restoreKey = layer.isKeyWindow
    currentTag = nil
    mountedWindow = nil
    layer.isHidden = true
    layer.rootViewController = nil
    if restoreKey, let main = baseWindow, !main.isHidden {
      main.makeKey()
    }
    baseWindow = nil
    EmberTraceLog.record("[portal] Window dismissed")
    onClosedTag?(sessionTag)
  }
}
