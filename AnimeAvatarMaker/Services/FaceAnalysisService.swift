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

/// オンデバイス画像解析によるメガネ／サングラス推定ヒント
enum GlassesHint: String, Equatable, Sendable {
    case none
    case roundGlasses
    case squareGlasses
    case sunglasses
}

/// 抽出された顔の幾何・色彩特徴量（テスト可能な純粋構造体）
struct ExtractedFaceFeatures: Equatable, Sendable {
    let faceCount: Int
    let faceAspectRatio: Double
    let jawSharpness: Double
    let eyeOpenness: Double
    let eyeSlant: Double
    let eyebrowSlope: Double
    let eyebrowThickness: Double
    let smileScore: Double
    let mouthWidthRatio: Double
    let mouthOpenness: Double
    let skinRGB: (r: Double, g: Double, b: Double)?
    let hairRGB: (r: Double, g: Double, b: Double)?
    let eyeRGB: (r: Double, g: Double, b: Double)?
    let outfitRGB: (r: Double, g: Double, b: Double)?
    let hasLongHairHint: Bool
    let hasMediumHairHint: Bool
    let hasBangsHint: Bool
    let glassesHint: GlassesHint

    init(
        faceCount: Int,
        faceAspectRatio: Double,
        jawSharpness: Double,
        eyeOpenness: Double,
        eyeSlant: Double,
        eyebrowSlope: Double,
        eyebrowThickness: Double = 0.08,
        smileScore: Double,
        mouthWidthRatio: Double,
        mouthOpenness: Double = 0.08,
        skinRGB: (r: Double, g: Double, b: Double)?,
        hairRGB: (r: Double, g: Double, b: Double)?,
        eyeRGB: (r: Double, g: Double, b: Double)? = nil,
        outfitRGB: (r: Double, g: Double, b: Double)? = nil,
        hasLongHairHint: Bool,
        hasMediumHairHint: Bool = false,
        hasBangsHint: Bool = true,
        glassesHint: GlassesHint = .none
    ) {
        self.faceCount = faceCount
        self.faceAspectRatio = faceAspectRatio
        self.jawSharpness = jawSharpness
        self.eyeOpenness = eyeOpenness
        self.eyeSlant = eyeSlant
        self.eyebrowSlope = eyebrowSlope
        self.eyebrowThickness = eyebrowThickness
        self.smileScore = smileScore
        self.mouthWidthRatio = mouthWidthRatio
        self.mouthOpenness = mouthOpenness
        self.skinRGB = skinRGB
        self.hairRGB = hairRGB
        self.eyeRGB = eyeRGB
        self.outfitRGB = outfitRGB
        self.hasLongHairHint = hasLongHairHint
        self.hasMediumHairHint = hasMediumHairHint
        self.hasBangsHint = hasBangsHint
        self.glassesHint = glassesHint
    }

    static func == (lhs: ExtractedFaceFeatures, rhs: ExtractedFaceFeatures) -> Bool {
        lhs.faceCount == rhs.faceCount &&
        lhs.faceAspectRatio == rhs.faceAspectRatio &&
        lhs.jawSharpness == rhs.jawSharpness &&
        lhs.eyeOpenness == rhs.eyeOpenness &&
        lhs.eyeSlant == rhs.eyeSlant &&
        lhs.eyebrowSlope == rhs.eyebrowSlope &&
        lhs.eyebrowThickness == rhs.eyebrowThickness &&
        lhs.smileScore == rhs.smileScore &&
        lhs.mouthWidthRatio == rhs.mouthWidthRatio &&
        lhs.mouthOpenness == rhs.mouthOpenness &&
        lhs.hasLongHairHint == rhs.hasLongHairHint &&
        lhs.hasMediumHairHint == rhs.hasMediumHairHint &&
        lhs.hasBangsHint == rhs.hasBangsHint &&
        lhs.glassesHint == rhs.glassesHint
    }
}

