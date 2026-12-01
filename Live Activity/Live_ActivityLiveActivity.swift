// Live_ActivityLiveActivity.swift
// ExtChanger - Live Activity (HIG準拠再設計)
// HIG Live Activityガイドライン:
//   - タイムリーで関連性の高い情報のみを表示
//   - システムフォント・適切なコントラスト
//   - ダイナミックアイランドはコンパクト・ミニマル・展開の3状態を備える
//   - ロック画面では簡潔に、進捗と現在のファイル名を明確に
import SwiftUI
import ActivityKit
import WidgetKit

struct ConversionLiveActivityView: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ConversionActivityAttributes.self) { context in
            // ロック画面表示
            LockScreenLiveActivityView(context: context)
                .activityBackgroundTint(Color(.systemBackground).opacity(0.92))
        } dynamicIsland: { context in
            DynamicIsland {
                // --- ダイナミックアイランド：展開時 ---
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .foregroundStyle(.blue)
                            .font(.title3.weight(.semibold))
                        Text("変換中")
                            .font(.caption.weight(.semibold))
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.progressText)
                        .font(.callout.weight(.bold).monospacedDigit())
                        .foregroundStyle(.blue)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.currentFileName)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(value: context.state.progress)
                        .tint(.blue)
                        .padding(.horizontal, 8)
                        .padding(.top, 4)
                }
            } compactLeading: {
                // コンパクト表示（左）
                Image(systemName: "arrow.triangle.2.circlepath")
                    .foregroundStyle(.blue)
                    .font(.caption.weight(.semibold))
            } compactTrailing: {
                // コンパクト表示（右）
                Text(context.state.progressText)
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.blue)
            } minimal: {
                // ミニマル表示
                ProgressView(value: context.state.progress)
                    .progressViewStyle(.circular)
                    .tint(.blue)
            }
        }
    }
}

// MARK: - ロック画面ビュー

struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<ConversionActivityAttributes>

    var body: some View {
        HStack(spacing: 14) {
            // アイコン：変換中は回転アニメーション
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.15))
                    .frame(width: 46, height: 46)

                Image(systemName: "arrow.triangle.2.circlepath")
                    .foregroundStyle(.blue)
                    .font(.title3.weight(.semibold))
                    .rotationEffect(
                        .degrees(context.state.progress < 1 ? 360 : 0)
                    )
                    .animation(
                        context.state.progress < 1
                            ? .linear(duration: 1.5).repeatForever(autoreverses: false)
                            : .default,
                        value: context.state.progress
                    )
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                // タイトル行：件数
                HStack {
                    Text("拡張子変換中")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    Spacer(minLength: 0)

                    Text(context.state.progressText)
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.blue)
                }

                // 進捗バー
                ProgressView(value: context.state.progress)
                    .tint(.blue)

                // 現在処理中のファイル名
                Text(context.state.currentFileName)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityLabel("現在のファイル: \(context.state.currentFileName)")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}
