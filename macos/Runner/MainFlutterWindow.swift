import Cocoa
import CoreServices
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  private let terminalLauncherPrefix = "fenn-terminal-launch-"
  private let iconQueue = DispatchQueue(label: "fenn.file-icons", qos: .userInitiated)
  private let iconPngCache: NSCache<NSString, NSData> = {
    let cache = NSCache<NSString, NSData>()
    cache.countLimit = 512
    return cache
  }()

  /// Generic files share one PNG per content type. Apps, packages, symlinks,
  /// and anything with its own icon stay keyed by path.
  private func iconCacheKey(path: String, pixelSize: Int) -> String {
    let url = URL(fileURLWithPath: path)
    let keys: Set<URLResourceKey> = [
      .isDirectoryKey,
      .isPackageKey,
      .isApplicationKey,
      .isSymbolicLinkKey,
      .customIconKey,
      .contentTypeKey,
    ]
    guard let values = try? url.resourceValues(forKeys: keys) else {
      return "path:\(pixelSize):\(path)"
    }
    if values.isSymbolicLink == true
      || values.isApplication == true
      || values.isPackage == true
      || values.customIcon != nil
    {
      return "path:\(pixelSize):\(path)"
    }
    if values.isDirectory == true {
      return "type:\(pixelSize):public.folder"
    }
    if let identifier = values.contentType?.identifier, !identifier.isEmpty {
      return "type:\(pixelSize):\(identifier)"
    }
    let ext = url.pathExtension.lowercased()
    if ext.isEmpty {
      return "type:\(pixelSize):public.data"
    }
    return "type:\(pixelSize):ext.\(ext)"
  }

  /// Scales to the requested pixel size with Core Graphics, then PNG-encodes.
  /// Safe to call off the main thread: it does not draw into a window.
  private func pngData(icon: NSImage, pointSize: Double, scale: CGFloat) -> Data? {
    let points = max(pointSize, 1)
    let pixels = max(Int((CGFloat(points) * scale).rounded()), 1)
    icon.size = NSSize(width: points, height: points)
    var proposed = NSRect(x: 0, y: 0, width: points, height: points)
    guard
      let source = icon.cgImage(forProposedRect: &proposed, context: nil, hints: nil)
    else {
      return nil
    }
    guard
      let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else {
      return nil
    }
    context.clear(CGRect(x: 0, y: 0, width: pixels, height: pixels))
    context.interpolationQuality = .medium
    context.draw(source, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    guard let scaled = context.makeImage() else {
      return nil
    }
    let rep = NSBitmapImageRep(cgImage: scaled)
    return rep.representation(using: .png, properties: [:])
  }

  private func deliverFileIcons(
    paths: [String],
    pointSize: Double,
    result: @escaping FlutterResult
  ) {
    let scale = NSScreen.main?.backingScaleFactor ?? 2
    iconQueue.async { [weak self] in
      guard let self else {
        DispatchQueue.main.async {
          result([String: FlutterStandardTypedData]())
        }
        return
      }

      var payload: [String: FlutterStandardTypedData] = [:]
      let pixelSize = max(Int((CGFloat(max(pointSize, 1)) * scale).rounded()), 1)
      for path in paths {
        let key = self.iconCacheKey(path: path, pixelSize: pixelSize) as NSString
        let data: Data
        if let cached = self.iconPngCache.object(forKey: key) {
          data = cached as Data
        } else {
          let icon = NSWorkspace.shared.icon(forFile: path)
          guard let encoded = self.pngData(icon: icon, pointSize: pointSize, scale: scale) else {
            continue
          }
          self.iconPngCache.setObject(encoded as NSData, forKey: key)
          data = encoded
        }
        payload[path] = FlutterStandardTypedData(bytes: data)
      }

      DispatchQueue.main.async {
        result(payload)
      }
    }
  }

  private func resolveFileDates(path: String) -> [String: Int64] {
    let fileURL = URL(fileURLWithPath: path)
    var output: [String: Int64] = [:]

    if let values = try? fileURL.resourceValues(forKeys: [.creationDateKey]),
      let creationDate = values.creationDate
    {
      output["createdAtMs"] = Int64((creationDate.timeIntervalSince1970 * 1000).rounded())
    }

    if let mdItem = MDItemCreate(nil, path as CFString),
      let rawDateAdded = MDItemCopyAttribute(mdItem, kMDItemDateAdded as CFString),
      let dateAdded = rawDateAdded as? Date
    {
      output["dateAddedMs"] = Int64((dateAdded.timeIntervalSince1970 * 1000).rounded())
    }

    return output
  }

  private func shellQuoted(_ value: String) -> String {
    return "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }

  private func appleScriptQuoted(_ value: String) -> String {
    return value
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "\"", with: "\\\"")
  }

  private func runAppleScript(_ source: String) -> Bool {
    var error: NSDictionary?
    guard let script = NSAppleScript(source: source) else {
      return false
    }
    script.executeAndReturnError(&error)
    return error == nil
  }

  private func openDirectoryInSupportedTerminalApp(
    directoryPath: String,
    appURL: URL
  ) -> Bool {
    let appInfo = self.appInfo(for: appURL)
    let bundleId = appInfo.bundleId?.lowercased() ?? ""
    let command = "cd \(shellQuoted(directoryPath)); clear; exec \(shellQuoted(ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh")) -l"
    let escapedCommand = appleScriptQuoted(command)

    if bundleId == "com.apple.terminal" {
      let script = """
        tell application id "com.apple.Terminal"
          activate
          do script "\(escapedCommand)"
        end tell
        """
      return runAppleScript(script)
    }

    if bundleId == "com.googlecode.iterm2" || bundleId == "com.iterm2" {
      let script = """
        tell application id "\(appleScriptQuoted(appInfo.bundleId ?? "com.googlecode.iterm2"))"
          activate
          create window with default profile command "\(escapedCommand)"
        end tell
        """
      return runAppleScript(script)
    }

    return false
  }

  private func cleanupStaleTerminalLaunchers() {
    let tempURL = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
    guard let contents = try? FileManager.default.contentsOfDirectory(
      at: tempURL,
      includingPropertiesForKeys: [.contentModificationDateKey],
      options: [.skipsHiddenFiles])
    else {
      return
    }

    let expirationDate = Date().addingTimeInterval(-24 * 60 * 60)
    for url in contents where url.lastPathComponent.hasPrefix(terminalLauncherPrefix) {
      let resourceValues = try? url.resourceValues(forKeys: [.contentModificationDateKey])
      let modifiedAt = resourceValues?.contentModificationDate ?? .distantPast
      if modifiedAt < expirationDate {
        try? FileManager.default.removeItem(at: url)
      }
    }
  }

  private func terminalQueryScriptURL() throws -> URL {
    cleanupStaleTerminalLaunchers()
    let directoryURL = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
      .appendingPathComponent("fenn-terminal-query", isDirectory: true)
    try FileManager.default.createDirectory(
      at: directoryURL,
      withIntermediateDirectories: true,
      attributes: nil)
    let scriptURL = directoryURL.appendingPathComponent("query.command")
    if !FileManager.default.fileExists(atPath: scriptURL.path) {
      let script = "#!/bin/zsh\nexit 0\n"
      try script.write(to: scriptURL, atomically: true, encoding: .utf8)
      try FileManager.default.setAttributes(
        [.posixPermissions: NSNumber(value: Int16(0o755))],
        ofItemAtPath: scriptURL.path)
    }
    return scriptURL
  }

  private func terminalLauncherScriptURL(directoryPath: String) throws -> URL {
    cleanupStaleTerminalLaunchers()
    let launcherDirectory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
      .appendingPathComponent("\(terminalLauncherPrefix)\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(
      at: launcherDirectory,
      withIntermediateDirectories: true,
      attributes: nil)
    let scriptURL = launcherDirectory.appendingPathComponent("open.command")
    let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
    let script = """
      #!/bin/zsh
      cd \(shellQuoted(directoryPath)) || exit 1
      clear
      exec \(shellQuoted(shell)) -l
      """
    try script.write(to: scriptURL, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes(
      [.posixPermissions: NSNumber(value: Int16(0o755))],
      ofItemAtPath: scriptURL.path)
    return scriptURL
  }

  private func orderedAppDictionaries(
    for fileURL: URL
  ) -> [[String: Any]] {
    let defaultAppURL = self.defaultAppURL(for: fileURL)
    let orderedURLs = self.orderedAppURLs(for: fileURL)

    var seen = Set<String>()
    return orderedURLs.compactMap { url in
      let appPath = url.path
      if seen.contains(appPath) {
        return nil
      }
      seen.insert(appPath)
      return self.appDictionary(for: url, isDefault: appPath == defaultAppURL?.path)
    }
  }

  private func defaultAppURL(for fileURL: URL) -> URL? {
    if #available(macOS 12.0, *) {
      return NSWorkspace.shared.urlForApplication(toOpen: fileURL)
    }
    let legacy = LSCopyDefaultApplicationURLForURL(fileURL as CFURL, .all, nil)?
      .takeRetainedValue() as URL?
    return legacy
  }

  private func orderedAppURLs(for fileURL: URL) -> [URL] {
    let defaultAppURL = self.defaultAppURL(for: fileURL)
    let appURLs: [URL]
    if #available(macOS 12.0, *) {
      appURLs = NSWorkspace.shared.urlsForApplications(toOpen: fileURL)
    } else {
      let legacy = LSCopyApplicationURLsForURL(fileURL as CFURL, .all)?
        .takeRetainedValue() as? [URL]
      appURLs = legacy ?? []
    }

    var orderedURLs = [URL]()
    if let defaultAppURL {
      orderedURLs.append(defaultAppURL)
    }
    for url in appURLs where url.path != defaultAppURL?.path {
      orderedURLs.append(url)
    }
    return orderedURLs
  }

  private func appDictionary(
    for appURL: URL,
    isDefault: Bool = false
  ) -> [String: Any] {
    let appInfo = self.appInfo(for: appURL)
    return [
      "name": appInfo.name,
      "path": appURL.path,
      "version": appInfo.version ?? "",
      "isDefault": isDefault,
    ]
  }

  private func appInfo(
    for appURL: URL
  ) -> (name: String, version: String?, bundleId: String?, executableName: String?) {
    let appPath = appURL.path
    let name = (try? appURL.resourceValues(forKeys: [.localizedNameKey]).localizedName)
      ?? appURL.deletingPathExtension().lastPathComponent
    let bundle = Bundle(path: appPath)
    let version = (bundle?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
      ?? (bundle?.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
    let bundleId = bundle?.bundleIdentifier
    let executableName = bundle?.object(forInfoDictionaryKey: "CFBundleExecutable") as? String
    return (
      name: name,
      version: version,
      bundleId: bundleId,
      executableName: executableName
    )
  }

  private func isTerminalApp(_ appURL: URL) -> Bool {
    let appPath = appURL.path
    guard let bundle = Bundle(path: appPath),
          let info = bundle.infoDictionary else {
      return false
    }

    let appInfo = self.appInfo(for: appURL)
    let lowerName = appInfo.name.lowercased()

    if let documentTypes = info["CFBundleDocumentTypes"] as? [[String: Any]] {
      for documentType in documentTypes {
        let role = (documentType["CFBundleTypeRole"] as? String)?.lowercased() ?? ""
        let contentTypes = (documentType["LSItemContentTypes"] as? [String]) ?? []
        if role == "shell" {
          return true
        }
        if contentTypes.contains("public.directory") &&
            (lowerName.contains("terminal") || lowerName.contains("iterm") || lowerName.contains("warp")) {
          return true
        }
        if contentTypes.contains("com.apple.terminal.shell-script") {
          return true
        }
      }
    }

    if let services = info["NSServices"] as? [[String: Any]] {
      for service in services {
        let sendFileTypes = (service["NSSendFileTypes"] as? [String]) ?? []
        let menuItem = ((service["NSMenuItem"] as? [String: Any])?["default"] as? String)?.lowercased() ?? ""
        let portName = (service["NSPortName"] as? String)?.lowercased() ?? ""
        if sendFileTypes.contains("public.directory") &&
            (menuItem.contains("terminal") || portName.contains("terminal")) {
          return true
        }
      }
    }

    return false
  }

  private func orderedTerminalAppDictionaries() throws -> [[String: Any]] {
    let scriptURL = try self.terminalQueryScriptURL()
    let defaultAppURL: URL? = {
      if #available(macOS 12.0, *) {
        return NSWorkspace.shared.urlForApplication(toOpen: scriptURL)
      }
      let legacy = LSCopyDefaultApplicationURLForURL(scriptURL as CFURL, .all, nil)?
        .takeRetainedValue() as URL?
      return legacy
    }()

    let launchServiceApps = self.orderedAppDictionaries(for: scriptURL)
      .compactMap { item -> URL? in
        guard let path = item["path"] as? String else {
          return nil
        }
        return URL(fileURLWithPath: path)
      }
      .filter { self.isTerminalApp($0) }

    var orderedURLs = [URL]()
    if let defaultAppURL, self.isTerminalApp(defaultAppURL) {
      orderedURLs.append(defaultAppURL)
    }
    orderedURLs.append(contentsOf: launchServiceApps)

    var seen = Set<String>()
    return orderedURLs.compactMap { url in
      let path = url.path
      if seen.contains(path) {
        return nil
      }
      seen.insert(path)
      let appInfo = self.appInfo(for: url)
      return [
        "name": appInfo.name,
        "path": path,
        "version": appInfo.version ?? "",
        "isDefault": path == defaultAppURL?.path,
      ]
    }
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = true
    self.delegate = self

    RegisterGeneratedPlugins(registry: flutterViewController)
    let iconChannel = FlutterMethodChannel(
      name: "fenn_files/file_icons",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    iconChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "getFileIcons" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let self,
        let args = call.arguments as? [String: Any],
        let paths = args["paths"] as? [String]
      else {
        result([String: FlutterStandardTypedData]())
        return
      }

      let iconSize = (args["size"] as? NSNumber)?.doubleValue ?? 16
      self.deliverFileIcons(paths: paths, pointSize: iconSize, result: result)
    }

    let fileOpenChannel = FlutterMethodChannel(
      name: "fenn_files/file_open",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    fileOpenChannel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]

      switch call.method {
      case "openFile":
        guard let path = args["path"] as? String else {
          result(false)
          return
        }
        result(NSWorkspace.shared.openFile(path))
      case "revealItems":
        guard let paths = args["paths"] as? [String] else {
          result(false)
          return
        }
        let existingURLs = paths
          .map { URL(fileURLWithPath: $0) }
          .filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !existingURLs.isEmpty else {
          result(false)
          return
        }
        NSWorkspace.shared.activateFileViewerSelecting(existingURLs)
        result(true)
      case "listOpenWithApps":
        guard let path = args["path"] as? String else {
          result([[String: Any]]())
          return
        }
        let fileURL = URL(fileURLWithPath: path)
        result(self.orderedAppDictionaries(for: fileURL))
      case "defaultOpenWithAppPath":
        guard let path = args["path"] as? String else {
          result(nil)
          return
        }
        let fileURL = URL(fileURLWithPath: path)
        result(self.defaultAppURL(for: fileURL)?.path)
      case "listOpenWithAppPaths":
        guard let path = args["path"] as? String else {
          result([String]())
          return
        }
        let fileURL = URL(fileURLWithPath: path)
        result(self.orderedAppURLs(for: fileURL).map(\.path))
      case "getOpenWithAppInfo":
        guard let appPath = args["appPath"] as? String else {
          result(nil)
          return
        }
        let appURL = URL(fileURLWithPath: appPath)
        result(self.appDictionary(for: appURL))
      case "listTerminalApps":
        do {
          result(try self.orderedTerminalAppDictionaries())
        } catch {
          result([[String: Any]]())
        }
      case "openFileWithApp":
        guard
          let path = args["path"] as? String,
          let appPath = args["appPath"] as? String
        else {
          result(false)
          return
        }
        let fileURL = URL(fileURLWithPath: path)
        let appURL = URL(fileURLWithPath: appPath)
        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([fileURL], withApplicationAt: appURL, configuration: config) { _, error in
          result(error == nil)
        }
      case "openDirectoryInTerminal":
        guard
          let appPath = args["appPath"] as? String,
          let directoryPath = args["directoryPath"] as? String
        else {
          result(false)
          return
        }
        do {
          let appURL = URL(fileURLWithPath: appPath)
          let appInfo = self.appInfo(for: appURL)
          let bundleId = appInfo.bundleId?.lowercased() ?? ""
          if bundleId == "com.apple.terminal" {
            result(self.openDirectoryInSupportedTerminalApp(
              directoryPath: directoryPath,
              appURL: appURL))
            return
          }
          if bundleId == "com.googlecode.iterm2" || bundleId == "com.iterm2" {
            result(self.openDirectoryInSupportedTerminalApp(
              directoryPath: directoryPath,
              appURL: appURL))
            return
          }
          if self.openDirectoryInSupportedTerminalApp(
            directoryPath: directoryPath,
            appURL: appURL)
          {
            result(true)
            return
          }
          let scriptURL = try self.terminalLauncherScriptURL(directoryPath: directoryPath)
          let config = NSWorkspace.OpenConfiguration()
          NSWorkspace.shared.open([scriptURL], withApplicationAt: appURL, configuration: config) { _, error in
            result(error == nil)
          }
        } catch {
          result(false)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let fileMetadataChannel = FlutterMethodChannel(
      name: "fenn_files/file_metadata",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    fileMetadataChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "getFileDatesBatch" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let paths = args["paths"] as? [String]
      else {
        result([String: [String: Int64]]())
        return
      }
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        guard let self else {
          DispatchQueue.main.async {
            result([String: [String: Int64]]())
          }
          return
        }

        var dataByPath: [String: [String: Int64]] = [:]
        for path in paths {
          let dates = self.resolveFileDates(path: path)
          if !dates.isEmpty {
            dataByPath[path] = dates
          }
        }
        DispatchQueue.main.async {
          result(dataByPath)
        }
      }
    }

    let pdfPreviewChannel = FlutterMethodChannel(
      name: "fenn_files/pdf_preview",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    pdfPreviewChannel.setMethodCallHandler { call, result in
      guard call.method == "renderPdfPreview" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String
      else {
        result([String]())
        return
      }

      DispatchQueue.global(qos: .userInitiated).async {
        let paths = PdfPreviewRenderer.renderPages(path: path)
        DispatchQueue.main.async {
          result(paths)
        }
      }
    }

    super.awakeFromNib()
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    sender.orderOut(nil)
    return false
  }
}