/// Apple Vision を用いた完全オンデバイス・高精度顔特徴解析サービス
final class FaceAnalysisService: Sendable {

    /// 写真から顔の特徴を解析し、似顔絵アバター構成の提案を返す
    func analyze(image: UIImage) async throws -> FaceAnalysisSummary {
        let normalized = image.normalizedUpOrientation(maxDimension: 1280)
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
                request.revision = VNDetectFaceLandmarksRequestRevision3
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

    // MARK: - 特徴量抽出（傾き補正・多領域ロバストサンプリング）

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

        // 顔の傾き（Roll 角）を取得し、ランドマーク座標を水平に補正する
        let rollAngle = observation.roll?.doubleValue ?? 0.0
        let landmarks = observation.landmarks

        // 顎のシャープさ推定
        let jawSharpness = computeJawSharpness(landmarks?.faceContour, rollAngle: rollAngle)

        // 目の開き具合と傾き（Roll 補正済み）
        let (eyeOpenness, eyeSlant) = computeEyeMetrics(
            leftEye: landmarks?.leftEye,
            rightEye: landmarks?.rightEye,
            rollAngle: rollAngle
        )

        // 眉の傾きと太さ（Roll 補正済み）
        let (eyebrowSlope, eyebrowThickness) = computeEyebrowMetrics(
            leftEyebrow: landmarks?.leftEyebrow,
            rightEyebrow: landmarks?.rightEyebrow,
            rollAngle: rollAngle
        )

        // 口の笑顔度・幅・開口度（Roll 補正済み）
        let (smileScore, mouthWidthRatio, mouthOpenness) = computeMouthMetrics(
            outerLips: landmarks?.outerLips,
            innerLips: landmarks?.innerLips,
            rollAngle: rollAngle
        )

        // 1. 背景色候補を四隅からサンプリング（髪色サンプリング時の背景混入を防ぐ）
        let backgroundColor = estimateBackgroundColor(in: cgImage)

        // 2. 左右の頬から純粋な肌色をロバスト中央値でサンプリング（影・白飛び除外）
        let leftCheekRect = CGRect(
            x: bbox.minX + bbox.width * 0.16,
            y: bbox.minY + bbox.height * 0.28,
            width: bbox.width * 0.22,
            height: bbox.height * 0.16
        )
        let rightCheekRect = CGRect(
            x: bbox.minX + bbox.width * 0.62,
            y: bbox.minY + bbox.height * 0.28,
            width: bbox.width * 0.22,
            height: bbox.height * 0.16
        )
        let leftSkin = sampleRobustRGB(in: cgImage, visionNormalizedRect: leftCheekRect, excludeColor: nil, excludeThreshold: 0)
        let rightSkin = sampleRobustRGB(in: cgImage, visionNormalizedRect: rightCheekRect, excludeColor: nil, excludeThreshold: 0)
        let skinRGB = averageOptionalRGB(leftSkin, rightSkin)

        // 3. 頭頂部・左右こめかみの3箇所から背景色と肌色を自動除外して本物の髪色を取得
        let crownRect = CGRect(
            x: bbox.minX + bbox.width * 0.22,
            y: min(0.95, bbox.maxY + bbox.height * 0.04),
            width: bbox.width * 0.56,
            height: max(0.02, min(0.98, bbox.maxY + bbox.height * 0.22) - min(0.95, bbox.maxY + bbox.height * 0.04))
        )
        let leftTempleRect = CGRect(
            x: max(0.0, bbox.minX - bbox.width * 0.06),
            y: bbox.minY + bbox.height * 0.62,
            width: bbox.width * 0.18,
            height: bbox.height * 0.28
        )
        let rightTempleRect = CGRect(
            x: min(0.96, bbox.maxX - bbox.width * 0.12),
            y: bbox.minY + bbox.height * 0.62,
            width: bbox.width * 0.18,
            height: bbox.height * 0.28
        )
        let crownHair = sampleRobustRGB(in: cgImage, visionNormalizedRect: crownRect, excludeColor: backgroundColor, excludeThreshold: 0.18)
            ?? sampleRobustRGB(in: cgImage, visionNormalizedRect: crownRect, excludeColor: nil, excludeThreshold: 0)
        let leftHair = sampleRobustRGB(in: cgImage, visionNormalizedRect: leftTempleRect, excludeColor: skinRGB, excludeThreshold: 0.16)
        let rightHair = sampleRobustRGB(in: cgImage, visionNormalizedRect: rightTempleRect, excludeColor: skinRGB, excludeThreshold: 0.16)
        let hairRGB = averageOptionalRGB(crownHair, averageOptionalRGB(leftHair, rightHair))

        // 4. 瞳（虹彩）カラーのサンプリング
        let eyeRGB = sampleEyeColor(
            leftEye: landmarks?.leftEye,
            rightEye: landmarks?.rightEye,
            leftPupil: landmarks?.leftPupil,
            rightPupil: landmarks?.rightPupil,
            bbox: bbox,
            cgImage: cgImage
        )

        // 5. 服装カラーのサンプリング（顔直下の肩・胸元エリア）
        let outfitRect = CGRect(
            x: bbox.minX + bbox.width * 0.12,
            y: max(0.01, bbox.minY - bbox.height * 0.55),
            width: bbox.width * 0.76,
            height: min(0.35, bbox.height * 0.34)
        )
        let outfitRGB = outfitRect.height > 0.02
            ? sampleRobustRGB(in: cgImage, visionNormalizedRect: outfitRect, excludeColor: skinRGB, excludeThreshold: 0.14)
            : nil

        // 6. 多領域の髪長・前髪密度判定
        let leftLongRect = CGRect(
            x: max(0.0, bbox.minX - bbox.width * 0.16),
            y: max(0.0, bbox.minY - bbox.height * 0.20),
            width: bbox.width * 0.20,
            height: bbox.height * 0.36
        )
        let rightLongRect = CGRect(
            x: min(0.96, bbox.maxX - bbox.width * 0.04),
            y: max(0.0, bbox.minY - bbox.height * 0.20),
            width: bbox.width * 0.20,
            height: bbox.height * 0.36
        )
        let leftLongRGB = sampleRobustRGB(in: cgImage, visionNormalizedRect: leftLongRect, excludeColor: backgroundColor, excludeThreshold: 0.15)
        let rightLongRGB = sampleRobustRGB(in: cgImage, visionNormalizedRect: rightLongRect, excludeColor: backgroundColor, excludeThreshold: 0.15)
        let hasLongHairHint = isColorSimilar(hairRGB, leftLongRGB, threshold: 0.28) || isColorSimilar(hairRGB, rightLongRGB, threshold: 0.28)

        let leftMidRect = CGRect(
            x: max(0.0, bbox.minX - bbox.width * 0.14),
            y: bbox.minY + bbox.height * 0.10,
            width: bbox.width * 0.18,
            height: bbox.height * 0.32
        )
        let rightMidRect = CGRect(
            x: min(0.96, bbox.maxX - bbox.width * 0.04),
            y: bbox.minY + bbox.height * 0.10,
            width: bbox.width * 0.18,
            height: bbox.height * 0.32
        )
        let leftMidRGB = sampleRobustRGB(in: cgImage, visionNormalizedRect: leftMidRect, excludeColor: backgroundColor, excludeThreshold: 0.15)
        let rightMidRGB = sampleRobustRGB(in: cgImage, visionNormalizedRect: rightMidRect, excludeColor: backgroundColor, excludeThreshold: 0.15)
        let hasMediumHairHint = isColorSimilar(hairRGB, leftMidRGB, threshold: 0.28) || isColorSimilar(hairRGB, rightMidRGB, threshold: 0.28)

        // 額（前髪）領域が髪色に近いか肌色に近いかで前髪あり/なしを判定
        let foreheadRect = CGRect(
            x: bbox.minX + bbox.width * 0.26,
            y: bbox.minY + bbox.height * 0.72,
            width: bbox.width * 0.48,
            height: bbox.height * 0.18
        )
        let foreheadRGB = sampleRobustRGB(in: cgImage, visionNormalizedRect: foreheadRect, excludeColor: nil, excludeThreshold: 0)
        let hasBangsHint: Bool
        if let f = foreheadRGB, let h = hairRGB, let s = skinRGB {
            hasBangsHint = Self.colorDistance(f, h) < Self.colorDistance(f, s) * 1.15
        } else {
            hasBangsHint = true
        }

        // 7. メガネ・サングラスの自動推定
        let glassesHint = detectGlassesHint(
            leftEye: landmarks?.leftEye,
            rightEye: landmarks?.rightEye,
            bbox: bbox,
            skinRGB: skinRGB,
            cgImage: cgImage
        )

        return ExtractedFaceFeatures(
            faceCount: totalCount,
            faceAspectRatio: aspectRatio,
            jawSharpness: jawSharpness,
            eyeOpenness: eyeOpenness,
            eyeSlant: eyeSlant,
            eyebrowSlope: eyebrowSlope,
            eyebrowThickness: eyebrowThickness,
            smileScore: smileScore,
            mouthWidthRatio: mouthWidthRatio,
            mouthOpenness: mouthOpenness,
            skinRGB: skinRGB,
            hairRGB: hairRGB,
            eyeRGB: eyeRGB,
            outfitRGB: outfitRGB,
            hasLongHairHint: hasLongHairHint,
            hasMediumHairHint: hasMediumHairHint,
            hasBangsHint: hasBangsHint,
            glassesHint: glassesHint
        )
    }

