// FileModel.swift
import SwiftUI
import UniformTypeIdentifiers
import Combine

enum FileKind: String, CaseIterable {
    case image
    case video
    case unknown

    var label: String {
        switch self {
        case .image: return "画像"
        case .video: return "動画"
        case .unknown: return "不明"
        }
    }

    var icon: String {
        switch self {
        case .image: return "photo"
        case .video: return "film"
        case .unknown: return "doc"
        }
    }

    static func detect(from url: URL) -> FileKind {
        let ext = url.pathExtension.lowercased()
        if imageExts.contains(ext) { return .image }
        if videoExts.contains(ext) { return .video }
        if let uti = UTType(filenameExtension: ext) {
            if uti.conforms(to: .image) { return .image }
            if uti.conforms(to: .movie) || uti.conforms(to: .video) { return .video }
        }
        return .unknown
    }

    static let imageExts: Set<String> = ["jpg","jpeg","png","heic","heif","webp","bmp","tiff","tif","gif"]
    static let videoExts: Set<String> = ["mp4","mov","m4v","avi","mkv","webm","3gp","wmv"]

    var supportedExtensions: [ExtensionOption] {
        switch self {
        case .image:
            return [
                ExtensionOption(ext: "jpg",  label: "JPEG",  description: "最も一般的"),
                ExtensionOption(ext: "png",  label: "PNG",   description: "透過対応"),
                ExtensionOption(ext: "heic", label: "HEIC",  description: "Apple標準"),
                ExtensionOption(ext: "webp", label: "WebP",  description: "Web向け"),
                ExtensionOption(ext: "bmp",  label: "BMP",   description: "非圧縮"),
                ExtensionOption(ext: "tiff", label: "TIFF",  description: "高品質印刷"),
                ExtensionOption(ext: "gif",  label: "GIF",   description: "アニメ対応"),
            ]
        case .video:
            return [
                ExtensionOption(ext: "mp4",  label: "MP4",   description: "最も汎用的"),
                ExtensionOption(ext: "mov",  label: "MOV",   description: "Apple標準"),
                ExtensionOption(ext: "m4v",  label: "M4V",   description: "iTunes向け"),
                ExtensionOption(ext: "avi",  label: "AVI",   description: "Windows標準"),
                ExtensionOption(ext: "mkv",  label: "MKV",   description: "高機能コンテナ"),
                ExtensionOption(ext: "3gp",  label: "3GP",   description: "モバイル軽量"),
            ]
        case .unknown:
            return []
        }
    }

    var utTypes: [UTType] {
        switch self {
        case .image: return [.image]
        case .video: return [.movie, .video]
        case .unknown: return [.item]
        }
    }
}

struct ExtensionOption: Identifiable, Hashable {
    let id = UUID()
    let ext: String
    let label: String
    let description: String
}

enum ConversionState: Equatable {
    case idle
    case converting
    case success(URL)
    case failure(String)

    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    var outputURL: URL? {
        if case .success(let url) = self { return url }
        return nil
    }
}

class FileEntry: ObservableObject, Identifiable {
    let id = UUID()
    let sourceURL: URL
    let kind: FileKind

    @Published var targetExtension: ExtensionOption?
    @Published var state: ConversionState = .idle
    @Published var isSelected: Bool = true

    var fileName: String { sourceURL.lastPathComponent }
    var currentExt: String { sourceURL.pathExtension.lowercased() }
    var baseName: String { (sourceURL.lastPathComponent as NSString).deletingPathExtension }

    var availableExtensions: [ExtensionOption] {
        kind.supportedExtensions.filter { $0.ext != currentExt }
    }

    var displayTargetExt: String {
        targetExtension?.ext.uppercased() ?? "未選択"
    }

    init(url: URL) {
        self.sourceURL = url
        self.kind = FileKind.detect(from: url)
        self.targetExtension = kind.supportedExtensions.first { $0.ext != url.pathExtension.lowercased() }
    }
}
