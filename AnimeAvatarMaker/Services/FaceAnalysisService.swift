import CoreGraphics
import CoreML
import Foundation
import UIKit
import Vision

/// 顔特徴解析中に発生しうるエラー
enum FaceAnalysisError: LocalizedError, Equatable {
    case invalidImage
    case noFaceDetected
    case visionFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return String(localized: "error.faceAnalysis.invalidImage")
        case .noFaceDetected:
            return String(localized: "error.faceAnalysis.noFaceDetected")
        case .visionFailed:
            return String(localized: "error.faceAnalysis.visionFailed")
        }
    }
}

/// 抽出された顔の幾何・色彩特徴量（テスト可能な純粋構造体）
struct ExtractedFaceFeatures: Equatable, Sendable {
    let faceCount: Int
    let faceAspectRatio: Double
    let jawSharpness: Double
    let eyeOpenness: Double
    let eyeSlant: Double
    let eyebrowSlope: Double
    let smileScore: Double
    let mouthWidthRatio: Double
    let skinRGB: (r: Double, g: Double, b: Double)?
    let hairRGB: (r: Double, g: Double, b: Double)?
    let hasLongHairHint: Bool

    static func == (lhs: ExtractedFaceFeatures, rhs: ExtractedFaceFeatures) -> Bool {
        lhs.faceCount == rhs.faceCount &&
        lhs.faceAspectRatio == rhs.faceAspectRatio &&
        lhs.jawSharpness == rhs.jawSharpness &&
        lhs.eyeOpenness == rhs.eyeOpenness &&
        lhs.eyeSlant == rhs.eyeSlant &&
        lhs.eyebrowSlope == rhs.eyebrowSlope &&
        lhs.smileScore == rhs.smileScore &&
        lhs.mouthWidthRatio == rhs.mouthWidthRatio &&
        lhs.hasLongHairHint == rhs.hasLongHairHint
    }
}

/// Apple Vision を用いた完全オンデバイス顔特徴解析サービス
final class FaceAnalysisService: Sendable {

    /// 写真から顔の特徴を解析し、似顔絵アバター構成の提案を返す
    func analyze(image: UIImage) async throws -> FaceAnalysisSummary {
        let normalized = image.normalizedUpOrientation(maxDimension: 1024)
        guard let cgImage = normalized.cgImage else {
            AppLogger.faceAnalysis.error("CGImage の取得に失敗しました")
            throw FaceAnalysisError.invalidImage
        }

        let observations = try await detectFaces(in: cgImage)
        guard !observations.isEmpty else {
            AppLogger.faceAnalysis.info("写真から顔が検出されませんでした")
            throw FaceAnalysisError.noFaceDetected
        }

        // 複数人写っている場合は最も大きく写っている顔を優先する
        let primaryFace = observations.max { lhs, rhs in
            (lhs.boundingBox.width * lhs.boundingBox.height) < (rhs.boundingBox.width * rhs.boundingBox.height)
        }!

        AppLogger.faceAnalysis.info("顔検出成功: 検出数=\(observations.count), 選択領域=\(NSCoder.string(for: primaryFace.boundingBox))")

        let features = extractFeatures(
            from: primaryFace,
            totalCount: observations.count,
            cgImage: cgImage
        )
        let config = Self.mapFeaturesToConfig(features)

        return FaceAnalysisSummary(
            detectedFaceCount: observations.count,
            faceAspectRatio: features.faceAspectRatio,
            estimatedSmileScore: features.smileScore,
            estimatedEyeOpenness: features.eyeOpenness,
            suggestedConfig: config
        )
    }

    // MARK: - Vision 実行