    // MARK: - 幾何計算ヘルパー（Roll 傾き補正済み）

    private func normalizedPoints(from region: VNFaceLandmarkRegion2D?, rollAngle: Double) -> [CGPoint] {
        guard let raw = region?.normalizedPoints, !raw.isEmpty else { return [] }
        guard abs(rollAngle) > 0.01 else { return raw }
        let cosA = cos(-rollAngle)
        let sinA = sin(-rollAngle)
        return raw.map { pt in
            let dx = Double(pt.x) - 0.5
            let dy = Double(pt.y) - 0.5
            return CGPoint(
                x: 0.5 + dx * cosA - dy * sinA,
                y: 0.5 + dx * sinA + dy * cosA
            )
        }
    }

    private func computeJawSharpness(_ contour: VNFaceLandmarkRegion2D?, rollAngle: Double) -> Double {
        let points = normalizedPoints(from: contour, rollAngle: rollAngle)
        guard points.count >= 5 else { return 0.5 }
        let midIndex = points.count / 2
        let chinY = points[midIndex].y
        let earLeftY = points.first?.y ?? chinY
        let earRightY = points.last?.y ?? chinY
        let avgEarY = (earLeftY + earRightY) / 2.0
        return max(0.0, min(1.0, Double(avgEarY - chinY) * 1.45))
    }

