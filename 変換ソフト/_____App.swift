// ExtensionChangerApp.swift
// アプリのエントリーポイント。起動時にキャッシュを自動削除する。

import SwiftUI

@main
struct ExtensionChangerApp: App {


init() {
    // アプリ起動のたびに前回のキャッシュを削除
    CacheManager.shared.clearAllCache()
}

var body: some Scene {
    WindowGroup {
        ContentView()
    }
}


}
