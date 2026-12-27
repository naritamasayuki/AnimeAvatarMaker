import CoreImage
import CoreImage.CIFilterBuiltins
import CoreML
import Foundation
import UIKit

/// 写真そのものを残したままオンデバイスで可愛いアニメ絵に変換するスタイル
enum AnimePhotoStyle: String, CaseIterable, Identifiable, Sendable {
    case aiPortrait
    case yumekawa
    case classicAnime
    case comic
    case watercolor

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .aiPortrait: return String(localized: "photoAnime.style.aiPortrait")
        case .yumekawa: return String(localized: "photoAnime.style.yumekawa")
        case .classicAnime: return String(localized: "photoAnime.style.classicAnime")
        case .comic: return String(localized: "photoAnime.style.comic")
        case .watercolor: return String(localized: "photoAnime.style.watercolor")
        }
    }

    var systemImage: String {
        switch self {
        case .aiPortrait: return "brain.head.profile"
        case .yumekawa: return "sparkles"
        case .classicAnime: return "wand.and.stars"
        case .comic: return "book.pages"
        case .watercolor: return "drop.fill"
        }
    }

    /// CoreML AnimeGANv2 ニューラルネットワーク推論を使うスタイルかどうか
    var usesNeuralModel: Bool {
        switch self {
        case .aiPortrait, .yumekawa, .classicAnime:
            return true
        case .comic, .watercolor:
            return false
        }
    }
}

/// CoreML (AnimeGANv2 face_paint_512_v2) ＋ CoreImage を用いた
/// 完全オンデバイス「写真そのままアニメ変換」サービス（サーバー送信ゼロ・端末内完結）
final class AnimePhotoConverterService: Sendable {
    private static let modelInputSize = 512
    private static let modelBox = CoreMLModelBox()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// 写真を指定のアニメスタイルに変換して返す（サーバー送信ゼロ・端末内完結）
    func convert(
        image: UIImage,
        style: AnimePhotoStyle = .aiPortrait,
        intensity: Double = 0.90
    ) async -> UIImage? {
        let clampedIntensity = max(0.0, min(1.0, intensity))
        let prepared = image.normalizedForAnimeConversion(maxDimension: 1080)
        guard let sourceCG = prepared.cgImage else {
            AppLogger.renderer.error("アニメ変換用の CGImage 取得に失敗しました")
            return nil
        }

        return await Task.detached(priority: .userInitiated) { [ciContext] in
            let originalCI = CIImage(cgImage: sourceCG)
            let extent = originalCI.extent

            // CoreML AnimeGANv2 推論（対象スタイルで成功した場合は本物のAIアニメ塗り結果を使用）
            var neuralOutputCI: CIImage?
            if style.usesNeuralModel, let aiUIImage = Self.runAnimeGANv2(on: sourceCG), let aiCG = aiUIImage.cgImage {
                let rawAI = CIImage(cgImage: aiCG)
                let scaleX = extent.width / max(1, rawAI.extent.width)
                let scaleY = extent.height / max(1, rawAI.extent.height)
                neuralOutputCI = rawAI.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY)).cropped(to: extent)
            }

            let baseStyled: CIImage
            if let neuralOutputCI {
                switch style {
                case .aiPortrait:
                    // 本物の AI アニメ変換結果をそのままベースに、ほんのり透明感アップ
                    let controls = CIFilter.colorControls()
                    controls.inputImage = neuralOutputCI
                    controls.saturation = 1.06
                    controls.brightness = 0.02
                    baseStyled = controls.outputImage ?? neuralOutputCI
                case .yumekawa:
                    // AI アニメ絵 × パステルピンク〜ラベンダー夢かわトーン
                    let controls = CIFilter.colorControls()
                    controls.inputImage = neuralOutputCI
                    controls.brightness = 0.05
                    controls.saturation = 1.15
                    let brightened = controls.outputImage ?? neuralOutputCI
                    let tintOverlay = CIImage(color: CIColor(red: 1.0, green: 0.88, blue: 0.95, alpha: 1.0)).cropped(to: extent)
                    let softLight = CIFilter.softLightBlendMode()
                    softLight.inputImage = tintOverlay
                    softLight.backgroundImage = brightened
                    baseStyled = softLight.outputImage ?? brightened
                case .classicAnime:
                    let vibrance = CIFilter.vibrance()
                    vibrance.inputImage = neuralOutputCI
                    vibrance.amount = 0.30
                    baseStyled = vibrance.outputImage ?? neuralOutputCI
                default:
                    baseStyled = neuralOutputCI
                }
            } else {
                // CoreML フォールバック（万が一モデル読み込み失敗時）
                let noiseReduction = CIFilter.noiseReduction()
                noiseReduction.inputImage = originalCI
                noiseReduction.noiseLevel = Float(0.02 + 0.05 * clampedIntensity)
                noiseReduction.sharpness = 0.45
                let smoothed = noiseReduction.outputImage ?? originalCI

                switch style {
                case .aiPortrait, .yumekawa:
                    baseStyled = Self.applyYumekawaFallbackTone(to: smoothed, intensity: clampedIntensity)
                case .classicAnime:
                    baseStyled = Self.applyClassicAnimeFallbackTone(to: smoothed, intensity: clampedIntensity)
                case .comic:
                    baseStyled = Self.applyComicTone(to: smoothed, intensity: clampedIntensity)
                case .watercolor:
                    baseStyled = Self.applyWatercolorTone(to: smoothed, intensity: clampedIntensity)
                }
            }

