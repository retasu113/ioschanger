// ConversionActivityAttributes.swift
// ターゲット: メインアプリ と Live ActivityExtension の両方に追加してください
import Foundation
import ActivityKit

struct ConversionActivityAttributes: ActivityAttributes {
    public typealias ConversionStatus = ContentState

    public struct ContentState: Codable, Hashable {
        var completed: Int
        var total: Int
        var currentFileName: String

        var progress: Double {
            total > 0 ? Double(completed) / Double(total) : 0
        }

        var progressText: String {
            "\(completed)/\(total)"
        }
    }

    // Static (変わらない情報)
    var firstName: String   // 最初のファイル名（通知タイトル用）
}
