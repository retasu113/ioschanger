// LiveActivityManager.swift
// ターゲット: メインアプリ のみ
import Foundation
import ActivityKit
import WidgetKit

// メインアプリと Extension で共有するApp Group ID
// Xcode の Signing & Capabilities → App Groups で同じIDを両ターゲットに追加してください
private let appGroupID = "group.com.retasu.hennkannsofutodayo" // ← 実際のIDに変更

@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()
    private init() {}

    private var activity: Activity<ConversionActivityAttributes>?

    /// 変換開始時に Live Activity を起動
    func start(total: Int, firstName: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let attributes = ConversionActivityAttributes(firstName: firstName)
        let state = ConversionActivityAttributes.ContentState(
            completed: 0,
            total: total,
            currentFileName: firstName
        )
        let content = ActivityContent(state: state, staleDate: nil)

        activity = try? Activity.request(
            attributes: attributes,
            content: content,
            pushType: nil
        )
    }

    /// 進捗更新
    func update(completed: Int, total: Int, currentFileName: String) async {
        let state = ConversionActivityAttributes.ContentState(
            completed: completed,
            total: total,
            currentFileName: currentFileName
        )
        let content = ActivityContent(state: state, staleDate: nil)
        await activity?.update(content)
    }

    /// 変換完了時に Live Activity を終了 & ウィジェットデータを保存
    func end(completed: Int, total: Int) async {
        let label = completed == total ? "完了！" : "\(completed)/\(total) 完了"
        let state = ConversionActivityAttributes.ContentState(
            completed: completed,
            total: total,
            currentFileName: label
        )
        let content = ActivityContent(
            state: state,
            staleDate: Date().addingTimeInterval(5)
        )
        await activity?.end(content, dismissalPolicy: .after(Date().addingTimeInterval(5)))
        activity = nil

        // ウィジェット用データをApp Groupに保存 & 再読み込みをトリガー
        saveWidgetData(completed: completed)
    }

    // MARK: - Widget Data (App Group経由)

    private func saveWidgetData(completed: Int) {
        guard let defaults = UserDefaults(suiteName: appGroupID) else { return }
        let prev = defaults.integer(forKey: "totalConverted")
        defaults.set(prev + completed, forKey: "totalConverted")
        defaults.set(Date(), forKey: "lastConvertedDate")
        WidgetCenter.shared.reloadTimelines(ofKind: "ConversionWidget")
    }

    /// 最後に変換したファイル名をApp Groupに保存（ConversionService.convertAll内で呼ぶ）
    static func saveLastFileName(_ name: String) {
        UserDefaults(suiteName: appGroupID)?.set(name, forKey: "lastFileName")
    }
}
