import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Titelleiste durchsichtig, Inhalt bis ganz nach oben – die Ampel-Knöpfe
    // liegen über der Seitenleiste (Flutter lässt oben 28 pt frei).
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = false
    self.title = "Paperless Desk"

    self.minSize = NSSize(width: 820, height: 520)
    let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let w = min(1440, screen.width * 0.9)
    let h = min(900, screen.height * 0.9)
    self.setFrame(
      NSRect(x: screen.midX - w / 2, y: screen.midY - h / 2, width: w, height: h),
      display: true)
    // Größe/Position merkt sich macOS selbst.
    self.setFrameAutosaveName("PaperlessDeskMainWindow")

    RegisterGeneratedPlugins(registry: flutterViewController)
    (NSApp.delegate as? AppDelegate)?.attach(to: flutterViewController)

    super.awakeFromNib()
  }
}
