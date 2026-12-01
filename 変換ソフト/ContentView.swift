// ContentView.swift
// ExtChanger - メイン画面 (iOS 26 HIG / Liquid Glass 準拠)
// 設計指針:
//   - コンテンツレイヤー（ファイル一覧・空状態）は下層、システム背景色を使用
//   - コントロールレイヤー（ナビゲーション・ツールバー）は上層、Liquid Glass で浮遊
//   - ナビゲーションバーは透明化し、コンテンツがフルエッジで表示される
import SwiftUI
import PhotosUI

struct ContentView: View {
    @StateObject private var vm = ContentViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if vm.entries.isEmpty {
                    // 空の状態：コンテンツレイヤー（Liquid Glass は適用しない）
                    DropZoneView(vm: vm)
                } else {
                    // ファイル一覧：コンテンツレイヤー
                    FileListView(vm: vm)
                }
            }
            .navigationTitle("拡張子変換")
            .navigationBarTitleDisplayMode(.inline)
            // iOS 26: ナビゲーションバーを透明にし、コンテンツがその下にスクロールする
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                // 左：全削除 / 編集モード中は全選択・解除
                ToolbarItem(placement: .topBarLeading) {
                    if !vm.entries.isEmpty {
                        if vm.isEditMode {
                            Button {
                                if vm.selectedCount == vm.entries.count {
                                    vm.deselectAll()
                                } else {
                                    vm.selectAll()
                                }
                            } label: {
                                Label(
                                    vm.selectedCount == vm.entries.count ? "全て解除" : "全て選択",
                                    systemImage: vm.selectedCount == vm.entries.count
                                        ? "checkmark.circle"
                                        : "checkmark.circle.badge.plus"
                                )
                                .labelStyle(.titleAndIcon)
                                .font(.subheadline.weight(.semibold))
                            }
                            .accessibilityLabel(vm.selectedCount == vm.entries.count ? "全て選択解除" : "全て選択")
                        } else {
                            Button(role: .destructive) {
                                vm.requestRemoveAll()
                            } label: {
                                Label("全て削除", systemImage: "trash")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .accessibilityHint("リスト内の全ファイルを削除します")
                        }
                    }
                }

                // 右：追加メニュー / 編集モード切替
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !vm.isEditMode {
                        AddFileMenu(vm: vm)
                    }
                    if !vm.entries.isEmpty {
                        Button {
                            vm.toggleEditMode()
                        } label: {
                            Label(
                                vm.isEditMode ? "完了" : "選択",
                                systemImage: vm.isEditMode ? "checkmark" : "cursorarrow.click"
                            )
                            .labelStyle(.titleAndIcon)
                            .font(.subheadline.weight(.semibold))
                        }
                        .accessibilityLabel(vm.isEditMode ? "選択モードを終了" : "選択モードを開始")
                        .accessibilityHint("ファイルを複数選択して一括削除できます")
                    }
                }
            }
            // iOS 26: 下部コントロールバーを safeAreaInset で固定（Liquid Glass コントロールレイヤー）
            .safeAreaInset(edge: .bottom) {
                if !vm.isEditMode {
                    BottomBar(vm: vm)
                } else {
                    EditModeBottomBar(vm: vm)
                }
            }
        }
        // ファイルインポーター（ファイルAppから追加）
        .fileImporter(
            isPresented: $vm.showFilePicker,
            allowedContentTypes: vm.allUTTypes,
            allowsMultipleSelection: true
        ) { result in
            vm.handleFilePicker(result: result)
        }
        // エラーアラート
        .alert("エラー", isPresented: $vm.showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(vm.errorMessage)
        }
        // 全削除確認アラート
        .alert("すべて削除しますか？", isPresented: $vm.showDeleteAllConfirm) {
            Button("削除", role: .destructive) {
                vm.confirmRemoveAll()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("\(vm.entries.count) 件のファイルがリストから削除されます。")
        }
        // 共有シート（一括）
        .sheet(isPresented: $vm.showShareSheet) {
            ShareSheet(items: vm.shareItems)
        }
        // 共有シート（単体）
        .sheet(isPresented: $vm.showSingleShareSheet) {
            if let url = vm.singleShareURL {
                ShareSheet(items: [url])
            }
        }
        // 拡張子ピッカーシート
        .sheet(item: $vm.selectedEntryForExtPicker) { entry in
            ExtPickerSheet(entry: entry)
        }
        // ウィジェットの「変換する」ボタンからのDeepLink受信
        .onOpenURL { url in
            if url.scheme == "extchanger" && url.host == "convert" {
                Task { await vm.convertAll() }
            }
        }
    }
}
