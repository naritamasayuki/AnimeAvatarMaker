import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import UIKit

/// 写真そのものを残したままオンデバイスで変換するアニメ画風スタイル
enum AnimePhotoStyle: String, CaseIterable, Identifiable, Sendable {
    case yumekawa
    case classicAnime
    case comic
    case watercolor

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .yumekawa: return String(localized: "photoAnime.style.yumekawa")
        case .classicAnime: return String(localized: "photoAnime.style.classicAnime")
        case .comic: return String(localized: "photoAnime.style.comic")
        case .watercolor: return String(localized: "photoAnime.style.watercolor")
        }
    }

    var systemImage: String {
        switch self {
        case .yumekawa: return "sparkles"
        case .classicAnime: return "wand.and.stars"
        case .comic: return "book.pages"
        case .watercolor: return "drop.fill"
        }
    }
}

/// CoreImage / CoreGraphics を用いた完全オンデバイス「写真そのままアニメ変換」サービス
final class AnimePhotoConverterService: Sendable {
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// 写真を指定のアニメスタイルに変換して返す（サーバー送信ゼロ・端末内完結）
    func convert(
        image: UIImage,
        style: AnimePhotoStyle = .yumekawa,
        intensity: Double = 0.85
    ) async -> UIImage? {
        let clampedIntensity = max(0.0, min(1.0, intensity))
        let prepared = image.normalizedForAnimeConversion(maxDimension: 1080)
        guard let sourceCG = prepared.cgImage else {
            AppLogger.renderer.error("アニメ変換用の CGImage 取得に失敗しました")
            return nil
        }

        return await Task.detached(priority: .userInitiated) { [ciContext] in
            let inputCI = CIImage(cgImage: sourceCG)
            let extent = inputCI.extent

            // 1. 美肌スムージング（エッジを保ちながらノイズ・毛穴を滑らかなアニメ肌に）
            let noiseReduction = CIFilter.noiseReduction()
            noiseReduction.inputImage = inputCI
            noiseReduction.noiseLevel = Float(0.02 + 0.05 * clampedIntensity)
            noiseReduction.sharpness = 0.45
            let smoothed = noiseReduction.outputImage ?? inputCI

            // 2. スタイル別のベースカラー＆セル塗り
            let baseStyled: CIImage
            switch style {
            case .yumekawa:
                baseStyled = Self.applyYumekawaTone(to: smoothed, intensity: clampedIntensity)
            case .classicAnime:
                baseStyled = Self.applyClassicAnimeTone(to: smoothed, intensity: clampedIntensity)
            case .comic:
                baseStyled = Self.applyComicTone(to: smoothed, intensity: clampedIntensity)
            case .watercolor:
                baseStyled = Self.applyWatercolorTone(to: smoothed, intensity: clampedIntensity)
            }

            // 3. 元画像との自然なブレンド（強すぎない絶妙な本人再現度）
            let blended = Self.blend(foreground: baseStyled, background: inputCI, alpha: clampedIntensity)

            // 4. 繊細なアニメ主線（ローズブラウン系の柔らかい輪郭線）を重ねる
            let lined: CIImage
            if style == .comic {
                lined = blended
            } else {
                lined = Self.overlaySoftLineArt(
                    source: smoothed,
                    target: blended,
                    extent: extent,
                    strength: style == .watercolor ? clampedIntensity * 0.28 : clampedIntensity * 0.42
                )
            }

            // 5. ゆめかわ／王道アニメ時はふんわりグロー（透明感ハイライト）
            let finalCI: CIImage
            if style == .yumekawa || style == .classicAnime {
                let bloom = CIFilter.bloom()
                bloom.inputImage = lined
                bloom.radius = style == .yumekawa ? 14.0 : 8.0
                bloom.intensity = Float((style == .yumekawa ? 0.34 : 0.16) * clampedIntensity)
                finalCI = (bloom.outputImage ?? lined).cropped(to: extent)
            } else {
                finalCI = lined.cropped(to: extent)
            }

            guard let outputCG = ciContext.createCGImage(finalCI, from: extent) else {
                return nil
            }
            var result = UIImage(cgImage: outputCG, scale: 1.0, orientation: .up)

            // 6. ゆめかわスタイルはキラキラの星・光点デコレーションを上品に追加
            if style == .yumekawa && clampedIntensity > 0.2 {
                result = Self.addYumekawaSparkles(to: result)
            }
            return result
        }.value
    }

