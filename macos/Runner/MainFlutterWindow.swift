import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // 与 Windows / Linux 端对齐的初始标题与尺寸（1280×720，见 windows/runner/main.cpp）。
    self.title = "Little Meme"
    self.setContentSize(NSSize(width: 1280, height: 720))

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
