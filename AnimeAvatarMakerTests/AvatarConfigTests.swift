import Foundation
import Testing
@testable import AnimeAvatarMaker

struct AvatarConfigTests {

    @Test("AvatarConfig の JSON エンコード・デコードが一致すること")
    func codableRoundTrip() throws {
        let original = AvatarConfig(
            faceShape: .sharp,
            skinTone: .warm,
            eyeStyle: .cat,
            eyeColor: .emerald,
            eyebrowStyle: .sharp,
            noseStyle: .slash,
            mouthStyle: .cat,
            hairStyle: .twinTails,
            hairColor: .sakuraPink,
            accessoryStyle: .roundGlasses,
            outfitStyle: .blazer,
            outfitColor: .charcoal,
            backgroundStyle: .starryNight,
            hasBlush: true
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AvatarConfig.self, from: data)
        #expect(decoded == original)
    }

    @Test("表情プリセット適用時に髪型や服装が維持されること")
    func expressionPresetPreservesIdentity() {
        var config = AvatarConfig.default
        config.hairStyle = .ponytail
        config.hairColor = .lavender
        config.outfitStyle = .blazer

        ExpressionPreset.wink.apply(to: &config)

        #expect(config.eyeStyle == .wink)
        #expect(config.mouthStyle == .smile)
        #expect(config.hairStyle == .ponytail)
        #expect(config.hairColor == .lavender)
        #expect(config.outfitStyle == .blazer)
    }

    @Test("未解放時のランダム生成でリワード背景が選ばれないこと")
    func randomExcludesRewardedBackgroundsWhenLocked() {
        for _ in 0..<40 {
            let config = AvatarConfig.random(includeRewardedBackgrounds: false)
            #expect(config.backgroundStyle.isRewarded == false)
        }
    }

    @Test("v1.1追加パーツ(ねこみみ・着物風)のCodable往復とSNSシェアカード画像生成が成功すること")
    @MainActor
    func v11PartsAndShareCardRender() throws {
        var config = AvatarConfig.default
        config.accessoryStyle = .catEars
        config.outfitStyle = .kimono

        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(AvatarConfig.self, from: data)
        #expect(decoded.accessoryStyle == .catEars)
        #expect(decoded.outfitStyle == .kimono)

        let exporter = PhotoExportService()
        let cardImage = try exporter.renderImage(
            from: AvatarShareCardView(config: config, title: "Test"),
            size: CGSize(width: 1080, height: 1350)
        )
        #expect(Int(cardImage.size.width) == 1080)
        #expect(Int(cardImage.size.height) == 1350)
    }
}
