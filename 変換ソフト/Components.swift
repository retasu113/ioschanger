// Components.swift
// ExtChanger - UIコンポーネント (HIG準拠再設計)
// 設計指針:
//   - Clarity: システムフォント・Dynamic Type、セマンティックカラー、十分なコントラスト
//   - Deference: コンテンツを主役に、マテリアルと透過で階層を示す
//   - Depth: カード・角丸・アニメーションで視覚的レイヤーを明確に
//   - アクセシビリティ: VoiceOverラベル・ヒント、44pt以上のタップ領域、減衰モーション対応
import SwiftUI
import PhotosUI
import AVKit
import UIKit

// MARK: - 共通デザイン定数

private enum Design {
    // 角丸
    static let cardRadius: CGFloat = 16
    static let buttonRadius: CGFloat = 14
    static let pillRadius: CGFloat = 8
    // スペーシング
    static let spacing: CGFloat = 16
    static let smallSpacing: CGFloat = 8
    static let innerPadding: CGFloat = 12
    // タイポグラフィは SwiftUI の Dynamic Type スタイルを使用
    // タッチ領域: 最小 44 x 44 pt (HIG)
}

// MARK: - 空の状態（ドロップゾーン）

/// ファイルがゼロ件のときに表示する空の状態。HIGのEmpty Stateパターンに準拠。
struct DropZoneView: View {
    @ObservedObject var vm: ContentViewModel

