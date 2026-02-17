import Cocoa
import CoreServices
import FlutterMacOS

class MainFlutterWindow: NSWindow {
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

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = true

    RegisterGeneratedPlugins(registry: flutterViewController)
    let iconChannel = FlutterMethodChannel(
      name: "fenn_files/file_icons",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    iconChannel.setMethodCallHandler { call, result in
      guard call.method == "getFileIcon" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String
      else {
        result(nil)
        return
      }

      let iconSize = (args["size"] as? NSNumber)?.doubleValue ?? 16
      let size = NSSize(width: iconSize, height: iconSize)
      let icon = NSWorkspace.shared.icon(forFile: path)
      icon.size = size
      guard
        let tiffData = icon.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiffData),
        let pngData = bitmap.representation(using: .png, properties: [:])
      else {
        result(nil)
        return
      }
      result(FlutterStandardTypedData(bytes: pngData))
    }

    let fileOpenChannel = FlutterMethodChannel(
      name: "fenn_files/file_open",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    fileOpenChannel.setMethodCallHandler { call, result in
      guard let args = call.arguments as? [String: Any],
            let path = args["path"] as? String else {
        result(false)
        return
      }

      switch call.method {
      case "openFile":
        result(NSWorkspace.shared.openFile(path))
      case "listOpenWithApps":
        let fileURL = URL(fileURLWithPath: path)
        let defaultAppURL: URL? = {
          if #available(macOS 12.0, *) {
            return NSWorkspace.shared.urlForApplication(toOpen: fileURL)
          }
          let legacy = LSCopyDefaultApplicationURLForURL(fileURL as CFURL, .all, nil)?
            .takeRetainedValue() as URL?
          return legacy
        }()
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
        for url in appURLs {
          if url.path == defaultAppURL?.path {
            continue
          }
          orderedURLs.append(url)
        }

        var seen = Set<String>()
        let apps: [[String: Any]] = orderedURLs.compactMap { url in
          let appPath = url.path
          if seen.contains(appPath) {
            return nil
          }
          seen.insert(appPath)
          let name = (try? url.resourceValues(forKeys: [.localizedNameKey]).localizedName)
            ?? url.deletingPathExtension().lastPathComponent
          let bundle = Bundle(path: appPath)
          let version = (bundle?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
            ?? (bundle?.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
          return [
            "name": name,
            "path": appPath,
            "version": version ?? "",
            "isDefault": appPath == defaultAppURL?.path,
          ]
        }
        result(apps)
      case "openFileWithApp":
        guard let appPath = args["appPath"] as? String else {
          result(false)
          return
        }
        let fileURL = URL(fileURLWithPath: path)
        let appURL = URL(fileURLWithPath: appPath)
        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([fileURL], withApplicationAt: appURL, configuration: config) { _, error in
          result(error == nil)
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
      guard let self else {
        result([String: [String: Int64]]())
        return
      }

      var dataByPath: [String: [String: Int64]] = [:]
      for path in paths {
        let dates = self.resolveFileDates(path: path)
        if !dates.isEmpty {
          dataByPath[path] = dates
        }
      }
      result(dataByPath)
    }

    super.awakeFromNib()
  }
}
