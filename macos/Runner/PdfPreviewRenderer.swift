import Cocoa
import PDFKit

enum PdfPreviewRenderer {
  static func renderPages(path: String, maxDimension: CGFloat = 1400) -> [String] {
    let fileURL = URL(fileURLWithPath: path)
    guard
      let document = PDFDocument(url: fileURL),
      document.pageCount > 0
    else {
      return []
    }

    let fileManager = FileManager.default
    let tempDir = fileManager.temporaryDirectory
      .appendingPathComponent("fenn_pdf_preview_pages", isDirectory: true)
    let cacheDir = tempDir.appendingPathComponent(cacheKey(for: fileURL), isDirectory: true)

    try? fileManager.createDirectory(at: cacheDir, withIntermediateDirectories: true)

    var renderedPaths: [String] = []
    for pageIndex in 0..<document.pageCount {
      let pageURL = cacheDir.appendingPathComponent("page_\(pageIndex + 1).png")
      if !fileManager.fileExists(atPath: pageURL.path) {
        guard
          let page = document.page(at: pageIndex),
          let pngData = renderPage(page, maxDimension: maxDimension)
        else {
          continue
        }
        do {
          try pngData.write(to: pageURL, options: .atomic)
        } catch {
          continue
        }
      }
      renderedPaths.append(pageURL.path)
    }
    return renderedPaths
  }

  private static func cacheKey(for fileURL: URL) -> String {
    let values = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
    let modifiedAt = values?.contentModificationDate?.timeIntervalSince1970 ?? 0
    let fileSize = values?.fileSize ?? 0
    let base = fileURL.deletingPathExtension().lastPathComponent
      .replacingOccurrences(of: "/", with: "_")
      .replacingOccurrences(of: ":", with: "_")
    return "\(base)_\(fileURL.path.hashValue)_\(Int(modifiedAt))_\(fileSize)"
  }

  private static func renderPage(_ page: PDFPage, maxDimension: CGFloat) -> Data? {
    let mediaBox = page.bounds(for: .mediaBox)
    guard mediaBox.width > 0, mediaBox.height > 0 else {
      return nil
    }

    let scale = min(maxDimension / mediaBox.width, maxDimension / mediaBox.height)
    let renderScale = max(scale, 1)
    let targetSize = NSSize(
      width: ceil(mediaBox.width * renderScale),
      height: ceil(mediaBox.height * renderScale)
    )

    let image = NSImage(size: targetSize)
    image.lockFocus()
    guard let context = NSGraphicsContext.current?.cgContext else {
      image.unlockFocus()
      return nil
    }

    context.setFillColor(NSColor.white.cgColor)
    context.fill(CGRect(origin: .zero, size: CGSize(width: targetSize.width, height: targetSize.height)))

    context.saveGState()
    context.scaleBy(x: renderScale, y: renderScale)
    page.draw(with: .mediaBox, to: context)
    context.restoreGState()
    image.unlockFocus()

    guard
      let tiffData = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiffData)
    else {
      return nil
    }
    return bitmap.representation(using: .png, properties: [:])
  }
}
