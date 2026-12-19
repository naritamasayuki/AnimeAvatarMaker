import Combine
import Foundation
import StoreKit

/// StoreKit 2 を用いた「広告非表示＋限定背景一括アンロック」買い切りプラン管理サービス
@MainActor
final class StoreService: ObservableObject {
    static let proProductID = "com.antigravity.AnimeAvatarMaker.pro_unlock"
    private static let unlockedCacheKey = "anime_avatar_pro_unlocked"

    @Published private(set) var isProUnlocked: Bool
    @Published private(set) var proProduct: Product?
    @Published private(set) var isPurchasing = false
    @Published var statusMessage: String?

    private let defaults: UserDefaults
    private var transactionListenerTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard, startListening: Bool = true) {
        self.defaults = defaults
        self.isProUnlocked = defaults.bool(forKey: Self.unlockedCacheKey)

        if startListening {
            transactionListenerTask = listenForTransactions()
            Task {
                await refreshEntitlements()
                await loadProducts()
            }
        }
    }

    deinit {
        transactionListenerTask?.cancel()
    }

    /// App Store から商品情報を読み込む
    func loadProducts() async {
        do {
            let products = try await Product.products(for: [Self.proProductID])
            proProduct = products.first
            if proProduct != nil {
                AppLogger.store.info("StoreKit 商品情報を取得しました: \(Self.proProductID, privacy: .public)")
            } else {
                AppLogger.store.warning("StoreKit 商品が見つかりません: \(Self.proProductID, privacy: .public)")
            }
        } catch {
            AppLogger.store.error("StoreKit 商品読み込みエラー: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 買い切りプランを購入する
    func purchaseProUnlock() async {
        guard !isPurchasing else { return }
        isPurchasing = true
        defer { isPurchasing = false }

        if proProduct == nil {
            await loadProducts()
        }
        guard let product = proProduct else {
            statusMessage = String(localized: "store.error.productUnavailable")
            return
        }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                setProUnlocked(true)
                statusMessage = String(localized: "store.purchase.success")
                AppLogger.store.info("Pro プランの購入が完了しました")
            case .userCancelled:
                AppLogger.store.info("ユーザーにより購入がキャンセルされました")
            case .pending:
                statusMessage = String(localized: "store.purchase.pending")
                AppLogger.store.info("購入が承認待ち（Ask to Buy等）になりました")
            @unknown default:
                break
            }
        } catch {
            AppLogger.store.error("購入処理エラー: \(error.localizedDescription, privacy: .public)")
            statusMessage = String(localized: "store.error.purchaseFailed")
        }
    }

    /// 過去の購入を復元する
    func restorePurchases() async {
        guard !isPurchasing else { return }
        isPurchasing = true
        defer { isPurchasing = false }

        do {
            try await AppStore.sync()
            await refreshEntitlements()
            statusMessage = isProUnlocked
                ? String(localized: "store.restore.success")
                : String(localized: "store.restore.notFound")
        } catch {
            AppLogger.store.error("購入復元エラー: \(error.localizedDescription, privacy: .public)")
            statusMessage = String(localized: "store.error.restoreFailed")
        }
    }

    /// 現在の購入権利状態を再検証する
    func refreshEntitlements() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if let transaction = try? checkVerified(result),
               transaction.productID == Self.proProductID,
               transaction.revocationDate == nil {
                unlocked = true
                break
            }
        }
        setProUnlocked(unlocked)
    }

    /// テスト用ヘルパー
    func setProUnlockedForTesting(_ unlocked: Bool) {
        setProUnlocked(unlocked)
    }

    private func setProUnlocked(_ unlocked: Bool) {
        isProUnlocked = unlocked
        defaults.set(unlocked, forKey: Self.unlockedCacheKey)
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if let transaction = try? self.checkVerified(result),
                   transaction.productID == Self.proProductID {
                    await transaction.finish()
                    self.setProUnlocked(transaction.revocationDate == nil)
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let safe):
            return safe
        }
    }
}