            // 元画像とのブレンド（変換強さスライダーで本人再現度をリアルタイム調整）
            let blended = Self.blend(foreground: baseStyled, background: originalCI, alpha: clampedIntensity)

            // ゆめかわ時はふんわり透明感グロー
            let finalCI: CIImage
            if style == .yumekawa {
                let bloom = CIFilter.bloom()
                bloom.inputImage = blended
                bloom.radius = 12.0
                bloom.intensity = Float(0.28 * clampedIntensity)
                finalCI = (bloom.outputImage ?? blended).cropped(to: extent)
            } else {
                finalCI = blended.cropped(to: extent)
            }

            guard let outputCG = ciContext.createCGImage(finalCI, from: extent) else {
                return nil
            }
            var result = UIImage(cgImage: outputCG, scale: 1.0, orientation: .up)

            if style == .yumekawa && clampedIntensity > 0.2 {
                result = Self.addYumekawaSparkles(to: result)
            }
            return result
        }.value
    }

    // MARK: - CoreML AnimeGANv2 推論

    private static func runAnimeGANv2(on sourceCG: CGImage) -> UIImage? {
        guard let model = modelBox.loadModel() else {
            return nil
        }

        let targetSize = CGSize(width: modelInputSize, height: modelInputSize)
        guard let inputBuffer = createPixelBuffer(from: sourceCG, size: targetSize) else {
            AppLogger.renderer.error("AnimeGANv2 入力 CVPixelBuffer の生成に失敗しました")
            return nil
        }

        do {
            let inputProvider = try MLDictionaryFeatureProvider(dictionary: ["input_image": MLFeatureValue(pixelBuffer: inputBuffer)])
            let prediction = try model.prediction(from: inputProvider)
            guard let outputBuffer = prediction.featureValue(for: "output_image")?.imageBufferValue else {
                AppLogger.renderer.error("AnimeGANv2 出力 imageBuffer が見つかりません")
                return nil
            }
            let ciImage = CIImage(cvPixelBuffer: outputBuffer)
            let context = CIContext()
            guard let outCG = context.createCGImage(ciImage, from: ciImage.extent) else {
                return nil
            }
            return UIImage(cgImage: outCG, scale: 1.0, orientation: .up)
        } catch {
            AppLogger.renderer.error("AnimeGANv2 推論エラー: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private static func createPixelBuffer(from cgImage: CGImage, size: CGSize) -> CVPixelBuffer? {
        let width = Int(size.width)
        let height = Int(size.height)
        var pixelBuffer: CVPixelBuffer?
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32ARGB,
            attrs as CFDictionary,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let buffer = pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer),
              let ctx = CGContext(
                  data: baseAddress,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
              ) else {
            return nil
        }

        ctx.interpolationQuality = .high
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return buffer
    }

    // MARK: - CoreImage フォールバック／他スタイル処理

    private static func applyYumekawaFallbackTone(to input: CIImage, intensity: Double) -> CIImage {
        let colorControls = CIFilter.colorControls()
        colorControls.inputImage = input
        colorControls.brightness = Float(0.08 * intensity)
        colorControls.saturation = Float(1.0 + 0.22 * intensity)
        let brightened = colorControls.outputImage ?? input

        let posterize = CIFilter.colorPosterize()
        posterize.inputImage = brightened
        posterize.levels = 11.0
        let cellShaded = blend(foreground: posterize.outputImage ?? brightened, background: brightened, alpha: 0.42)

        let tintOverlay = CIImage(color: CIColor(red: 1.0, green: 0.90, blue: 0.96, alpha: 1.0)).cropped(to: input.extent)
        let softLight = CIFilter.softLightBlendMode()
        softLight.inputImage = tintOverlay
        softLight.backgroundImage = cellShaded
        return softLight.outputImage ?? cellShaded
    }

    private static func applyClassicAnimeFallbackTone(to input: CIImage, intensity: Double) -> CIImage {
        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = input
        vibrance.amount = Float(0.45 * intensity)
        let vivid = vibrance.outputImage ?? input

        let posterize = CIFilter.colorPosterize()
        posterize.inputImage = vivid
        posterize.levels = 9.0
        return blend(foreground: posterize.outputImage ?? vivid, background: vivid, alpha: 0.56)
    }

    private static func applyComicTone(to input: CIImage, intensity: Double) -> CIImage {
        let comic = CIFilter.comicEffect()
        comic.inputImage = input
        guard let comicOut = comic.outputImage else { return input }
        return blend(foreground: comicOut, background: input, alpha: 0.72 + 0.28 * intensity)
    }

    private static func applyWatercolorTone(to input: CIImage, intensity: Double) -> CIImage {
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = input
        blur.radius = Float(1.6 + 1.8 * intensity)
        let soft = (blur.outputImage ?? input).cropped(to: input.extent)

        let controls = CIFilter.colorControls()
        controls.inputImage = soft
        controls.brightness = 0.06
        controls.saturation = 1.14
        controls.contrast = 0.96
        let pastel = controls.outputImage ?? soft

        let posterize = CIFilter.colorPosterize()
        posterize.inputImage = pastel
        posterize.levels = 14.0
        return blend(foreground: posterize.outputImage ?? pastel, background: pastel, alpha: 0.35)
    }

    private static func blend(foreground: CIImage, background: CIImage, alpha: Double) -> CIImage {
        let clamped = max(0.0, min(1.0, alpha))
        let alphaFilter = CIFilter.colorMatrix()
        alphaFilter.inputImage = foreground
        alphaFilter.aVector = CIVector(x: 0, y: 0, z: 0, w: CGFloat(clamped))
        guard let faded = alphaFilter.outputImage else { return background }
        let comp = CIFilter.sourceOverCompositing()
        comp.inputImage = faded
        comp.backgroundImage = background
        return comp.outputImage ?? background
    }

    private static func addYumekawaSparkles(to image: UIImage) -> UIImage {
        let size = image.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            image.draw(at: .zero)
            let cg = ctx.cgContext

            let sparkles: [(CGFloat, CGFloat, CGFloat)] = [
                (0.14, 0.16, 0.036),
                (0.86, 0.18, 0.042),
                (0.12, 0.78, 0.030),
                (0.88, 0.72, 0.034),
                (0.78, 0.10, 0.022),
                (0.22, 0.88, 0.020)
            ]
            for (fx, fy, fr) in sparkles {
                let cx = size.width * fx
                let cy = size.height * fy
                let r = min(size.width, size.height) * fr
                let inner = r * 0.28

                let path = UIBezierPath()
                path.move(to: CGPoint(x: cx, y: cy - r))
                path.addLine(to: CGPoint(x: cx + inner, y: cy - inner))
                path.addLine(to: CGPoint(x: cx + r, y: cy))
                path.addLine(to: CGPoint(x: cx + inner, y: cy + inner))
                path.addLine(to: CGPoint(x: cx, y: cy + r))
                path.addLine(to: CGPoint(x: cx - inner, y: cy + inner))
                path.addLine(to: CGPoint(x: cx - r, y: cy))
                path.addLine(to: CGPoint(x: cx - inner, y: cy - inner))
                path.close()

                cg.saveGState()
                cg.setShadow(offset: .zero, blur: r * 0.45, color: UIColor(red: 1.0, green: 0.78, blue: 0.92, alpha: 0.95).cgColor)
                UIColor.white.withAlphaComponent(0.92).setFill()
                path.fill()
                cg.restoreGState()
            }
        }
    }
}

