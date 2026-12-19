import Foundation
import SwiftUI
import Testing
@testable import AnimeAvatarMaker

struct StoreAndNewYearPartsTests {

    private func makeIsolatedDefaults() -> UserDefaults {
        let suiteName = "StoreAndNewYearPartsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @Test("StoreService の Pro 状態が AdService の広告非表示と背景アンロックへ同期されること")
    @MainActor
    func proUnlockSyncsToAdService() {
        let storeDefaults = makeIsolatedDefaults()
        let adDefaults = makeIsolatedDefaults()
        let store = StoreService(defaults: storeDefaults, startListening: false)
        let adService = AdService(defaults: adDefaults, simulatePresentation: true)
        let appState = AppState(adService: adService, storeService: store)

        #expect(store.isProUnlocked == false)
        #expect(adService.isProAdFree == false)

        store.setProUnlockedForTesting(true)
        adService.applyProUnlock(store.isProUnlocked)

        #expect(appState.storeService.isProUnlocked == true)
        #expect(adService.isProAdFree == true)
        #expect(adService.unlockedRewardedBackgrounds == true)
    }

    @Test("新年・お正月向け新パーツがレンダリングおよび Codable 保存できること")
    @MainActor
    func newYearPartsRenderAndEncode() throws {
        var config = AvatarConfig.default
        config.hairStyle = .himeCut
        config.accessoryStyle = .newYearHairpin
        config.outfitStyle = .kimono
        config.backgroundStyle = .newYearSunrise

        #expect(BackgroundStyle.newYearSunrise.isRewarded == true)

        let exportService = PhotoExportService()
        let img1 = try exportService.renderImage(
            from: AvatarCanvasView(config: config, showWatermark: true),
            size: CGSize(width: 512, height: 512)
        )
        #expect(Int(img1.size.width * img1.scale) == 512)

        config.hairStyle = .sideBun
        config.accessoryStyle = .festiveCrown
        let img2 = try exportService.renderImage(
            from: AvatarCanvasView(config: config, showWatermark: false),
            size: CGSize(width: 512, height: 512)
        )
        #expect(Int(img2.size.width * img2.scale) == 512)

        let encoded = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(AvatarConfig.self, from: encoded)
        #expect(decoded == config)
    }
}
