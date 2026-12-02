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
}
