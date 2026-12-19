import Foundation
import os

/// アプリ全体で統一された構造化ロガーを提供するユーティリティ
enum AppLogger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.antigravity.AnimeAvatarMaker"

    /// 顔特徴解析（Vision / CoreImage）用ロガー
    static let faceAnalysis = Logger(subsystem: subsystem, category: "FaceAnalysis")

    /// 画像レンダリング・書き出し用ロガー
    static let renderer = Logger(subsystem: subsystem, category: "Renderer")

    /// ローカル永続化（保存・読み込み）用ロガー
    static let storage = Logger(subsystem: subsystem, category: "Storage")

    /// 広告（バナー・リワード）用ロガー
    static let ads = Logger(subsystem: subsystem, category: "Ads")

    /// UI・全般用ロガー
    static let ui = Logger(subsystem: subsystem, category: "UI")

    /// 匿名フィードバック送信用ロガー
    static let feedback = Logger(subsystem: subsystem, category: "Feedback")

    /// StoreKit 課金用ロガー
    static let store = Logger(subsystem: subsystem, category: "Store")
}