    private func computeEyeMetrics(
        leftEye: VNFaceLandmarkRegion2D?,
        rightEye: VNFaceLandmarkRegion2D?,
        rollAngle: Double
    ) -> (openness: Double, slant: Double) {
        let leftMetrics = singleEyeMetrics(leftEye, rollAngle: rollAngle)
        let rightMetrics = singleEyeMetrics(rightEye, rollAngle: rollAngle)
        let avgOpenness = (leftMetrics.openness + rightMetrics.openness) / 2.0
        let avgSlant = (leftMetrics.slant - rightMetrics.slant) / 2.0
        return (avgOpenness, avgSlant)
    }

    private func singleEyeMetrics(_ eye: VNFaceLandmarkRegion2D?, rollAngle: Double) -> (openness: Double, slant: Double) {
        let points = normalizedPoints(from: eye, rollAngle: rollAngle)
        guard points.count >= 4 else { return (0.35, 0.0) }
        let xs = points.map(\.x)
        let ys = points.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else {
            return (0.35, 0.0)
        }
        let width = max(0.001, Double(maxX - minX))
        let height = Double(maxY - minY)
        let openness = height / width

        let leftPoint = points.min(by: { $0.x < $1.x }) ?? points[0]
        let rightPoint = points.max(by: { $0.x < $1.x }) ?? points[0]
        let slant = Double(rightPoint.y - leftPoint.y) / width
        return (openness, slant)
    }

