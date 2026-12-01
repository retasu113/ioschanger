// Live_ActivityBundle.swift
// ターゲット: Live ActivityExtension のみ
import WidgetKit
import SwiftUI

@main
struct Live_ActivityBundle: WidgetBundle {
    var body: some Widget {
        // ホーム画面ウィジェット
        ConversionWidget()

        // Live Activity
        ConversionLiveActivityView()
    }
}
