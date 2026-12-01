// ConversionService.swift
import Foundation
import AVFoundation
import UIKit
import ImageIO
import MobileCoreServices
import UniformTypeIdentifiers

final class ConversionService {
    static let shared = ConversionService()
    private init() {}

    func convert(entry: FileEntry) async -> URL? {
        guard let target = entry.targetExtension else { return nil }
        let dest = CacheManager.shared.destinationURL(baseName: entry.baseName, newExtension: target.ext)
        switch entry.kind {
        case .image:
            return await convertImage(from: entry.sourceURL, to: dest, ext: target.ext)
        case .video:
            return await convertVideo(from: entry.sourceURL, to: dest, ext: target.ext)
        case .unknown:
            try? FileManager.default.copyItem(at: entry.sourceURL, to: dest)
            return dest
        }
    }

    func convertAll(
        entries: [FileEntry],
        onProgress: @escaping (Int, Int) async -> Void
    ) async -> [(FileEntry, URL?)] {
        var results: [(FileEntry, URL?)] = []
        let total = entries.count
        for (i, entry) in entries.enumerated() {
            await MainActor.run { entry.state = .converting }
            let url = await convert(entry: entry)
            await MainActor.run {
                if let url {
                    entry.state = .success(url)
                } else {
                    entry.state = .failure("変換失敗")
                }
            }
            results.append((entry, url))
            await onProgress(i + 1, total)
        }
        return results
    }

    private func convertImage(from src: URL, to dest: URL, ext: String) async -> URL? {
        let accessing = src.startAccessingSecurityScopedResource()
        defer { if accessing { src.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: src),
              let image = UIImage(data: data) else { return nil }

        let output: Data?
        switch ext.lowercased() {
        case "jpg", "jpeg":
            output = image.jpegData(compressionQuality: 0.95)
        case "png":
            output = image.pngData()
        case "heic", "heif":
            output = makeHEIC(from: image)
        case "tiff", "tif":
            output = makeTIFF(from: image)
        case "bmp":
            output = makeBMP(from: image)
        case "webp":
            output = makeWebP(from: image)
        case "gif":
            // GIF エンコードはサポート外のため、元ファイルをコピー
            try? FileManager.default.copyItem(at: src, to: dest)
            return dest
        default:
            // 不明な拡張子は元ファイルをコピー
            try? FileManager.default.copyItem(at: src, to: dest)
            return dest
        }

        guard let out = output else { return nil }
        try? out.write(to: dest)
        return dest
    }

    private func makeHEIC(from image: UIImage) -> Data? {
        guard let cg = image.cgImage else { return nil }
        let data = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(data, AVFileType.heic as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dst, cg, [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
        guard CGImageDestinationFinalize(dst) else { return nil }
        return data as Data
    }

    private func makeTIFF(from image: UIImage) -> Data? {
        guard let cg = image.cgImage else { return nil }
        let data = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(data, UTType.tiff.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dst, cg, nil)
        guard CGImageDestinationFinalize(dst) else { return nil }
        return data as Data
    }

    private func makeBMP(from image: UIImage) -> Data? {
        guard let cg = image.cgImage else { return nil }
        let data = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(data, "com.microsoft.bmp" as CFString, 1, nil) else { return image.pngData() }
        CGImageDestinationAddImage(dst, cg, nil)
        guard CGImageDestinationFinalize(dst) else { return image.pngData() }
        return data as Data
    }

    private func makeWebP(from image: UIImage) -> Data? {
        guard let cg = image.cgImage else { return nil }
        let data = NSMutableData()
        guard let dst = CGImageDestinationCreateWithData(data, "org.webmproject.webp" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dst, cg, [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
        guard CGImageDestinationFinalize(dst) else { return nil }
        return data as Data
    }

    private func convertVideo(from src: URL, to dest: URL, ext: String) async -> URL? {
        let accessing = src.startAccessingSecurityScopedResource()
        defer { if accessing { src.stopAccessingSecurityScopedResource() } }

        let asset = AVURLAsset(url: src)
        let tracks = try? await asset.loadTracks(withMediaType: .video)
        let size = (try? await tracks?.first?.load(.naturalSize)) ?? .zero
        let preset = bestPreset(for: size)

        let fileType: AVFileType
        switch ext.lowercased() {
        case "mov": fileType = .mov
        case "m4v": fileType = .m4v
        default:    fileType = .mp4
        }

        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else { return nil }
        session.outputURL = dest
        session.outputFileType = fileType
        session.shouldOptimizeForNetworkUse = true
        try? FileManager.default.removeItem(at: dest)

        await session.export()
        return session.status == .completed ? dest : nil
    }

    private func bestPreset(for size: CGSize) -> String {
        let m = max(size.width, size.height)
        if m >= 3840 { return AVAssetExportPreset3840x2160 }
        if m >= 1920 { return AVAssetExportPreset1920x1080 }
        if m >= 1280 { return AVAssetExportPreset1280x720 }
        return AVAssetExportPresetHighestQuality
    }
}
