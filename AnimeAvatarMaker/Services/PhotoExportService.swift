import Foundation
import Photos
import SwiftUI
import UIKit

/// 画像書き出し・写真ライブラリ保存に関するエラー
enum PhotoExportError: LocalizedError {
    case renderFailed
    case permissionDenied
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .renderFailed:
            return String(localized: "error.export.renderFailed")
        case .permissionDenied:
            return String(localized: "error.export.permissionDenied")
        case .saveFailed:
            return String(localized: "error.export.saveFailed")
        }
    }
}

/// X / Instagram / LINE 向けの最適化アイコン書き出しプラットフォーム
enum SNSIconPlatform: String, CaseIterable, Identifiable, Sendable {
    case x
    case instagram
    case line

    var id: String { rawValue }

    /// 各SNSのアイコン推奨サイズ（ピクセル）
    var exportSize: CGSize {
        switch self {
        case .x:
            return CGSize(width: 800, height: 800)
        case .instagram:
            return CGSize(width: 1080, height: 1080)
        case .line:
            return CGSize(width: 1080, height: 1080)
        }
    }

    var localizedTitle: String {
        switch self {
        case .x:
            return String(localized: "creator.export.sns.x")
        case .instagram:
            return String(localized: "creator.export.sns.instagram")
        case .line:
            return String(localized: "creator.export.sns.line")
        }
    }

    var systemImage: String {
        switch self {
        case .x:
            return "at.circle.fill"
        case .instagram:
            return "camera.aperture"
        case .line:
            return "message.circle.fill"
        }
    }
}

/// 高解像度アバター画像のレンダリングと写真ライブラリ保存を行うサービス
@MainActor
final class PhotoExportService {
    static let watermarkPreferenceKey = "exportShowWatermark"

    /// SwiftUI ビューを指定サイズ（ピクセル）の UIImage にレンダリングする
    func renderImage<V: View>(from view: V, size: CGSize = CGSize(width: 1024, height: 1024)) throws -> UIImage {
        let renderer = ImageRenderer(
            content: view.frame(width: size.width, height: size.height)
        )
        renderer.scale = 1.0
        guard let image = renderer.uiImage else {
            AppLogger.renderer.error("ImageRenderer による画像生成に失敗しました")
            throw PhotoExportError.renderFailed
        }
        return image
    }

    /// 生成した画像を写真ライブラリに保存する
    func saveToPhotoLibrary(_ image: UIImage) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            AppLogger.renderer.warning("写真ライブラリへの書き込み権限が拒否されました: status=\(status.rawValue)")
            throw PhotoExportError.permissionDenied
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, error in
                if success {
                    AppLogger.renderer.info("写真ライブラリへの保存が完了しました")
                    continuation.resume()
                } else {
                    let message = error?.localizedDescription ?? "Unknown error"
                    AppLogger.renderer.error("写真ライブラリ保存エラー: \(message)")
                    continuation.resume(throwing: PhotoExportError.saveFailed(message))
                }
            }
        }
    }
}