    var body: some View {
        VStack(spacing: Design.spacing) {
            Spacer(minLength: 0)

            // アイコンカード
            ZStack {
                RoundedRectangle(cornerRadius: Design.cardRadius)
                    .fill(Color.blue.opacity(0.10))
                    .frame(width: 110, height: 110)

                Image(systemName: "arrow.down.to.app")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(.blue)
            }
            .accessibilityHidden(true)

            VStack(spacing: Design.smallSpacing) {
                Text("ファイルを追加")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.primary)

                Text("画像・動画をまとめて追加し、拡張子を変換できます。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }

            VStack(spacing: Design.smallSpacing) {
                // プライマリ操作：ファイルアプリ
                Button {
                    vm.showFilePicker = true
                } label: {
                    Label("ファイルから選択", systemImage: "folder")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.blue)
                .accessibilityHint("ファイルAppから画像や動画を選択して追加します")

                // セカンダリ操作：写真App
                PhotosPicker(
                    selection: $vm.photoPickerItems,
                    maxSelectionCount: 50,
                    matching: .any(of: [.images, .videos])
                ) {
                    Label("写真から選択", systemImage: "photo.on.rectangle.angled")
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(.green)
                .accessibilityHint("写真Appから画像や動画を選択して追加します")
            }
            .padding(.horizontal, Design.spacing)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - ファイルリスト

/// iOS標準のグループ化リストに準拠したファイル一覧。
struct FileListView: View {
    @ObservedObject var vm: ContentViewModel

    var body: some View {
        List {
            ForEach(vm.entries) { entry in
                FileEntryRow(entry: entry, vm: vm)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .onTapGesture {
                        if vm.isEditMode {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                vm.toggleSelection(entry)
                            }
                        }
                    }
                    .contentShape(Rectangle())
            }
            .onDelete { indexSet in
                // 編集モード外でのスワイプ削除にも対応
                let ids = indexSet.map { vm.entries[$0].id }
                withAnimation {
                    vm.entries.removeAll { ids.contains($0.id) }
                }
                Haptic.impact(.light)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        .environment(\.defaultMinListRowHeight, 88)
    }
}

// MARK: - サムネイル

struct ThumbnailView: View {
    let entry: FileEntry
    @State private var thumbnail: UIImage? = nil

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(entry.kind == .image ? Color.blue.opacity(0.12) : Color.purple.opacity(0.12))
                .frame(width: 56, height: 56)

            if let img = thumbnail {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                Image(systemName: entry.kind.icon)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(entry.kind == .image ? Color.blue : Color.purple)
            }

            if entry.kind == .video && thumbnail != nil {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
                    .offset(x: 18, y: 18)
            }
        }
        .frame(width: 56, height: 56)
        .accessibilityHidden(true) // 行全体でラベルを設定するため
        .task {
            thumbnail = await makeThumbnail(for: entry)
        }
    }

    private func makeThumbnail(for entry: FileEntry) async -> UIImage? {
        let url = entry.sourceURL
        _ = url.startAccessingSecurityScopedResource()
        defer { url.stopAccessingSecurityScopedResource() }

        switch entry.kind {
        case .image:
            if let data = try? Data(contentsOf: url) {
                return UIImage(data: data)
            }
            return nil
        case .video:
            let asset = AVURLAsset(url: url)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 112, height: 112)
            let time = CMTime(seconds: 0, preferredTimescale: 600)
            if let cgImage = try? await gen.image(at: time).image {
                return UIImage(cgImage: cgImage)
            }
            return nil
        case .unknown:
            return nil
        }
    }
}

// MARK: - 1ファイル行

/// iOS標準のリストセルに準拠したファイル行。
/// 編集モード時は選択チェック、通常モード時は変換チェックボックスを表示。
struct FileEntryRow: View {
    @ObservedObject var entry: FileEntry
    @ObservedObject var vm: ContentViewModel
    @State private var showPreview = false

    private var isEditSelected: Bool {
        vm.selectedIDs.contains(entry.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Design.innerPadding) {
                // 左：選択インジケータ
                Group {
                    if vm.isEditMode {
                        Image(systemName: isEditSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(isEditSelected ? Color.blue : Color(.tertiaryLabel))
                            .font(.title3)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Button {
                            entry.isSelected.toggle()
                            Haptic.selectionChanged()
                        } label: {
                            Image(systemName: entry.isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(entry.isSelected ? Color.blue : Color(.tertiaryLabel))
                                .font(.title3)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(entry.fileName) を変換対象に \(entry.isSelected ? "含める" : "含めない")")
                        .accessibilityHint("ダブルタップで選択状態を切り替えます")
                    }
                }
                .frame(width: 44, height: 44) // HIG: 最小タップ領域

                // サムネイル＋プレビュー
                Button {
                    if !vm.isEditMode { showPreview = true }
                } label: {
                    ThumbnailView(entry: entry)
                }
                .buttonStyle(.plain)
                .disabled(vm.isEditMode)
                .opacity(vm.isEditMode ? 1 : 1)

                // 右：ファイル情報＋拡張子選択
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.fileName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)

                    HStack(spacing: 6) {
                        // 現在の拡張子バッジ
                        Text(".\(entry.currentExt.uppercased())")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color(.tertiarySystemFill))
                            .clipShape(RoundedRectangle(cornerRadius: Design.pillRadius))

                        Image(systemName: "arrow.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color(.tertiaryLabel))

                        // 変換先拡張子
                        Button {
                            if !vm.isEditMode { vm.openExtPicker(for: entry) }
                        } label: {
                            Text(entry.targetExtension != nil
                                 ? ".\(entry.displayTargetExt)"
                                 : "選択")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(entry.targetExtension != nil ? Color.blue : Color.orange)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                (entry.targetExtension != nil ? Color.blue : Color.orange)
                                .opacity(0.10)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: Design.pillRadius))
                        }
                        .buttonStyle(.plain)
                        .disabled(vm.isEditMode)
                        .accessibilityLabel("変換先拡張子 \(entry.targetExtension?.ext.uppercased() ?? "未選択")")
                        .accessibilityHint("変換後のファイル形式を選択します")
                    }
                }

                Spacer(minLength: 0)

                // 右端：状態アクション（編集モード中は非表示）
                if !vm.isEditMode {
                    EntryActionArea(entry: entry, vm: vm)
                        .transition(.opacity.combined(with: .move(edge: .trailing)))

                    Button {
                        vm.removeEntry(entry)
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("\(entry.fileName) を削除")
                    .accessibilityHint("リストからファイルを削除します")
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 2)
            .contentShape(Rectangle())

            // 区切り線（HIGのリスト区切りに準拠）
            Divider()
                .padding(.leading, 88) // サムネイル位置まで
        }
        .background(
            RoundedRectangle(cornerRadius: Design.cardRadius)
                .fill(isEditSelected && vm.isEditMode
                      ? Color.blue.opacity(0.10)
                      : Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Design.cardRadius)
                .stroke(isEditSelected && vm.isEditMode ? Color.blue.opacity(0.4) : Color.clear, lineWidth: 1.5)
        )
        .sheet(isPresented: $showPreview) {
            PreviewSheet(entry: entry)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.fileName)。\(entry.kind.label)。拡張子 .\(entry.currentExt.uppercased())")
        .accessibilityHint(entry.isSelected ? "変換対象に含まれています" : "変換対象に含まれていません")
        .accessibilityAddTraits(isEditSelected ? .isSelected : [])
    }
}

// MARK: - 右側アクション（状態インジケータ）

struct EntryActionArea: View {
    @ObservedObject var entry: FileEntry
    @ObservedObject var vm: ContentViewModel

    var body: some View {
        Group {
            switch entry.state {
            case .idle:
                if entry.targetExtension != nil {
                    Button {
                        Task { await vm.convertSingle(entry) }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.blue)
                    }
                    .buttonStyle(.plain)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("\(entry.fileName) を変換")
                    .accessibilityHint("選択した拡張子に変換を開始します")
                }
            case .converting:
                ProgressView()
                    .scaleEffect(0.85)
                    .tint(.blue)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("変換中")
            case .success:
                Button {
                    vm.shareSingle(entry)
                } label: {
                    Image(systemName: "square.and.arrow.up.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.green)
                }
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .accessibilityLabel("変換完了。共有")
                .accessibilityHint("変換済みファイルを他のAppで開いたり保存したりできます")
            case .failure:
                Button {
                    entry.state = .idle
                    Haptic.impact(.light)
                } label: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .accessibilityLabel("変換に失敗。再試行")
                .accessibilityHint("拡張子を確認してもう一度変換してください")
            }
        }
    }
}

// MARK: - 下部バー（一括変換）

/// 画面下部に固定する一括変換バー。HIGのツールバー/フッターパターンに準拠。
struct BottomBar: View {
    @ObservedObject var vm: ContentViewModel

    var body: some View {
        HStack(spacing: 12) {
            // 進捗表示
            if vm.isConverting {
                VStack(alignment: .leading, spacing: 2) {
                    Text("変換中… \(vm.progressCompleted) / \(vm.progressTotal)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                    ProgressView(value: Double(vm.progressCompleted), total: Double(max(vm.progressTotal, 1)))
                        .tint(.blue)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if vm.successCount > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.green)
                    Text("\(vm.successCount) 件 変換完了")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.green)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 0)

            // プライマリCTA：一括変換
            Button {
                Task { await vm.convertAll() }
            } label: {
                HStack(spacing: 8) {
                    if vm.isConverting {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.headline.weight(.semibold))
                    }
                    Text(vm.isConverting ? "変換中" : "一括変換")
                        .font(.headline.weight(.semibold))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(vm.canConvertAll ? Color.blue : Color(.tertiarySystemFill))
                .foregroundStyle(vm.canConvertAll ? Color.white : Color(.tertiaryLabel))
                .clipShape(RoundedRectangle(cornerRadius: Design.buttonRadius))
            }
            .disabled(!vm.canConvertAll)
            .buttonStyle(.plain)
            .accessibilityLabel(vm.isConverting ? "変換中です" : "選択したファイルを一括変換します")
            .accessibilityHint(!vm.canConvertAll && !vm.isConverting ? "変換対象のファイルと拡張子を選択してください" : "")
        }
        .padding(.horizontal, Design.spacing)
        .padding(.vertical, 12)
        // iOS 26 Liquid Glass: コントロールレイヤーとしてガラスエフェクトを適用
        .glassEffect()
        .background(.ultraThinMaterial)
        .overlay(
            Divider()
                .padding(.horizontal, Design.spacing),
            alignment: .top
        )
    }
}

// MARK: - 編集モード時の下部バー

struct EditModeBottomBar: View {
    @ObservedObject var vm: ContentViewModel

    var body: some View {
        HStack(spacing: 16) {
            Text(vm.selectedCount > 0 ? "\(vm.selectedCount) 件選択中" : "項目を選択")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(vm.selectedCount > 0 ? .primary : .secondary)
                .accessibilityLabel(vm.selectedCount > 0 ? "\(vm.selectedCount) 件を選択中" : "項目を選択してください")

            Spacer(minLength: 0)

            Button(role: .destructive) {
                vm.removeSelected()
            } label: {
                Label("削除", systemImage: "trash")
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
            .tint(.red)
            .disabled(vm.selectedCount == 0)
            .accessibilityLabel("選択した \(vm.selectedCount) 件を削除")
            .accessibilityHint("リストから選択ファイルを削除します")
        }
        .padding(.horizontal, Design.spacing)
        .padding(.vertical, 12)
        // iOS 26 Liquid Glass: コントロールレイヤーとしてガラスエフェクトを適用
        .glassEffect()
        .background(.ultraThinMaterial)
    }
}

// MARK: - 追加メニュー

struct AddFileMenu: View {
    @ObservedObject var vm: ContentViewModel

    var body: some View {
        Menu {
            Button {
                vm.showFilePicker = true
            } label: {
                Label("ファイルから選択", systemImage: "folder")
            }

            PhotosPicker(
                selection: $vm.photoPickerItems,
                maxSelectionCount: 50,
                matching: .any(of: [.images, .videos])
            ) {
                Label("写真から選択", systemImage: "photo.on.rectangle.angled")
            }
        } label: {
            Image(systemName: "plus.circle.fill")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.blue)
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel("ファイルを追加")
        .accessibilityHint("ファイルAppまたは写真Appから画像・動画を追加します")
    }
}

// MARK: - プレビューシート

struct PreviewSheet: View {
    @ObservedObject var entry: FileEntry
    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage? = nil
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if entry.kind == .video {
                    VideoPlayer(player: AVPlayer(url: entry.sourceURL))
                        .ignoresSafeArea(edges: .bottom)
                } else if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .scaleEffect(scale)
                        .gesture(
                            MagnificationGesture()
                                .onChanged { val in
                                    scale = lastScale * val
                                }
                                .onEnded { _ in
                                    lastScale = scale
                                    if scale < 1.0 {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                            scale = 1.0
                                        }
                                        lastScale = 1.0
                                    }
                                }
                        )
                        .onTapGesture(count: 2) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                scale = scale > 1.0 ? 1.0 : 2.5
                                lastScale = scale
                            }
                        }
                } else {
                    ProgressView()
                        .tint(.white)
                }
            }
            .navigationTitle(entry.fileName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(.black.opacity(0.8), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") {
                        dismiss()
                    }
                    .foregroundStyle(.white)
                    .accessibilityHint("プレビューを閉じてファイル一覧に戻ります")
                }
            }
        }
        .task {
            let url = entry.sourceURL
            _ = url.startAccessingSecurityScopedResource()
            defer { url.stopAccessingSecurityScopedResource() }

            if entry.kind == .image {
                if let data = try? Data(contentsOf: url) {
                    image = UIImage(data: data)
                }
            }
        }
    }
}

