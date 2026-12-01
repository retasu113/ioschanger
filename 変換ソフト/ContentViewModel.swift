// ContentViewModel.swift
// ExtChanger - メイン画面の状態管理 (HIG準拠再設計)
import SwiftUI
import PhotosUI
import Combine
import UIKit

/// UI向けハプティクスフィードバック
enum Haptic {
    static let selection = UISelectionFeedbackGenerator()
    static let impactLight = UIImpactFeedbackGenerator(style: .light)
    static let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    static let impactHeavy = UIImpactFeedbackGenerator(style: .heavy)
    static let success = UINotificationFeedbackGenerator()
    static let error = UINotificationFeedbackGenerator()

    static func prepare() {
        selection.prepare()
        impactLight.prepare()
        impactMedium.prepare()
        impactHeavy.prepare()
        success.prepare()
        error.prepare()
    }

    static func selectionChanged() { Haptic.selection.selectionChanged() }
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        switch style {
        case .light: Haptic.impactLight.impactOccurred()
        case .medium: Haptic.impactMedium.impactOccurred()
        case .heavy: Haptic.impactHeavy.impactOccurred()
        case .rigid: Haptic.impactHeavy.impactOccurred()
        case .soft: Haptic.impactLight.impactOccurred()
        @unknown default: Haptic.impactMedium.impactOccurred()
        }
    }
    static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        switch type {
        case .success: Haptic.success.notificationOccurred(.success)
        case .error: Haptic.error.notificationOccurred(.error)
        case .warning: Haptic.error.notificationOccurred(.warning)
        @unknown default: Haptic.success.notificationOccurred(.success)
        }
    }
}

@MainActor
final class ContentViewModel: ObservableObject {

    // MARK: - ファイル一覧

    @Published var entries: [FileEntry] = []

    // MARK: - ファイル選択ピッカー

    @Published var showFilePicker = false

    // MARK: - 変換状態

    @Published var isConverting = false
    @Published var progressCompleted = 0
    @Published var progressTotal = 0

    // MARK: - エラー表示

    @Published var showError = false
    @Published var errorMessage = ""

    // MARK: - 共有シート

    @Published var shareItems: [URL] = []
    @Published var showShareSheet = false
    @Published var singleShareURL: URL? = nil
    @Published var showSingleShareSheet = false

    // MARK: - 拡張子ピッカー

    @Published var selectedEntryForExtPicker: FileEntry? = nil

    // MARK: - 編集モード（ファイルアプリ風選択削除）

    @Published var isEditMode = false
    @Published var selectedIDs: Set<UUID> = []

    // MARK: - 全削除確認アラート

    @Published var showDeleteAllConfirm = false

    // MARK: - 写真ピッカー

    @Published var photoPickerItems: [PhotosPickerItem] = [] {
        didSet {
            Task { await loadPhotoItems() }
        }
    }

    var allUTTypes: [UTType] {
        [.image, .movie, .video, .item]
    }

    /// 一括変換可能か
    var canConvertAll: Bool {
        !isConverting && entries.contains { $0.isSelected && $0.targetExtension != nil }
    }

    /// 成功済み件数
    var successCount: Int {
        entries.filter { $0.state.isSuccess }.count
    }

    /// 編集モードで選択中のエントリ数
    var selectedCount: Int { selectedIDs.count }

    // MARK: - ファイル追加