    private func computeEyebrowMetrics(
        leftEyebrow: VNFaceLandmarkRegion2D?,
        rightEyebrow: VNFaceLandmarkRegion2D?,
        rollAngle: Double
    ) -> (slope: Double, thickness: Double) {
        let left = singleBrowMetrics(leftEyebrow, rollAngle: rollAngle)
        let right = singleBrowMetrics(rightEyebrow, rollAngle: rollAngle)
        return ((left.slope - right.slope) / 2.0, (left.thickness + right.thickness) / 2.0)
    }

    private func singleBrowMetrics(_ brow: VNFaceLandmarkRegion2D?, rollAngle: Double) -> (slope: Double, thickness: Double) {
        let points = normalizedPoints(from: brow, rollAngle: rollAngle)
        guard points.count >= 2 else { return (0.0, 0.08) }
        let left = points.min(by: { $0.x < $1.x }) ?? points[0]
        let right = points.max(by: { $0.x < $1.x }) ?? points[0]
        let dx = max(0.001, Double(right.x - left.x))
        let slope = Double(right.y - left.y) / dx
        let ys = points.map(\.y)
        let thickness = Double((ys.max() ?? 0) - (ys.min() ?? 0)) / dx
        return (slope, thickness)
    }

    private func computeMouthMetrics(
        outerLips: VNFaceLandmarkRegion2D?,
        innerLips: VNFaceLandmarkRegion2D?,
        rollAngle: Double
    ) -> (smileScore: Double, widthRatio: Double, openness: Double) {
        let outer = normalizedPoints(from: outerLips, rollAngle: rollAngle)
        guard outer.count >= 4 else { return (0.5, 0.42, 0.08) }
        let leftCorner = outer.min(by: { $0.x < $1.x }) ?? outer[0]
        let rightCorner = outer.max(by: { $0.x < $1.x }) ?? outer[0]
        let avgCornerY = Double(leftCorner.y + rightCorner.y) / 2.0
        let avgCenterY = Double(outer.map(\.y).reduce(0, +)) / Double(outer.count)
        let width = max(0.001, Double(rightCorner.x - leftCorner.x))
        let smileScore = max(0.0, min(1.0, 0.5 + (avgCornerY - avgCenterY) * 8.5))

        let inner = normalizedPoints(from: innerLips, rollAngle: rollAngle)
        let openness: Double
        if inner.count >= 4, let minY = inner.map(\.y).min(), let maxY = inner.map(\.y).max() {
            openness = max(0.0, min(1.0, Double(maxY - minY) / width))
        } else if let minY = outer.map(\.y).min(), let maxY = outer.map(\.y).max() {
            openness = max(0.0, min(1.0, (Double(maxY - minY) / width) * 0.4))
        } else {
            openness = 0.08
        }
        return (smileScore, width, openness)
    }

    // MARK: - 瞳色・メガネ検出

