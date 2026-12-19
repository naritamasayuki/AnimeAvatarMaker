import Combine
import Foundation
import GoogleMobileAds
import UIKit

/// 広告のみの収益化を管理するサービス（GoogleMobileAds SDK v13 対応）
@MainActor
final class AdService: NSObject, ObservableObject, FullScreenContentDelegate {
    #if DEBUG
    /// バナー広告ユニットID（DEBUG時はGoogle公式テストIDを使用）
    static let bannerUnitID = "ca-app-pub-3940256099942544/2934735716"
    /// リワード広告ユニットID（DEBUG時はGoogle公式テストIDを使用）
    static let rewardedUnitID = "ca-app-pub-3940256099942544/1712485313"
    #else
    /// バナー広告ユニットID（本番: AniMe_Banner）
    static let bannerUnitID = "ca-app-pub-4261439423960578/8422019028"
    /// リワード広告ユニットID（本番: AniMe_Rewarded）
    static let rewardedUnitID = "ca-app-pub-4261439423960578/2172305440"
    #endif

    /// 既存テスト互換用エイリアス
    static let testBannerUnitID = bannerUnitID
    static let testRewardedUnitID = rewardedUnitID

    /// SDK 初期化完了通知用の共有通知名
    static let sdkInitializedNotification = Notification.Name("AdServiceSDKInitialized")
    private(set) static var isSDKInitialized = false

    static func markSDKInitialized() {
        isSDKInitialized = true
        NotificationCenter.default.post(name: sdkInitializedNotification, object: nil)
    }

    @Published private(set) var unlockedRewardedBackgrounds: Bool
    @Published private(set) var isProAdFree: Bool = false
    @Published private(set) var isShowingRewardedAd = false
    @Published var lastAdMessage: String?

    private let defaults: UserDefaults
    private let simulatePresentation: Bool
    private let unlockedKey = "anime_avatar_rewarded_bg_unlocked_date"
    private var rewardedAd: RewardedAd?
    private var presentationContinuation: CheckedContinuation<Void, Never>?

    init(defaults: UserDefaults = .standard, simulatePresentation: Bool = false) {
        self.defaults = defaults
        self.simulatePresentation = simulatePresentation
        self.unlockedRewardedBackgrounds = Self.isUnlockedToday(defaults: defaults, key: unlockedKey)
        super.init()

        if !simulatePresentation {
            Task { @MainActor in
                await self.preloadRewardedAd()
            }
        }
    }

    /// リワード広告を事前読み込みする
    func preloadRewardedAd() async {
        guard !simulatePresentation else { return }
        do {
            let ad = try await RewardedAd.load(with: Self.rewardedUnitID, request: Request())
            ad.fullScreenContentDelegate = self
            rewardedAd = ad
            AppLogger.ads.info("リワード広告の事前読み込みに成功しました")
        } catch {
            AppLogger.ads.warning("リワード広告の事前読み込みに失敗: \(error.localizedDescription)")
        }
    }

    /// スペシャル背景アンロック用のリワード広告を再生する
    func watchRewardedAdToUnlockBackgrounds() async {
        guard !isShowingRewardedAd else { return }
        isShowingRewardedAd = true
        defer { isShowingRewardedAd = false }

        AppLogger.ads.info("リワード広告再生開始: unitID=\(Self.rewardedUnitID)")

        if simulatePresentation {
            try? await Task.sleep(for: .milliseconds(100))
            grantBackgroundUnlock()
            return
        }

        if rewardedAd == nil {
            await preloadRewardedAd()
        }

        if let ad = rewardedAd, let rootVC = Self.topViewController() {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                self.presentationContinuation = continuation
                ad.present(from: rootVC) { [weak self] in
                    Task { @MainActor in
                        self?.grantBackgroundUnlock()
                    }
                }
            }
            self.rewardedAd = nil
            await preloadRewardedAd()
        } else {
            // 広告ロード不可（オフライン等）のフォールバック
            try? await Task.sleep(for: .seconds(1.0))
            grantBackgroundUnlock()
        }
    }

    // MARK: - FullScreenContentDelegate

    nonisolated func adDidDismissFullScreenContent(_ ad: any FullScreenPresentingAd) {
        Task { @MainActor in
            self.presentationContinuation?.resume()
            self.presentationContinuation = nil
        }
    }

    nonisolated func ad(_ ad: any FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: any Error) {
        AppLogger.ads.error("リワード広告の表示に失敗: \(error.localizedDescription)")
        Task { @MainActor in
            self.presentationContinuation?.resume()
            self.presentationContinuation = nil
        }
    }

    private func grantBackgroundUnlock() {
        unlockedRewardedBackgrounds = true
        defaults.set(Self.todayString(), forKey: unlockedKey)
        lastAdMessage = String(localized: "ads.rewarded.unlockedSuccess")
        AppLogger.ads.info("リワード報酬付与・スペシャル背景アンロック")
    }

    /// Pro 買い切り購入による広告非表示・全背景アンロック状態を同期する
    func applyProUnlock(_ unlocked: Bool) {
        isProAdFree = unlocked
        if unlocked {
            unlockedRewardedBackgrounds = true
        } else {
            unlockedRewardedBackgrounds = Self.isUnlockedToday(defaults: defaults, key: unlockedKey)
        }
    }

    /// テスト用リセット
    func resetUnlockForTesting() {
        unlockedRewardedBackgrounds = false
        defaults.removeObject(forKey: unlockedKey)
    }

    private static func topViewController() -> UIViewController? {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = windowScene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            return nil
        }
        var current = root
        while let presented = current.presentedViewController {
            current = presented
        }
        return current
    }

    private static func isUnlockedToday(defaults: UserDefaults, key: String) -> Bool {
        guard let savedDate = defaults.string(forKey: key) else { return false }
        return savedDate == todayString()
    }

    private static func todayString() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter.string(from: Date())
    }
}