    // MARK: - スタイル別トーン処理

    private static func applyYumekawaTone(to input: CIImage, intensity: Double) -> CIImage {
        let colorControls = CIFilter.colorControls()
        colorControls.inputImage = input
        colorControls.brightness = Float(0.08 * intensity)
        colorControls.saturation = Float(1.0 + 0.22 * intensity)
        colorControls.contrast = Float(1.0 + 0.04 * intensity)
        let brightened = colorControls.outputImage ?? input

        let posterize = CIFilter.colorPosterize()
        posterize.inputImage = brightened
        posterize.levels = 11.0
        let cellShaded = blend(foreground: posterize.outputImage ?? brightened, background: brightened, alpha: 0.42)

        // ほのかなパステルピンク〜ラベンダーの夢かわ色調
        let tintColor = CIColor(red: 1.0, green: 0.90, blue: 0.96, alpha: 1.0)
        let tintOverlay = CIImage(color: tintColor).cropped(to: input.extent)
        let softLight = CIFilter.softLightBlendMode()
        softLight.inputImage = tintOverlay
        softLight.backgroundImage = cellShaded
        return softLight.outputImage ?? cellShaded
    }

    private static func applyClassicAnimeTone(to input: CIImage, intensity: Double) -> CIImage {
        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = input
        vibrance.amount = Float(0.45 * intensity)
        let vivid = vibrance.outputImage ?? input

        let controls = CIFilter.colorControls()
        controls.inputImage = vivid
        controls.brightness = 0.04
        controls.contrast = 1.12
        controls.saturation = 1.18
        let contrasted = controls.outputImage ?? vivid

        let posterize = CIFilter.colorPosterize()
        posterize.inputImage = contrasted
        posterize.levels = 9.0
        return blend(foreground: posterize.outputImage ?? contrasted, background: contrasted, alpha: 0.56)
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

    // MARK: - 主線抽出＆ブレンド

    private static func overlaySoftLineArt(
        source: CIImage,
        target: CIImage,
        extent: CGRect,
        strength: Double
    ) -> CIImage {
        let edges = CIFilter.edges()
        edges.inputImage = source
        edges.intensity = 2.6
        guard let edgeImg = edges.outputImage?.cropped(to: extent) else { return target }

        let invert = CIFilter.colorInvert()
        invert.inputImage = edgeImg
        guard let inverted = invert.outputImage else { return target }

        // 黒ではなく、アニメらしい優しい焦げ茶色の主線にマッピング
        let matrix = CIFilter.colorMatrix()
        matrix.inputImage = inverted
        matrix.rVector = CIVector(x: 0.78, y: 0, z: 0, w: 0)
        matrix.gVector = CIVector(x: 0, y: 0.70, z: 0, w: 0)
        matrix.bVector = CIVector(x: 0, y: 0, z: 0.72, w: 0)
        matrix.biasVector = CIVector(x: 0.22, y: 0.16, z: 0.18, w: 0)
        let tintedLine = matrix.outputImage ?? inverted

        let multiply = CIFilter.multiplyBlendMode()
        multiply.inputImage = tintedLine
        multiply.backgroundImage = target
        guard let multiplied = multiply.outputImage else { return target }
        return blend(foreground: multiplied, background: target, alpha: strength)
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
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            image.draw(at: .zero)
            let cg = ctx.cgContext

            // 四隅・周囲にさりげない4芒星キラキラを配置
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
