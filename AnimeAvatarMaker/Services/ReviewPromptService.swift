import Foundation

/// アプリ内レビュー依頼（StoreKit requestReview）の表示タイミングを管理するトラッカー
final class ReviewPromptTracker {
    private enum Keys {
        static let positiveActionCount = "reviewPrompt.positiveActionCount"
        static let lastRequestedVersion = "reviewPrompt.lastRequestedVersion"
        static let lastRequestedDate = "reviewPrompt.lastRequestedDate"
    }

    private let userDefaults: UserDefaults
    private let minimumActionCount: Int
    private let cooldownDays: Int

    init(
        userDefaults: UserDefaults = .standard,
        minimumActionCount: Int = 2,
        cooldownDays: Int = 90
    ) {
        self.userDefaults = userDefaults
        self.minimumActionCount = minimumActionCount
        self.cooldownDays = cooldownDays
    }

    /// アバター保存・書き出し等のポジティブな体験を記録し、レビュー依頼を表示すべきかを返す
    func recordPositiveActionAndShouldRequestReview(
        currentVersion: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0",
        now: Date = Date()
    ) -> Bool {
        let count = userDefaults.integer(forKey: Keys.positiveActionCount) + 1
        userDefaults.set(count, forKey: Keys.positiveActionCount)

        guard count >= minimumActionCount else {
            return false
        }

        if let lastVersion = userDefaults.string(forKey: Keys.lastRequestedVersion),
           lastVersion == currentVersion {
            return false
        }

        if let lastDate = userDefaults.object(forKey: Keys.lastRequestedDate) as? Date {
            let elapsedDays = Calendar.current.dateComponents([.day], from: lastDate, to: now).day ?? 0
            if elapsedDays < cooldownDays {
                return false
            }
        }

        userDefaults.set(currentVersion, forKey: Keys.lastRequestedVersion)
        userDefaults.set(now, forKey: Keys.lastRequestedDate)
        AppLogger.ui.info("レビュー依頼（requestReview）をトリガーしました (version: \(currentVersion, privacy: .public), count: \(count))")
        return true
    }
}
