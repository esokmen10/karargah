import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    SpellChannel.register(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}

/// Karargâh yazım denetimi: macOS'un kendi denetleyicisi (NSSpellChecker).
enum SpellChannel {
  static var channel: FlutterMethodChannel?
  static let tag = NSSpellChecker.uniqueSpellDocumentTag()

  static func register(messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "karargah/yazim", binaryMessenger: messenger)
    ch.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      let lang = (args["dil"] as? String) ?? "tr"
      let checker = NSSpellChecker.shared
      let available = checker.availableLanguages.contains { $0 == lang || $0.hasPrefix(lang + "_") || $0.hasPrefix(lang + "-") }
      switch call.method {
      case "destek":
        result(available)
      case "denetle":
        guard available, let text = args["metin"] as? String else { result([Int]()); return }
        var out = [Int]()
        let ns = text as NSString
        var start = 0
        while start < ns.length {
          let r = checker.checkSpelling(of: text, startingAt: start, language: lang, wrap: false,
                                        inSpellDocumentWithTag: tag, wordCount: nil)
          if r.location == NSNotFound || r.length == 0 { break }
          out.append(r.location)
          out.append(r.length)
          start = r.location + r.length
        }
        result(out)
      case "oner":
        guard available, let word = args["kelime"] as? String else { result([String]()); return }
        let guesses = checker.guesses(forWordRange: NSRange(location: 0, length: (word as NSString).length),
                                      in: word, language: lang, inSpellDocumentWithTag: tag) ?? []
        result(Array(guesses.prefix(6)))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = ch
  }
}
