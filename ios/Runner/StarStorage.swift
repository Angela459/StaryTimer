import Flutter
import PhotosUI
import UIKit
import UniformTypeIdentifiers
import ZIPFoundation

final class StarStorage: NSObject, FlutterPlugin, UIDocumentPickerDelegate, PHPickerViewControllerDelegate {
  private let registrar: FlutterPluginRegistrar
  private let worker = DispatchQueue(label: "com.starytimer.app.storage", qos: .userInitiated)
  private var pending: FlutterResult?
  private var exportDirectory: URL?

  private init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "com.starytimer.app/storage", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(StarStorage(registrar: registrar), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "storePath" {
      do {
        let folder = try FileManager.default.url(
          for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        result(folder.appendingPathComponent("stary_timer.json").path)
      } catch {
        result(Self.failure(error.localizedDescription))
      }
      return
    }

    guard pending == nil else {
      result(Self.failure("请先完成打开的文件选择。"))
      return
    }
    pending = result
    switch call.method {
    case "pickImage":
      var options = PHPickerConfiguration()
      options.filter = .images
      options.selectionLimit = 1
      options.preferredAssetRepresentationMode = .compatible
      let picker = PHPickerViewController(configuration: options)
      picker.delegate = self
      present(picker)
    case "importZip":
      let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.zip], asCopy: true)
      picker.delegate = self
      present(picker)
    case "exportZip":
      guard let entries = call.arguments as? [String: FlutterStandardTypedData] else {
        finish(Self.failure("无法读取待导出的数据。"))
        return
      }
      let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      exportDirectory = folder
      worker.async {
        do {
          try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
          let file = try BackupArchive.write(entries, to: folder)
          DispatchQueue.main.async {
            let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
            picker.delegate = self
            self.present(picker)
          }
        } catch {
          self.fail(error)
        }
      }
    default:
      finish(FlutterMethodNotImplemented)
    }
  }

  private static func failure(_ message: String) -> FlutterError {
    FlutterError(code: "storage", message: message, details: nil)
  }

  private func fail(_ error: Error) {
    DispatchQueue.main.async { self.finish(Self.failure(error.localizedDescription)) }
  }

  private func present(_ picker: UIViewController) {
    guard let host = registrar.viewController, host.presentedViewController == nil else {
      finish(Self.failure("暂时无法打开文件选择器。"))
      return
    }
    host.present(picker, animated: true)
  }

  private func finish(_ value: Any?) {
    if let folder = exportDirectory {
      exportDirectory = nil
      worker.async { try? FileManager.default.removeItem(at: folder) }
    }
    let callback = pending
    pending = nil
    callback?(value)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(nil)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let url = urls.first else {
      finish(nil)
      return
    }
    if exportDirectory != nil {
      finish(true)
      return
    }
    // Opening as a copy keeps the picker from modifying the user's original.
    worker.async {
      do {
        let entries = try BackupArchive.read(url)
        DispatchQueue.main.async { self.finish(entries) }
      } catch {
        self.fail(error)
      }
    }
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let source = results.first?.itemProvider else {
      finish(nil)
      return
    }
    source.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, error in
      do {
        if let error { throw error }
        guard let url else { throw StorageError.invalidImage }
        let limit = 16 * 1024 * 1024
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
        guard let size, size <= limit else { throw StorageError.tooLarge }
        let data = try Data(contentsOf: url)
        guard UIImage(data: data) != nil else { throw StorageError.invalidImage }
        DispatchQueue.main.async { self.finish(FlutterStandardTypedData(bytes: data)) }
      } catch {
        self.fail(error)
      }
    }
  }
}

private enum StorageError: LocalizedError {
  case tooLarge, invalidImage, invalidBackup

  var errorDescription: String? {
    switch self {
    case .tooLarge: return "文件太大。"
    case .invalidImage: return "无法识别这张图片。"
    case .invalidBackup: return "备份数据不完整或已损坏。"
    }
  }
}

private enum BackupArchive {
  private static let maxBytes = 64 * 1024 * 1024
  private static let maxEntries = 4096

  private static func accepts(_ name: String) -> Bool {
    if ["flutter_settings.json", "tasks.json", "avatar.jpg", "background.jpg", "star.png"].contains(name) {
      return true
    }
    return name.hasPrefix("scene_") && name.hasSuffix(".json") && name.count > 11
      && !name.contains("/") && !name.contains("\\")
  }

  static func read(_ url: URL) throws -> [String: FlutterStandardTypedData] {
    let archive = try Archive(url: url, accessMode: .read)
    var entries: [String: FlutterStandardTypedData] = [:]
    var remaining = maxBytes
    for (index, entry) in archive.enumerated() {
      guard index < maxEntries else { throw StorageError.tooLarge }
      let path = entry.path
      guard entry.type == .file, accepts(path) else { continue }
      guard entries[path] == nil else { throw StorageError.invalidBackup }
      guard entry.uncompressedSize <= UInt64(remaining) else { throw StorageError.tooLarge }
      // Only extract into bounded memory. Archive paths never become local file paths.
      var data = Data()
      let checksum = try archive.extract(entry) { chunk in
        guard chunk.count <= remaining else { throw StorageError.tooLarge }
        remaining -= chunk.count
        data.append(chunk)
      }
      guard checksum == entry.checksum, UInt64(data.count) == entry.uncompressedSize else {
        throw StorageError.invalidBackup
      }
      entries[path] = FlutterStandardTypedData(bytes: data)
    }
    return entries
  }

  static func write(_ entries: [String: FlutterStandardTypedData], to folder: URL) throws -> URL {
    let stamp = DateFormatter()
    stamp.locale = Locale(identifier: "en_US_POSIX")
    stamp.dateFormat = "yyyyMMdd_HHmmss"
    let url = folder.appendingPathComponent("StaryTimer_\(stamp.string(from: Date())).zip")
    let archive = try Archive(url: url, accessMode: .create)
    var remaining = maxBytes
    guard entries.count <= maxEntries else { throw StorageError.tooLarge }
    for (name, value) in entries {
      guard accepts(name) else { throw StorageError.invalidBackup }
      let data = value.data
      guard data.count <= remaining else { throw StorageError.tooLarge }
      remaining -= data.count
      try archive.addEntry(
        with: name, type: .file, uncompressedSize: Int64(data.count), compressionMethod: .deflate
      ) { offset, count in
        let start = Int(offset)
        return data.subdata(in: start..<min(start + count, data.count))
      }
    }
    return url
  }
}