    private func detectFaces(in cgImage: CGImage) async throws -> [VNFaceObservation] {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNDetectFaceLandmarksRequest()
                #if targetEnvironment(simulator)
                if let cpuDevice = MLComputeDevice.allComputeDevices.first(where: {
                    if case .cpu = $0 { return true }
                    return false
                }) {
                    request.setComputeDevice(cpuDevice, for: .main)
                }
                #endif
                let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
                do {
                    try handler.perform([request])
                    let results = request.results ?? []
                    continuation.resume(returning: results)
                } catch {
                    AppLogger.faceAnalysis.error("VNDetectFaceLandmarksRequest 失敗: \(error.localizedDescription)")
                    continuation.resume(throwing: FaceAnalysisError.visionFailed(error.localizedDescription))
                }
            }
        }
    }

    // MARK: - 特徴量抽出

    private func extractFeatures(
        from observation: VNFaceObservation,
        totalCount: Int,
        cgImage: CGImage
    ) -> ExtractedFaceFeatures {
        let bbox = observation.boundingBox
        let imageWidth = Double(cgImage.width)
        let imageHeight = Double(cgImage.height)
        let facePixelWidth = max(1.0, Double(bbox.width) * imageWidth)
        let facePixelHeight = max(1.0, Double(bbox.height) * imageHeight)
        let aspectRatio = facePixelHeight / facePixelWidth

        let landmarks = observation.landmarks

        // 顎のシャープさ推定
        let jawSharpness = computeJawSharpness(landmarks?.faceContour)

        // 目の開き具合と傾き
        let (eyeOpenness, eyeSlant) = computeEyeMetrics(
            leftEye: landmarks?.leftEye,
            rightEye: landmarks?.rightEye
        )

        // 眉の傾き
        let eyebrowSlope = computeEyebrowSlope(
            leftEyebrow: landmarks?.leftEyebrow,
            rightEyebrow: landmarks?.rightEyebrow
        )

        // 口の笑顔度と幅
        let (smileScore, mouthWidthRatio) = computeMouthMetrics(landmarks?.outerLips)

        // 頬エリアの肌色サンプリング（Vision座標は左下原点、CGImageは左上原点）
        let cheekRectNormalized = CGRect(
            x: bbox.minX + bbox.width * 0.25,
            y: bbox.minY + bbox.height * 0.30,
            width: bbox.width * 0.50,
            height: bbox.height * 0.18
        )
        let skinRGB = sampleAverageRGB(in: cgImage, visionNormalizedRect: cheekRectNormalized)

        // 頭髪エリア（顔バウンディングボックスの直上）
        let hairTopY = min(0.98, bbox.maxY + bbox.height * 0.18)
        let hairRectNormalized = CGRect(
            x: bbox.minX + bbox.width * 0.20,
            y: min(0.95, bbox.maxY + bbox.height * 0.02),
            width: bbox.width * 0.60,
            height: max(0.02, hairTopY - min(0.95, bbox.maxY + bbox.height * 0.02))
        )
        let hairRGB = sampleAverageRGB(in: cgImage, visionNormalizedRect: hairRectNormalized)

        // 顔左右下部エリアに髪色が伸びているかでロングヘアを簡易推定
        let sideHairRect = CGRect(
            x: max(0.0, bbox.minX - bbox.width * 0.15),
            y: max(0.0, bbox.minY - bbox.height * 0.15),
            width: bbox.width * 0.18,
            height: bbox.height * 0.40
        )
        let sideRGB = sampleAverageRGB(in: cgImage, visionNormalizedRect: sideHairRect)
        let hasLongHairHint = isColorSimilar(hairRGB, sideRGB, threshold: 0.24)

        return ExtractedFaceFeatures(
            faceCount: totalCount,
            faceAspectRatio: aspectRatio,
            jawSharpness: jawSharpness,
            eyeOpenness: eyeOpenness,
            eyeSlant: eyeSlant,
            eyebrowSlope: eyebrowSlope,
            smileScore: smileScore,
            mouthWidthRatio: mouthWidthRatio,
            skinRGB: skinRGB,
            hairRGB: hairRGB,
            hasLongHairHint: hasLongHairHint
        )
    }

    // MARK: - 幾何計算ヘルパー

    private func computeJawSharpness(_ contour: VNFaceLandmarkRegion2D?) -> Double {
        guard let points = contour?.normalizedPoints, points.count >= 5 else {
            return 0.5
        }
        let midIndex = points.count / 2
        let chinY = points[midIndex].y
        let earLeftY = points.first?.y ?? chinY
        let earRightY = points.last?.y ?? chinY
        let avgEarY = (earLeftY + earRightY) / 2.0
        return max(0.0, min(1.0, Double(avgEarY - chinY) * 1.4))
    }

    private func computeEyeMetrics(
        leftEye: VNFaceLandmarkRegion2D?,
        rightEye: VNFaceLandmarkRegion2D?
    ) -> (openness: Double, slant: Double) {
        let leftMetrics = singleEyeMetrics(leftEye)
        let rightMetrics = singleEyeMetrics(rightEye)
        let avgOpenness = (leftMetrics.openness + rightMetrics.openness) / 2.0
        // 右目は左右反転のため符号調整して平均
        let avgSlant = (leftMetrics.slant - rightMetrics.slant) / 2.0
        return (avgOpenness, avgSlant)
    }

    private func singleEyeMetrics(_ eye: VNFaceLandmarkRegion2D?) -> (openness: Double, slant: Double) {
        guard let points = eye?.normalizedPoints, points.count >= 4 else {
            return (0.35, 0.0)
        }
        let xs = points.map(\.x)
        let ys = points.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else {
            return (0.35, 0.0)
        }
        let width = max(0.001, Double(maxX - minX))
        let height = Double(maxY - minY)
        let openness = height / width

        // 左端と右端の高さ差でツリ目/タレ目を推定
        let leftPoint = points.min(by: { $0.x < $1.x }) ?? points[0]
        let rightPoint = points.max(by: { $0.x < $1.x }) ?? points[0]
        let slant = Double(rightPoint.y - leftPoint.y) / width
        return (openness, slant)
    }

    private func computeEyebrowSlope(
        leftEyebrow: VNFaceLandmarkRegion2D?,
        rightEyebrow: VNFaceLandmarkRegion2D?
    ) -> Double {
        let leftSlope = singleBrowSlope(leftEyebrow)
        let rightSlope = -singleBrowSlope(rightEyebrow)
        return (leftSlope + rightSlope) / 2.0
    }

    private func singleBrowSlope(_ brow: VNFaceLandmarkRegion2D?) -> Double {
        guard let points = brow?.normalizedPoints, points.count >= 2 else { return 0.0 }
        let left = points.min(by: { $0.x < $1.x }) ?? points[0]
        let right = points.max(by: { $0.x < $1.x }) ?? points[0]
        let dx = max(0.001, Double(right.x - left.x))
        return Double(right.y - left.y) / dx
    }

    private func computeMouthMetrics(_ outerLips: VNFaceLandmarkRegion2D?) -> (smileScore: Double, widthRatio: Double) {
        guard let points = outerLips?.normalizedPoints, points.count >= 4 else {
            return (0.5, 0.42)
        }
        let leftCorner = points.min(by: { $0.x < $1.x }) ?? points[0]
        let rightCorner = points.max(by: { $0.x < $1.x }) ?? points[0]
        let avgCornerY = Double(leftCorner.y + rightCorner.y) / 2.0
        let avgCenterY = Double(points.map(\.y).reduce(0, +)) / Double(points.count)
        let width = max(0.001, Double(rightCorner.x - leftCorner.x))
        // 口角が中央より上にあれば笑顔スコアが高い
        let smileScore = max(0.0, min(1.0, 0.5 + (avgCornerY - avgCenterY) * 8.0))
        return (smileScore, width)
    }

    // MARK: - 色サンプリング

    private func sampleAverageRGB(
        in cgImage: CGImage,
        visionNormalizedRect: CGRect
    ) -> (r: Double, g: Double, b: Double)? {
        let width = Double(cgImage.width)
        let height = Double(cgImage.height)

        // Vision (左下原点) -> CGImage (左上原点)
        let x = max(0, Int(visionNormalizedRect.minX * width))
        let y = max(0, Int((1.0 - visionNormalizedRect.maxY) * height))
        let w = max(1, min(cgImage.width - x, Int(visionNormalizedRect.width * width)))
        let h = max(1, min(cgImage.height - y, Int(visionNormalizedRect.height * height)))

        let cropRect = CGRect(x: x, y: y, width: w, height: h)
        guard let cropped = cgImage.cropping(to: cropRect) else { return nil }

        // 1x1 ピクセルに縮小して平均色を得る
        var pixel = [UInt8](repeating: 0, count: 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.interpolationQuality = .medium
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: 1, height: 1))

        return (
            r: Double(pixel[0]) / 255.0,
            g: Double(pixel[1]) / 255.0,
            b: Double(pixel[2]) / 255.0
        )
    }

    private func isColorSimilar(
        _ lhs: (r: Double, g: Double, b: Double)?,
        _ rhs: (r: Double, g: Double, b: Double)?,
        threshold: Double
    ) -> Bool {
        guard let lhs, let rhs else { return false }
        let dist = sqrt(
            pow(lhs.r - rhs.r, 2) +
            pow(lhs.g - rhs.g, 2) +
            pow(lhs.b - rhs.b, 2)
        )
        return dist < threshold
    }

    // MARK: - 特徴量 -> AvatarConfig マッピング（ユニットテスト対象）

    static func mapFeaturesToConfig(_ features: ExtractedFaceFeatures) -> AvatarConfig {
        var config = AvatarConfig.default

        // 1. 輪郭判定
        if features.faceAspectRatio < 1.08 {
            config.faceShape = .round
        } else if features.faceAspectRatio > 1.32 {
            config.faceShape = .long
        } else if features.jawSharpness > 0.68 {
            config.faceShape = .sharp
        } else if features.jawSharpness < 0.35 {
            config.faceShape = .soft
        } else {
            config.faceShape = .oval
        }

        // 2. 目の形判定
        if features.eyeOpenness > 0.42 {
            config.eyeStyle = features.smileScore > 0.65 ? .sparkle : .bright
        } else if features.eyeSlant > 0.08 {
            config.eyeStyle = .cat
        } else if features.eyeSlant < -0.05 {
            config.eyeStyle = .gentle
        } else {
            config.eyeStyle = .cool
        }

        // 3. 眉の形判定
        if features.eyebrowSlope > 0.08 {
            config.eyebrowStyle = .sharp
        } else if features.eyebrowSlope < -0.05 {
            config.eyebrowStyle = .gentle
        } else {
            config.eyebrowStyle = .natural
        }

        // 4. 口の形判定
        if features.smileScore > 0.68 {
            config.mouthStyle = .grin
            config.hasBlush = true
        } else if features.smileScore > 0.48 {
            config.mouthStyle = .smile
            config.hasBlush = true
        } else if features.mouthWidthRatio < 0.32 {
            config.mouthStyle = .pout
            config.hasBlush = false
        } else {
            config.mouthStyle = .calm
            config.hasBlush = false
        }

        // 5 & 6. 照明条件（逆光・暗所・白飛び）を考慮した肌色・髪色マッチング
        let normalizedColors = normalizeLighting(skinRGB: features.skinRGB, hairRGB: features.hairRGB)

        if let skinRGB = normalizedColors.skin {
            config.skinTone = SkinTone.allCases.min { lhs, rhs in
                colorDistance(skinRGB, lhs.rgbTuple) < colorDistance(skinRGB, rhs.rgbTuple)
            } ?? .natural
        }

        if let hairRGB = normalizedColors.hair {
            config.hairColor = HairColor.allCases.min { lhs, rhs in
                colorDistance(hairRGB, lhs.rgbTuple) < colorDistance(hairRGB, rhs.rgbTuple)
            } ?? .darkBrown
        }

        // 7. 髪型ヒント（ロング / ショート）
        if features.hasLongHairHint {
            config.hairStyle = config.faceShape == .round ? .wavyMedium : .longStraight
        } else {
            config.hairStyle = features.jawSharpness > 0.6 ? .wolf : .naturalShort
        }

        return config
    }

    /// 逆光・暗所・露出オーバー環境での肌色・髪色の輝度補正を行う
    /// - Note: 頬エリアの肌色輝度を基準に露出係数を推定し、通常光範囲（0.58...0.96）では無補正とする
    static func normalizeLighting(
        skinRGB: (r: Double, g: Double, b: Double)?,
        hairRGB: (r: Double, g: Double, b: Double)?
    ) -> (skin: (r: Double, g: Double, b: Double)?, hair: (r: Double, g: Double, b: Double)?) {
        guard let skin = skinRGB else {
            return (skinRGB, hairRGB)
        }

        let skinLuminance = 0.299 * skin.r + 0.587 * skin.g + 0.114 * skin.b
        let rawGain: Double
        if skinLuminance < 0.58 {
            // 暗所・逆光: 肌色輝度をナチュラル基準(0.85)へ最大1.85倍までゲイン補正
            rawGain = min(1.85, max(1.0, 0.85 / max(0.12, skinLuminance)))
        } else if skinLuminance > 0.96 {
            // 強い順光・白飛び: わずかに減衰
            rawGain = 0.92
        } else {
            return (skinRGB, hairRGB)
        }

        let adjustedSkin = scaleRGB(skin, gain: rawGain)
        let adjustedHair = hairRGB.map { scaleRGB($0, gain: rawGain) }
        return (adjustedSkin, adjustedHair)
    }

    private static func scaleRGB(
        _ rgb: (r: Double, g: Double, b: Double),
        gain: Double
    ) -> (r: Double, g: Double, b: Double) {
        (
            r: min(1.0, max(0.0, rgb.r * gain)),
            g: min(1.0, max(0.0, rgb.g * gain)),
            b: min(1.0, max(0.0, rgb.b * gain))
        )
    }

    private static func colorDistance(
        _ a: (r: Double, g: Double, b: Double),
        _ b: (r: Double, g: Double, b: Double)
    ) -> Double {
        sqrt(pow(a.r - b.r, 2) + pow(a.g - b.g, 2) + pow(a.b - b.b, 2))
    }
}

// MARK: - UIImage 正規化拡張

private extension UIImage {
    /// Exif 向きを .up に正規化し、解析用に最大辺を指定サイズ以下にリサイズする
    func normalizedUpOrientation(maxDimension: CGFloat) -> UIImage {
        let longestSide = max(size.width, size.height)
        let scaleFactor = longestSide > maxDimension ? (maxDimension / longestSide) : 1.0
        let targetSize = CGSize(
            width: max(1, floor(size.width * scaleFactor)),
            height: max(1, floor(size.height * scaleFactor))
        )

        if imageOrientation == .up && scaleFactor == 1.0 {
            return self
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
