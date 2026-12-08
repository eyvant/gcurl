import Cocoa
import FlutterMacOS
import window_manager

class MainFlutterWindow: NSWindow {
  // gcurl draws the title bar (window_chrome.dart); window_manager makes this one transparent
  // and full size. The traffic lights stay, centered on gcurl's title bar row (40 points
  // tall): this far from the window's top and left edges (points).
  private static let trafficLightCenterY: CGFloat = 20
  private static let trafficLightX: CGFloat = 14

  private var windowChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let channel = FlutterMethodChannel(
      name: "gcurl/window", binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "info":
        // What a double click on a title bar does: "Maximize" (zoom), "Minimize" or "None".
        let action = UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick")
        result(["doubleClick": action ?? "Maximize"])
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    windowChannel = channel

    // AppKit lays the title bar out again on these: put the traffic lights back each time.
    let center = NotificationCenter.default
    for name in [
      NSWindow.didResizeNotification, NSWindow.didEndLiveResizeNotification,
      NSWindow.didExitFullScreenNotification, NSWindow.didBecomeKeyNotification,
      NSWindow.didResignKeyNotification, NSWindow.didChangeScreenNotification,
      NSWindow.didBecomeMainNotification,
    ] {
      center.addObserver(
        self, selector: #selector(placeTrafficLights), name: name, object: self)
    }

    super.awakeFromNib()
    DispatchQueue.main.async { [weak self] in self?.placeTrafficLights() }
  }

  // Hidden until setupWindow (window_setup_io.dart) shows it: a window already on screen at
  // launch reads as a hot restart there, which keeps the xib's size and the system title bar.
  override public func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    hiddenWindowAtLaunch()
  }

  @objc private func placeTrafficLights() {
    if styleMask.contains(.fullScreen) { return }
    guard let close = standardWindowButton(.closeButton),
      let mini = standardWindowButton(.miniaturizeButton),
      let zoom = standardWindowButton(.zoomButton),
      let container = close.superview?.superview
    else { return }
    // The title bar container as tall as twice the centre line, so the buttons, centered in
    // it, sit on that line.
    let height = MainFlutterWindow.trafficLightCenterY * 2
    var bar = container.frame
    if bar.size.height != height || bar.origin.y != frame.height - height {
      bar.size.height = height
      bar.origin.y = frame.height - height
      container.frame = bar
    }
    let spacing = mini.frame.minX - close.frame.minX
    for (i, button) in [close, mini, zoom].enumerated() {
      let origin = NSPoint(
        x: MainFlutterWindow.trafficLightX + CGFloat(i) * spacing,
        y: (height - button.frame.height) / 2)
      if button.frame.origin != origin { button.setFrameOrigin(origin) }
    }
  }
}
