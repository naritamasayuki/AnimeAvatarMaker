import Foundation
import UIKit

/// 匿名フィードバックの種別
enum FeedbackCategory: String, CaseIterable, Identifiable, Sendable {
    case feature
    case bug
    case improvement
    case other

    var id: String { rawValue }

    /// 表示用のローカライズ済み名称
    var localizedTitle: String {
        switch self {
        case .feature:
            return String(localized: "feedback.category.feature")
        case .bug:
            return String(localized: "feedback.category.bug")
        case .improvement:
            return String(localized: "feedback.category.improvement")
        case .other:
            return String(localized: "feedback.category.other")
        }
    }

    /// 受信メール内で判別しやすい固定ラベル
    var mailLabel: String {
        switch self {
        case .feature: return "機能・パーツ要望"
        case .bug: return "不具合報告"
        case .improvement: return "改善提案"
        case .other: return "その他"
        }
    }
}

/// 匿名フィードバック送信時のエラー
enum FeedbackError: LocalizedError {
    case emptyMessage
    case messageTooLong(maxLength: Int)
    case invalidEndpoint
    case serverError(statusCode: Int)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .emptyMessage:
            return String(localized: "feedback.error.emptyMessage")
        case .messageTooLong(let maxLength):
            return String(localized: "feedback.error.tooLong \(maxLength)")
        case .invalidEndpoint:
            return String(localized: "feedback.error.invalidEndpoint")
        case .serverError(let statusCode):
            return String(localized: "feedback.error.server \(statusCode)")
        case .networkError:
            return String(localized: "feedback.error.network")
        }
    }
}

/// FormSubmit へ送信する完全匿名ペイロード（氏名・メールアドレス等の個人情報は一切含まない）
struct FeedbackPayload: Codable, Equatable, Sendable {
    let _subject: String
    let _template: String
    let _captcha: String
    let app: String
    let category: String
    let message: String
    let appVersion: String
    let osVersion: String
    let locale: String
}

/// FormSubmit を利用して完全匿名で要望・不具合報告を送信するサービス
final class FeedbackService: Sendable {
    static let defaultEndpoint = URL(string: "https://formsubmit.co/ajax/doronko.narunaru@gmail.com")!
    static let maxMessageLength = 2000

    private let endpoint: URL
    private let session: URLSession

    init(endpoint: URL = FeedbackService.defaultEndpoint, session: URLSession = .shared) {
        self.endpoint = endpoint
        self.session = session
    }

    /// 匿名フィードバックを非同期で送信する
    @MainActor
    func submit(category: FeedbackCategory, message: String) async throws {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw FeedbackError.emptyMessage
        }
        guard trimmed.count <= Self.maxMessageLength else {
            throw FeedbackError.messageTooLong(maxLength: Self.maxMessageLength)
        }

        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        let osVersion = "iOS \(UIDevice.current.systemVersion)"

        let payload = FeedbackPayload(
            _subject: "[AniMe] 匿名フィードバック（\(category.mailLabel)）",
            _template: "table",
            _captcha: "false",
            app: "AniMe",
            category: category.mailLabel,
            message: trimmed,
            appVersion: "\(version) (\(build))",
            osVersion: osVersion,
            locale: Locale.current.identifier
        )

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("https://naritamasayuki.github.io/AnimeAvatarMaker/", forHTTPHeaderField: "Referer")
        request.httpBody = try JSONEncoder().encode(payload)

        AppLogger.feedback.info("Submitting anonymous feedback (category: \(category.rawValue, privacy: .public))")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            AppLogger.feedback.error("Feedback network error: \(error.localizedDescription, privacy: .public)")
            throw FeedbackError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            AppLogger.feedback.error("Feedback invalid response type")
            throw FeedbackError.serverError(statusCode: -1)
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            AppLogger.feedback.error("Feedback server error status=\(httpResponse.statusCode)")
            throw FeedbackError.serverError(statusCode: httpResponse.statusCode)
        }

        // FormSubmit が {"success":"false",...} を返す場合の安全チェック
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let success = json["success"] {
            let isSuccess: Bool
            if let boolVal = success as? Bool {
                isSuccess = boolVal
            } else if let strVal = success as? String {
                isSuccess = (strVal.lowercased() == "true")
            } else {
                isSuccess = true
            }
            if !isSuccess {
                AppLogger.feedback.error("FormSubmit returned success=false")
                throw FeedbackError.serverError(statusCode: httpResponse.statusCode)
            }
        }

        AppLogger.feedback.info("Anonymous feedback submitted successfully")
    }
}
