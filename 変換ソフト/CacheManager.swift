// CacheManager.swift
import Foundation

final class CacheManager {
    static let shared = CacheManager()
    private init() {}

    var cacheDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("ExtChangerCache", isDirectory: true)
    }

    func createCacheDirectoryIfNeeded() {
        if !FileManager.default.fileExists(atPath: cacheDirectory.path) {
            try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        }
    }

    func clearAllCache() {
        try? FileManager.default.removeItem(at: cacheDirectory)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    func destinationURL(baseName: String, newExtension: String) -> URL {
        createCacheDirectoryIfNeeded()
        let unique = UUID().uuidString.prefix(6)
        return cacheDirectory.appendingPathComponent("\(baseName)_\(unique).\(newExtension)")
    }
}
