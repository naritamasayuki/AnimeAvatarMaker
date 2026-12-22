import Testing
import UIKit
@testable import AnimeAvatarMaker

struct FaceAnalysisServiceTests {

    @Test("丸顔・大きな目・満面の笑みの特徴が正しくマッピングされること")
    func mapRoundHappyFeatures() {
        let features = ExtractedFaceFeatures(
            faceCount: 1,
            faceAspectRatio: 1.02,
            jawSharpness: 0.40,
            eyeOpenness: 0.48,
            eyeSlant: 0.01,
            eyebrowSlope: -0.08,
            smileScore: 0.80,
            mouthWidthRatio: 0.48,
            skinRGB: (0.99, 0.90, 0.86),
            hairRGB: (0.15, 0.16, 0.20),
            hasLongHairHint: false
        )

        let config = FaceAnalysisService.mapFeaturesToConfig(features)

        #expect(config.faceShape == .round)
        #expect(config.eyeStyle == .sparkle)
        #expect(config.eyebrowStyle == .gentle)
        #expect(config.mouthStyle == .grin)
        #expect(config.hasBlush == true)
        #expect(config.skinTone == .fair)
        #expect(config.hairColor == .black)
        #expect(config.hairStyle == .naturalShort)
    }

    @Test("シャープな輪郭・クールな目・ロングヘアヒントが正しくマッピングされること")
    func mapSharpCoolLongHairFeatures() {
        let features = ExtractedFaceFeatures(
            faceCount: 1,
            faceAspectRatio: 1.22,
            jawSharpness: 0.78,
            eyeOpenness: 0.30,
            eyeSlant: 0.12,
            eyebrowSlope: 0.12,
            smileScore: 0.30,
            mouthWidthRatio: 0.40,
            skinRGB: (0.84, 0.64, 0.50),
            hairRGB: (0.56, 0.34, 0.22),
            hasLongHairHint: true
        )

        let config = FaceAnalysisService.mapFeaturesToConfig(features)

        #expect(config.faceShape == .sharp)
        #expect(config.eyeStyle == .cat)
        #expect(config.eyebrowStyle == .sharp)
        #expect(config.mouthStyle == .calm)
        #expect(config.hasBlush == false)
        #expect(config.skinTone == .tan)
        #expect(config.hairColor == .chestnut)
        #expect(config.hairStyle == .longStraight)
    }

    @Test("顔が写っていない画像では noFaceDetected エラーが返ること")
    func analyzeBlankImageThrowsNoFaceDetected() async {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200))
        let blankImage = renderer.image { ctx in
            UIColor.systemBlue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
        }

        let service = FaceAnalysisService()
        await #expect(throws: FaceAnalysisError.noFaceDetected) {
            _ = try await service.analyze(image: blankImage)
        }
    }

    @Test("逆光・暗所でも肌色と茶髪が黒潰れせず適切に補正されること")
    func backlitDarkPhotoRestoresSkinAndHairTone() {
        // 通常光ではナチュラル肌・チェスナット茶髪だが、逆光で約55%の暗さに落ちたケース
        let features = ExtractedFaceFeatures(
            faceCount: 1,
            faceAspectRatio: 1.15,
            jawSharpness: 0.50,
            eyeOpenness: 0.38,
            eyeSlant: 0.0,
            eyebrowSlope: 0.0,
            smileScore: 0.55,
            mouthWidthRatio: 0.42,
            skinRGB: (0.54, 0.47, 0.42),
            hairRGB: (0.31, 0.19, 0.12),
            hasLongHairHint: false
        )

        let config = FaceAnalysisService.mapFeaturesToConfig(features)

        // 暗所補正により小麦色(.tan)や黒髪(.black)への誤判定を防げること
        #expect(config.skinTone != .tan)
        #expect(config.hairColor == .chestnut)
    }

    @Test("白飛び環境でもRGB値が0から1の範囲に安全に収まること")
    func overexposedPhotoStaysInValidRange() {
        let normalized = FaceAnalysisService.normalizeLighting(
            skinRGB: (0.99, 0.98, 0.97),
            hairRGB: (0.35, 0.25, 0.20)
        )

        #expect(normalized.skin != nil)
        #expect(normalized.hair != nil)
        if let skin = normalized.skin, let hair = normalized.hair {
            #expect(skin.r < 0.99 && skin.r >= 0.0)
            #expect(hair.r < 0.35 && hair.r >= 0.0)
        }
    }

    @Test("瞳色・服装色・前髪なしセンターパート・太眉・開口・メガネが高精度にマッピングされること")
    func highPrecisionFeaturesMapping() {
        let features = ExtractedFaceFeatures(
            faceCount: 1,
            faceAspectRatio: 1.18,
            jawSharpness: 0.45,
            eyeOpenness: 0.44,
            eyeSlant: 0.0,
            eyebrowSlope: 0.0,
            eyebrowThickness: 0.20,
            smileScore: 0.50,
            mouthWidthRatio: 0.40,
            mouthOpenness: 0.45,
            skinRGB: (0.94, 0.80, 0.72),
            hairRGB: (0.29, 0.20, 0.16),
            eyeRGB: (0.22, 0.48, 0.85),
            outfitRGB: (0.94, 0.44, 0.44),
            hasLongHairHint: false,
            hasMediumHairHint: false,
            hasBangsHint: false,
            glassesHint: .roundGlasses
        )

        let config = FaceAnalysisService.mapFeaturesToConfig(features)
        #expect(config.eyeColor == .blue)
        #expect(config.outfitColor == .coral)
        #expect(config.hairStyle == .centerPart)
        #expect(config.eyebrowStyle == .bold)
        #expect(config.mouthStyle == .surprised)
        #expect(config.accessoryStyle == .roundGlasses)
    }

    @Test("ミディアムヘア・前髪あり＋サングラスが適切にマッピングされること")
    func mediumBobAndSunglassesMapping() {
        let features = ExtractedFaceFeatures(
            faceCount: 1,
            faceAspectRatio: 1.12,
            jawSharpness: 0.40,
            eyeOpenness: 0.35,
            eyeSlant: 0.0,
            eyebrowSlope: 0.0,
            smileScore: 0.52,
            mouthWidthRatio: 0.42,
            skinRGB: (0.95, 0.82, 0.75),
            hairRGB: (0.14, 0.15, 0.19),
            hasLongHairHint: false,
            hasMediumHairHint: true,
            hasBangsHint: true,
            glassesHint: .sunglasses
        )

        let config = FaceAnalysisService.mapFeaturesToConfig(features)
        #expect(config.hairStyle == .bob)
        #expect(config.accessoryStyle == .sunglasses)
    }
}
