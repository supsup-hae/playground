import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    placeWindow()

    RegisterGeneratedPlugins(registry: flutterViewController)
    PtpChannel.register(with: flutterViewController.registrar(forPlugin: "PtpChannel"))
    OcrChannel.register(with: flutterViewController.registrar(forPlugin: "OcrChannel"))
    BookmarkChannel.register(with: flutterViewController.registrar(forPlugin: "BookmarkChannel"))
    GeocoderChannel.register(with: flutterViewController.registrar(forPlugin: "GeocoderChannel"))

    super.awakeFromNib()
  }

  /// Smallest content size: keeps the Mac on the wide layout (the phone
  /// layout starts below 600 x 500).
  static let minContentSize = NSSize(width: 960, height: 640)

  /// First-launch content size, shrunk to 80% of the screen when that is smaller.
  static let preferredContentSize = NSSize(width: 1440, height: 960)

  private static let frameName = "RecipeSlotManagerMainWindow"

  /// Restores the last size and place, or opens at the preferred size in the
  /// middle of the screen; either way never below [minContentSize].
  private func placeWindow() {
    contentMinSize = Self.minContentSize
    if !setFrameUsingName(Self.frameName) {
      let visible = (screen ?? NSScreen.main)?.visibleFrame.size ?? Self.preferredContentSize
      setContentSize(NSSize(
        width: max(Self.minContentSize.width, min(Self.preferredContentSize.width, visible.width * 0.8)),
        height: max(Self.minContentSize.height, min(Self.preferredContentSize.height, visible.height * 0.8))
      ))
      center()
    }
    setFrameAutosaveName(Self.frameName)
  }
}