/// CoreML モデルの遅延ロード＆スレッドセーフキャッシュ
private final class CoreMLModelBox: @unchecked Sendable {
    private let lock = NSLock()
    private var cachedModel: MLModel?
    private var didAttemptLoad = false

    func loadModel() -> MLModel? {
        lock.lock()
        defer { lock.unlock() }

        if didAttemptLoad {
            return cachedModel
        }
        didAttemptLoad = true

        guard let url = Bundle.main.url(forResource: "AnimeGANv2FacePaint", withExtension: "mlmodelc") else {
            AppLogger.renderer.warning("AnimeGANv2FacePaint.mlmodelc がバンドルに見つかりません（CoreImage フォールバックを使用）")
            return nil
        }

        let config = MLModelConfiguration()
        #if targetEnvironment(simulator)
        config.computeUnits = .cpuOnly
        #else
        config.computeUnits = .all
        #endif

        do {
            let model = try MLModel(contentsOf: url, configuration: config)
            cachedModel = model
            AppLogger.renderer.info("AnimeGANv2FacePaint CoreML モデルの読み込みに成功しました")
            return model
        } catch {
            AppLogger.renderer.error("AnimeGANv2FacePaint 読み込み失敗: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}

private extension UIImage {
    func normalizedForAnimeConversion(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        let factor = longest > maxDimension ? (maxDimension / longest) : 1.0
        let target = CGSize(width: max(1, floor(size.width * factor)), height: max(1, floor(size.height * factor)))
        if imageOrientation == .up && factor == 1.0 { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