    func handleFilePicker(result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            Haptic.impact(.light)
            addFiles(urls: urls)
        case .failure(let e):
            Haptic.notification(.error)
            showErr(e.localizedDescription)
        }
    }

    func addFiles(urls: [URL]) {
        let new = urls.map { FileEntry(url: $0) }
        entries.append(contentsOf: new)
        Haptic.selectionChanged()
    }

    private func loadPhotoItems() async {
        for item in photoPickerItems {
            let isVideo = item.supportedContentTypes.contains {
                $0.conforms(to: .movie) || $0.conforms(to: .video)
            }
            let ext = isVideo ? "mov" : "jpg"
            if let data = try? await item.loadTransferable(type: Data.self) {
                let url = CacheManager.shared.destinationURL(baseName: "import", newExtension: ext)
                try? data.write(to: url)
                entries.append(FileEntry(url: url))
            }
        }
        photoPickerItems = []
        Haptic.selectionChanged()
    }

    // MARK: - 削除

    func removeEntry(_ entry: FileEntry) {
        withAnimation(.easeInOut(duration: 0.25)) {
            entries.removeAll { $0.id == entry.id }
        }
        Haptic.impact(.light)
    }

    /// 編集モードで選択中のものを削除
    func removeSelected() {
        withAnimation(.easeInOut(duration: 0.25)) {
            entries.removeAll { selectedIDs.contains($0.id) }
            selectedIDs.removeAll()
            isEditMode = false
        }
        Haptic.impact(.medium)
    }

    /// 全削除確認アラートを出す
    func requestRemoveAll() {
        showDeleteAllConfirm = true
    }

    /// 確認後に実際に全削除
    func confirmRemoveAll() {
        withAnimation(.easeInOut(duration: 0.25)) {
            entries.removeAll()
            selectedIDs.removeAll()
            isEditMode = false
        }
        Haptic.impact(.heavy)
    }

    // MARK: - 編集モード

    func toggleEditMode() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            isEditMode.toggle()
            if !isEditMode { selectedIDs.removeAll() }
        }
        Haptic.selectionChanged()
    }

    func toggleSelection(_ entry: FileEntry) {
        if selectedIDs.contains(entry.id) {
            selectedIDs.remove(entry.id)
        } else {
            selectedIDs.insert(entry.id)
        }
        Haptic.selectionChanged()
    }

    func selectAll() {
        selectedIDs = Set(entries.map { $0.id })
        Haptic.selectionChanged()
    }

    func deselectAll() {
        selectedIDs.removeAll()
        Haptic.selectionChanged()
    }

    // MARK: - 変換

    func convertAll() async {
        let targets = entries.filter { $0.isSelected && $0.targetExtension != nil }
        guard !targets.isEmpty else {
            Haptic.notification(.error)
            showErr("変換するファイルを選択してください")
            return
        }

        Haptic.notification(.success)
        isConverting = true
        progressCompleted = 0
        progressTotal = targets.count

        LiveActivityManager.shared.start(total: targets.count, firstName: targets.first?.fileName ?? "")

        let results = await ConversionService.shared.convertAll(entries: targets) { done, total async in
            self.progressCompleted = done
            self.progressTotal = total
            let name = done < targets.count ? targets[done].fileName : "完了"
            await LiveActivityManager.shared.update(completed: done, total: total, currentFileName: name)
        }

        let succeeded = results.compactMap { $0.1 }
        isConverting = false

        await LiveActivityManager.shared.end(completed: succeeded.count, total: targets.count)

        if !succeeded.isEmpty {
            shareItems = succeeded
            showShareSheet = true
            Haptic.notification(.success)
        } else {
            Haptic.notification(.error)
        }
    }

    func convertSingle(_ entry: FileEntry) async {
        entry.state = .converting
        Haptic.impact(.light)
        let url = await ConversionService.shared.convert(entry: entry)
        if let url {
            entry.state = .success(url)
            LiveActivityManager.saveLastFileName(entry.fileName)
            Haptic.notification(.success)
        } else {
            entry.state = .failure("変換に失敗しました")
            Haptic.notification(.error)
        }
    }

    func shareSingle(_ entry: FileEntry) {
        guard let url = entry.state.outputURL else { return }
        singleShareURL = url
        showSingleShareSheet = true
        Haptic.impact(.light)
    }

    func openExtPicker(for entry: FileEntry) {
        selectedEntryForExtPicker = entry
        Haptic.impact(.light)
    }

    private func showErr(_ msg: String) {
        errorMessage = msg
        showError = true
    }
}