    private func sampleEyeColor(
        leftEye: VNFaceLandmarkRegion2D?,
        rightEye: VNFaceLandmarkRegion2D?,
        leftPupil: VNFaceLandmarkRegion2D?,
        rightPupil: VNFaceLandmarkRegion2D?,
        bbox: CGRect,
        cgImage: CGImage
    ) -> (r: Double, g: Double, b: Double)? {
        func sampleSingle(pupil: VNFaceLandmarkRegion2D?, eye: VNFaceLandmarkRegion2D?) -> (r: Double, g: Double, b: Double)? {
            guard let pt = pupil?.normalizedPoints.first ?? eye?.normalizedPoints.first else { return nil }
            let cx = bbox.minX + pt.x * bbox.width
            let cy = bbox.minY + pt.y * bbox.height
            let r = min(bbox.width, bbox.height) * 0.045
            let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
            return sampleRobustRGB(in: cgImage, visionNormalizedRect: rect, excludeColor: nil, excludeThreshold: 0, filterWhite: true)
        }
        return averageOptionalRGB(
            sampleSingle(pupil: leftPupil, eye: leftEye),
            sampleSingle(pupil: rightPupil, eye: rightEye)
        )
    }

    private func detectGlassesHint(
        leftEye: VNFaceLandmarkRegion2D?,
        rightEye: VNFaceLandmarkRegion2D?,
        bbox: CGRect,
        skinRGB: (r: Double, g: Double, b: Double)?,
        cgImage: CGImage
    ) -> GlassesHint {
        guard let skin = skinRGB else { return .none }
        let skinLum = 0.299 * skin.r + 0.587 * skin.g + 0.114 * skin.b

        // 目の周辺全体が肌より極端に暗く低彩度であればサングラスと推定
        let eyeBandRect = CGRect(
            x: bbox.minX + bbox.width * 0.16,
            y: bbox.minY + bbox.height * 0.50,
            width: bbox.width * 0.68,
            height: bbox.height * 0.18
        )
        if let eyeBandRGB = sampleRobustRGB(in: cgImage, visionNormalizedRect: eyeBandRect, excludeColor: nil, excludeThreshold: 0) {
            let eyeLum = 0.299 * eyeBandRGB.r + 0.587 * eyeBandRGB.g + 0.114 * eyeBandRGB.b
            if skinLum - eyeLum > 0.36 && eyeLum < 0.28 {
                return .sunglasses
            }
        }

        // 鼻梁付近のコントラスト（フレームエッジ強度）を簡易計測してメガネ有無を推定
        let bridgeRect = CGRect(
            x: bbox.minX + bbox.width * 0.43,
            y: bbox.minY + bbox.height * 0.52,
            width: bbox.width * 0.14,
            height: bbox.height * 0.12
        )
        let contrast = computeRegionContrast(in: cgImage, visionNormalizedRect: bridgeRect)
        if contrast > 0.23 {
            return .roundGlasses
        }
        return .none
    }

    // MARK: - ロバスト色サンプリング（中央値＋背景除外）

    private func estimateBackgroundColor(in cgImage: CGImage) -> (r: Double, g: Double, b: Double)? {
        let corners = [
            CGRect(x: 0.01, y: 0.89, width: 0.10, height: 0.10),
            CGRect(x: 0.89, y: 0.89, width: 0.10, height: 0.10)
        ]
        let c1 = sampleRobustRGB(in: cgImage, visionNormalizedRect: corners[0], excludeColor: nil, excludeThreshold: 0)
        let c2 = sampleRobustRGB(in: cgImage, visionNormalizedRect: corners[1], excludeColor: nil, excludeThreshold: 0)
        return averageOptionalRGB(c1, c2)
    }

