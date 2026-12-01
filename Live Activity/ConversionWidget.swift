// ConversionWidget.swift
// ExtChanger - ホーム画面ウィジェット (HIG準拠再設計)
// HIG Widgetガイドライン:
//   - 単一の目的を明確に
//   - システムフォント・Dynamic Type対応
//   - 適切なパディング（widget familyごと）
//   - コンテンツ背景は .containerBackground を使用
//   - ボタンは borderedProminent または borderless を使用し、カスタム塗りつぶしは避ける
//   - アクセシビリティラベルを適切に設定
import WidgetKit
import SwiftUI
import AppIntents

// MARK: - ウィジェット用Intent

struct OpenAndConvertIntent: AppIntent {
    static var title: LocalizedStringResource = "変換アプリを開く"
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult & OpensIntent {
        guard let url = URL(string: "extchanger://convert") else {
            throw URLError(.badURL)
        }
        return .result(opensIntent: OpenURLIntent(url))
    }
}

private let appGroupID = "group.com.retasu.hennkannsofutodayo" // TODO: 実アプリのApp Group IDに差し替え

// MARK: - ウィジェット用データモデル

struct ConversionWidgetEntry: TimelineEntry {
    let date: Date
    let totalConverted: Int
    let lastFileName: String
    let lastConvertedDate: Date?
}

// MARK: - Provider

struct ConversionWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> ConversionWidgetEntry {
        ConversionWidgetEntry(
            date: .now,
            totalConverted: 0,
            lastFileName: "—",
            lastConvertedDate: nil
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ConversionWidgetEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ConversionWidgetEntry>) -> Void) {
        let entry = loadEntry()
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: .now)!
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func loadEntry() -> ConversionWidgetEntry {
        let defaults = UserDefaults(suiteName: appGroupID)
        let total = defaults?.integer(forKey: "totalConverted") ?? 0
        let lastName = defaults?.string(forKey: "lastFileName") ?? "—"
        let lastDate = defaults?.object(forKey: "lastConvertedDate") as? Date
        return ConversionWidgetEntry(
            date: .now,
            totalConverted: total,
            lastFileName: lastName,
            lastConvertedDate: lastDate
        )
    }
}

// MARK: - Small ウィジェット

struct ConversionWidgetSmallView: View {
    let entry: ConversionWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // アイコン＋アプリ名
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.tint)
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)

                Text("ExtChanger")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("アプリ名: ExtChanger")

                Spacer(minLength: 0)
            }

            // 大きな件数表示
            VStack(alignment: .leading, spacing: 2) {
                Text("\(entry.totalConverted)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.tint)
                    .minimumScaleFactor(0.5)
                    .accessibilityLabel("変換済みファイル数 \(entry.totalConverted) 件")

                Text("ファイル変換済み")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            // プライマリ操作：アプリを開いて変換
            Button(intent: OpenAndConvertIntent()) {
                Label("変換する", systemImage: "arrow.triangle.2.circlepath")
                    .labelStyle(.titleAndIcon)
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .controlSize(.small)
            .accessibilityHint("アプリを開いて変換を開始します")
        }
        .padding(14)
        .containerBackground(for: .widget) { Color(.systemBackground) }
    }
}

// MARK: - Medium ウィジェット

struct ConversionWidgetMediumView: View {
    let entry: ConversionWidgetEntry

    var body: some View {
        HStack(spacing: 0) {
            // 左：件数＋変換ボタン
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.tint)
                        .font(.caption.weight(.semibold))
                        .accessibilityHidden(true)

                    Text("ExtChanger")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("アプリ名: ExtChanger")
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(entry.totalConverted)")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.tint)
                        .minimumScaleFactor(0.4)
                        .accessibilityLabel("変換済みファイル数 \(entry.totalConverted) 件")

                    Text("ファイル変換済み")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                Button(intent: OpenAndConvertIntent()) {
                    Label("変換する", systemImage: "arrow.triangle.2.circlepath")
                        .labelStyle(.titleAndIcon)
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .controlSize(.small)
                .accessibilityHint("アプリを開いて変換を開始します")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 14)
            .padding([.top, .bottom], 14)

            Divider().padding(.vertical, 12)

            // 右：最後に変換したファイル
            VStack(alignment: .leading, spacing: 8) {
                Text("最後に変換")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Image(systemName: "doc.fill")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.tint)
                        .font(.title3)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.lastFileName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .accessibilityLabel("最後に変換したファイル名: \(entry.lastFileName)")

                        if let date = entry.lastConvertedDate {
                            Text(date, style: .relative)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .accessibilityLabel("\(date.formatted(.relative(presentation: .named))) に変換")
                        } else {
                            Text("まだ変換なし")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .accessibilityLabel("まだ変換はありません")
                        }
                    }

                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding([.top, .bottom], 14)
        }
        .containerBackground(for: .widget) { Color(.systemBackground) }
    }
}

// MARK: - Widget本体

struct ConversionWidget: Widget {
    let kind: String = "ConversionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ConversionWidgetProvider()) { entry in
            ConversionWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("変換ファイル数")
        .description("変換済みファイルの統計と最後に変換したファイルを表示します")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct ConversionWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: ConversionWidgetEntry

    var body: some View {
        switch family {
        case .systemSmall:
            ConversionWidgetSmallView(entry: entry)
        case .systemMedium:
            ConversionWidgetMediumView(entry: entry)
        default:
            ConversionWidgetSmallView(entry: entry)
        }
    }
}