// MARK: - 拡張子ピッカーシート

/// 変換先拡張子を選択するシート。HIGのグリッド選択パターンに準拠。
struct ExtPickerSheet: View {
    @ObservedObject var entry: FileEntry
    @Environment(\.dismiss) private var dismiss

    let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // ファイル情報ヘッダー
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Image(systemName: entry.kind.icon)
                                .foregroundStyle(entry.kind == .image ? Color.blue : Color.purple)
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.fileName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text("現在: .\(entry.currentExt.uppercased())")
                                    .font(.caption2.weight(.medium).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.horizontal, Design.spacing)

                    Text("変換先を選択")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, Design.spacing)

                    // グリッド選択
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(entry.availableExtensions) { opt in
                            let isSelected = entry.targetExtension?.id == opt.id
                            Button {
                                entry.targetExtension = opt
                                if case .success = entry.state { entry.state = .idle }
                                Haptic.selectionChanged()
                                dismiss()
                            } label: {
                                VStack(spacing: 6) {
                                    Text(".\(opt.ext)")
                                        .font(.system(.subheadline, design: .monospaced).weight(.bold))
                                        .foregroundStyle(isSelected ? .white : .primary)
                                    Text(opt.description)
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Color.secondary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.center)
                                }
                                .padding(.vertical, 14)
                                .padding(.horizontal, 8)
                                .frame(maxWidth: .infinity, minHeight: 96)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(isSelected ? Color.blue : Color(.tertiarySystemGroupedBackground))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(".\(opt.ext) \(opt.description)")
                            .accessibilityHint(isSelected ? "選択済み" : "変換先として選択します")
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, Design.spacing)
                }
                .padding(.vertical, 8)
            }
            .navigationTitle("拡張子を変更")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") {
                        dismiss()
                    }
                    .accessibilityHint("拡張子選択をキャンセルしてファイル一覧に戻ります")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(false)
    }
}

// MARK: - 共有シート

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uivc: UIActivityViewController, context: Context) {}
}