    private func sampleRobustRGB(
        in cgImage: CGImage,
        visionNormalizedRect: CGRect,
        excludeColor: (r: Double, g: Double, b: Double)?,
        excludeThreshold: Double,
        filterWhite: Bool = false
    ) -> (r: Double, g: Double, b: Double)? {
        let width = Double(cgImage.width)
        let height = Double(cgImage.height)

        let x = max(0, Int(visionNormalizedRect.minX * width))
        let y = max(0, Int((1.0 - visionNormalizedRect.maxY) * height))
        let w = max(1, min(cgImage.width - x, Int(visionNormalizedRect.width * width)))
        let h = max(1, min(cgImage.height - y, Int(visionNormalizedRect.height * height)))
        guard w >= 1, h >= 1 else { return nil }

        let cropRect = CGRect(x: x, y: y, width: w, height: h)
        guard let cropped = cgImage.cropping(to: cropRect) else { return nil }

        // 最大 16x16 のグリッドにリサイズして外れ値除外＆中央値を算出
        let sampleW = min(16, w)
        let sampleH = min(16, h)
        var pixels = [UInt8](repeating: 0, count: sampleW * sampleH * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixels,
            width: sampleW,
            height: sampleH,
            bitsPerComponent: 8,
            bytesPerRow: sampleW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        context.interpolationQuality = .medium
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: sampleW, height: sampleH))

        var rs: [Double] = []
        var gs: [Double] = []
        var bs: [Double] = []
        rs.reserveCapacity(sampleW * sampleH)
        gs.reserveCapacity(sampleW * sampleH)
        bs.reserveCapacity(sampleW * sampleH)

        for i in 0..<(sampleW * sampleH) {
            let r = Double(pixels[i * 4]) / 255.0
            let g = Double(pixels[i * 4 + 1]) / 255.0
            let b = Double(pixels[i * 4 + 2]) / 255.0
            let lum = 0.299 * r + 0.587 * g + 0.114 * b

            // 白飛び（瞳サンプル時は白目除外も含む）・完全な黒潰れを除外
            let maxLum = filterWhite ? 0.72 : 0.96
            if lum < 0.04 || lum > maxLum { continue }
            if let exclude = excludeColor, Self.colorDistance((r, g, b), exclude) < excludeThreshold {
                continue
            }
            rs.append(r)
            gs.append(g)
            bs.append(b)
        }

        guard !rs.isEmpty else { return nil }
        rs.sort()
        gs.sort()
        bs.sort()
        let mid = rs.count / 2
        return (r: rs[mid], g: gs[mid], b: bs[mid])
    }

    private func computeRegionContrast(in cgImage: CGImage, visionNormalizedRect: CGRect) -> Double {
        let width = Double(cgImage.width)
        let height = Double(cgImage.height)
        let x = max(0, Int(visionNormalizedRect.minX * width))
        let y = max(0, Int((1.0 - visionNormalizedRect.maxY) * height))
        let w = max(1, min(cgImage.width - x, Int(visionNormalizedRect.width * width)))
        let h = max(1, min(cgImage.height - y, Int(visionNormalizedRect.height * height)))
        guard let cropped = cgImage.cropping(to: CGRect(x: x, y: y, width: w, height: h)) else { return 0 }

        let s = 12
        var pixels = [UInt8](repeating: 0, count: s * s * 4)
        guard let ctx = CGContext(
            data: &pixels,
            width: s,
            height: s,
            bitsPerComponent: 8,
            bytesPerRow: s * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return 0 }
        ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: s, height: s))

        var lums: [Double] = []
        for i in 0..<(s * s) {
            let r = Double(pixels[i * 4]) / 255.0
            let g = Double(pixels[i * 4 + 1]) / 255.0
            let b = Double(pixels[i * 4 + 2]) / 255.0
            lums.append(0.299 * r + 0.587 * g + 0.114 * b)
        }
        guard let minL = lums.min(), let maxL = lums.max() else { return 0 }
        return maxL - minL
    }

    private func averageOptionalRGB(
        _ a: (r: Double, g: Double, b: Double)?,
        _ b: (r: Double, g: Double, b: Double)?
    ) -> (r: Double, g: Double, b: Double)? {
        switch (a, b) {
        case let (lhs?, rhs?):
            return ((lhs.r + rhs.r) / 2.0, (lhs.g + rhs.g) / 2.0, (lhs.b + rhs.b) / 2.0)
        case let (lhs?, nil):
            return lhs
        case let (nil, rhs?):
            return rhs
        case (nil, nil):
            return nil
        }
    }

    private func isColorSimilar(
        _ lhs: (r: Double, g: Double, b: Double)?,
        _ rhs: (r: Double, g: Double, b: Double)?,
        threshold: Double
    ) -> Bool {
        guard let lhs, let rhs else { return false }
        return Self.colorDistance(lhs, rhs) < threshold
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

        // 2. 目の形判定（開き具合＋ツリ目/タレ目）
        if features.eyeOpenness > 0.42 {
            config.eyeStyle = features.smileScore > 0.65 ? .sparkle : .bright
        } else if features.eyeSlant > 0.08 {
            config.eyeStyle = .cat
        } else if features.eyeSlant < -0.05 {
            config.eyeStyle = .gentle
        } else {
            config.eyeStyle = .cool
        }

        // 3. 眉の形判定（傾き＋太さ）
        if features.eyebrowSlope > 0.08 {
            config.eyebrowStyle = .sharp
        } else if features.eyebrowSlope < -0.05 {
            config.eyebrowStyle = .gentle
        } else if features.eyebrowThickness > 0.16 {
            config.eyebrowStyle = .bold
        } else if features.eyebrowThickness < 0.05 {
            config.eyebrowStyle = .thin
        } else {
            config.eyebrowStyle = .natural
        }

        // 4. 口の形判定（笑顔度＋開口度＋幅）
        if features.mouthOpenness > 0.36 && features.smileScore <= 0.62 {
            config.mouthStyle = .surprised
            config.hasBlush = true
        } else if features.smileScore > 0.68 {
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

        // 5 & 6. 照明条件（逆光・暗所・白飛び）を考慮した肌色・髪色・瞳色マッチング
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

        if let eyeRGB = features.eyeRGB {
            config.eyeColor = EyeColor.allCases.min { lhs, rhs in
                colorDistance(eyeRGB, lhs.rgbTuple) < colorDistance(eyeRGB, rhs.rgbTuple)
            } ?? .darkBrown
        }

        if let outfitRGB = features.outfitRGB {
            config.outfitColor = OutfitColor.allCases.min { lhs, rhs in
                colorDistance(outfitRGB, lhs.rgbTuple) < colorDistance(outfitRGB, rhs.rgbTuple)
            } ?? .indigo
        }

        // 7. 多領域髪型ヒント（ロング / ミディアム / 前髪あり・なし）
        if features.hasLongHairHint {
            if config.faceShape == .round {
                config.hairStyle = .wavyMedium
            } else {
                config.hairStyle = .longStraight
            }
        } else if features.hasMediumHairHint {
            config.hairStyle = features.hasBangsHint ? .bob : .wolf
        } else if !features.hasBangsHint {
            config.hairStyle = features.jawSharpness > 0.62 ? .spikyShort : .centerPart
        } else {
            config.hairStyle = features.jawSharpness > 0.6 ? .wolf : .naturalShort
        }

        // 8. メガネ・サングラスの自動反映
        switch features.glassesHint {
        case .sunglasses:
            config.accessoryStyle = .sunglasses
        case .roundGlasses:
            config.accessoryStyle = .roundGlasses
        case .squareGlasses:
            config.accessoryStyle = .squareGlasses
        case .none:
            config.accessoryStyle = .none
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
            rawGain = min(1.85, max(1.0, 0.85 / max(0.12, skinLuminance)))
        } else if skinLuminance > 0.96 {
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

    /// 人間の知覚に近い重み付き色差（Redmean 近似）を計算する
    static func colorDistance(
        _ a: (r: Double, g: Double, b: Double),
        _ b: (r: Double, g: Double, b: Double)
    ) -> Double {
        let rMean = (a.r + b.r) / 2.0
        let dr = a.r - b.r
        let dg = a.g - b.g
        let db = a.b - b.b
        let rw = 2.0 + rMean
        let gw = 4.0
        let bw = 3.0 - rMean
        return sqrt(rw * dr * dr + gw * dg * dg + bw * db * db)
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
