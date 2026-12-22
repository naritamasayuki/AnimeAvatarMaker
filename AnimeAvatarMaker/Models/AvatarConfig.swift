import Foundation
import SwiftUI

// MARK: - アバター構成モデル

/// アニメ風キャラクターの全パーツ構成を表すモデル
struct AvatarConfig: Codable, Equatable, Sendable {
    var faceShape: FaceShape
    var skinTone: SkinTone
    var eyeStyle: EyeStyle
    var eyeColor: EyeColor
    var eyebrowStyle: EyebrowStyle
    var noseStyle: NoseStyle
    var mouthStyle: MouthStyle
    var hairStyle: HairStyle
    var hairColor: HairColor
    var accessoryStyle: AccessoryStyle
    var outfitStyle: OutfitStyle
    var outfitColor: OutfitColor
    var backgroundStyle: BackgroundStyle
    var hasBlush: Bool

    /// デフォルトの初期アバター構成（王道ゆめかわ・華やかな第一印象）
    static let `default` = AvatarConfig(
        faceShape: .round,
        skinTone: .fair,
        eyeStyle: .sparkle,
        eyeColor: .violet,
        eyebrowStyle: .gentle,
        noseStyle: .dot,
        mouthStyle: .smile,
        hairStyle: .twinTails,
        hairColor: .sakuraPink,
        accessoryStyle: .ribbon,
        outfitStyle: .collaredShirt,
        outfitColor: .coral,
        backgroundStyle: .sakura,
        hasBlush: true
    )

    /// ランダムなアバター構成を生成する
    static func random(includeRewardedBackgrounds: Bool = false) -> AvatarConfig {
        let availableBackgrounds = includeRewardedBackgrounds
            ? BackgroundStyle.allCases
            : BackgroundStyle.allCases.filter { !$0.isRewarded }

        return AvatarConfig(
            faceShape: FaceShape.allCases.randomElement() ?? .oval,
            skinTone: SkinTone.allCases.randomElement() ?? .natural,
            eyeStyle: EyeStyle.allCases.randomElement() ?? .bright,
            eyeColor: EyeColor.allCases.randomElement() ?? .darkBrown,
            eyebrowStyle: EyebrowStyle.allCases.randomElement() ?? .natural,
            noseStyle: NoseStyle.allCases.randomElement() ?? .dot,
            mouthStyle: MouthStyle.allCases.randomElement() ?? .smile,
            hairStyle: HairStyle.allCases.randomElement() ?? .naturalShort,
            hairColor: HairColor.allCases.randomElement() ?? .darkBrown,
            accessoryStyle: AccessoryStyle.allCases.randomElement() ?? .none,
            outfitStyle: OutfitStyle.allCases.randomElement() ?? .hoodie,
            outfitColor: OutfitColor.allCases.randomElement() ?? .indigo,
            backgroundStyle: availableBackgrounds.randomElement() ?? .pastelBlue,
            hasBlush: Bool.random()
        )
    }
}

// MARK: - 表情ワンタッププリセット（差別化機能）

/// 既存の顔パーツ・髪型を保ったまま、表情だけをワンタップで切り替えるプリセット
enum ExpressionPreset: String, CaseIterable, Identifiable, Sendable {
    case happy
    case wink
    case cool
    case surprised
    case catSmile

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .happy: return String(localized: "expression.happy")
        case .wink: return String(localized: "expression.wink")
        case .cool: return String(localized: "expression.cool")
        case .surprised: return String(localized: "expression.surprised")
        case .catSmile: return String(localized: "expression.catSmile")
        }
    }

    var systemImage: String {
        switch self {
        case .happy: return "face.smiling"
        case .wink: return "eye"
        case .cool: return "sunglasses"
        case .surprised: return "exclamationmark.circle"
        case .catSmile: return "cat"
        }
    }

    /// 既存のアバター構成に表情プリセットを適用する
    func apply(to config: inout AvatarConfig) {
        switch self {
        case .happy:
            config.eyeStyle = .sparkle
            config.mouthStyle = .grin
            config.eyebrowStyle = .gentle
            config.hasBlush = true
        case .wink:
            config.eyeStyle = .wink
            config.mouthStyle = .smile
            config.eyebrowStyle = .natural
            config.hasBlush = true
        case .cool:
            config.eyeStyle = .cool
            config.mouthStyle = .calm
            config.eyebrowStyle = .sharp
            config.hasBlush = false
        case .surprised:
            config.eyeStyle = .bright
            config.mouthStyle = .surprised
            config.eyebrowStyle = .gentle
            config.hasBlush = true
        case .catSmile:
            config.eyeStyle = .cat
            config.mouthStyle = .cat
            config.eyebrowStyle = .natural
            config.hasBlush = true
        }
    }
}

// MARK: - 各パーツ列挙型

enum FaceShape: String, CaseIterable, Codable, Identifiable, Sendable {
    case oval
    case round
    case sharp
    case long
    case soft

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .oval: return String(localized: "faceShape.oval")
        case .round: return String(localized: "faceShape.round")
        case .sharp: return String(localized: "faceShape.sharp")
        case .long: return String(localized: "faceShape.long")
        case .soft: return String(localized: "faceShape.soft")
        }
    }
}

enum SkinTone: String, CaseIterable, Codable, Identifiable, Sendable {
    case fair
    case natural
    case warm
    case tan
    case cool

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .fair: return String(localized: "skinTone.fair")
        case .natural: return String(localized: "skinTone.natural")
        case .warm: return String(localized: "skinTone.warm")
        case .tan: return String(localized: "skinTone.tan")
        case .cool: return String(localized: "skinTone.cool")
        }
    }

    var baseColor: Color {
        switch self {
        case .fair: return Color(red: 1.00, green: 0.91, blue: 0.87)
        case .natural: return Color(red: 0.98, green: 0.85, blue: 0.77)
        case .warm: return Color(red: 0.94, green: 0.78, blue: 0.66)
        case .tan: return Color(red: 0.84, green: 0.64, blue: 0.50)
        case .cool: return Color(red: 0.97, green: 0.86, blue: 0.83)
        }
    }

    var shadowColor: Color {
        switch self {
        case .fair: return Color(red: 0.94, green: 0.79, blue: 0.74)
        case .natural: return Color(red: 0.90, green: 0.72, blue: 0.63)
        case .warm: return Color(red: 0.84, green: 0.64, blue: 0.52)
        case .tan: return Color(red: 0.73, green: 0.51, blue: 0.38)
        case .cool: return Color(red: 0.89, green: 0.73, blue: 0.70)
        }
    }

    /// 肌色の代表RGB値（写真サンプリングとの距離計算用）
    var rgbTuple: (r: Double, g: Double, b: Double) {
        switch self {
        case .fair: return (1.00, 0.91, 0.87)
        case .natural: return (0.98, 0.85, 0.77)
        case .warm: return (0.94, 0.78, 0.66)
        case .tan: return (0.84, 0.64, 0.50)
        case .cool: return (0.97, 0.86, 0.83)
        }
    }
}

enum EyeStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case bright
    case cool
    case gentle
    case cat
    case sparkle
    case wink

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .bright: return String(localized: "eyeStyle.bright")
        case .cool: return String(localized: "eyeStyle.cool")
        case .gentle: return String(localized: "eyeStyle.gentle")
        case .cat: return String(localized: "eyeStyle.cat")
        case .sparkle: return String(localized: "eyeStyle.sparkle")
        case .wink: return String(localized: "eyeStyle.wink")
        }
    }
}

enum EyeColor: String, CaseIterable, Codable, Identifiable, Sendable {
    case darkBrown
    case amber
    case blue
    case emerald
    case violet
    case crimson
    case charcoal

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .darkBrown: return String(localized: "color.darkBrown")
        case .amber: return String(localized: "color.amber")
        case .blue: return String(localized: "color.blue")
        case .emerald: return String(localized: "color.emerald")
        case .violet: return String(localized: "color.violet")
        case .crimson: return String(localized: "color.crimson")
        case .charcoal: return String(localized: "color.charcoal")
        }
    }

    var color: Color {
        switch self {
        case .darkBrown: return Color(red: 0.30, green: 0.18, blue: 0.13)
        case .amber: return Color(red: 0.78, green: 0.48, blue: 0.14)
        case .blue: return Color(red: 0.22, green: 0.48, blue: 0.85)
        case .emerald: return Color(red: 0.16, green: 0.62, blue: 0.48)
        case .violet: return Color(red: 0.48, green: 0.30, blue: 0.78)
        case .crimson: return Color(red: 0.78, green: 0.20, blue: 0.28)
        case .charcoal: return Color(red: 0.20, green: 0.22, blue: 0.28)
        }
    }

    var highlightColor: Color {
        switch self {
        case .darkBrown: return Color(red: 0.62, green: 0.42, blue: 0.30)
        case .amber: return Color(red: 0.98, green: 0.78, blue: 0.34)
        case .blue: return Color(red: 0.52, green: 0.82, blue: 1.00)
        case .emerald: return Color(red: 0.45, green: 0.90, blue: 0.72)
        case .violet: return Color(red: 0.78, green: 0.60, blue: 0.98)
        case .crimson: return Color(red: 0.98, green: 0.50, blue: 0.55)
        case .charcoal: return Color(red: 0.50, green: 0.54, blue: 0.62)
        }
    }

    /// 写真からの瞳色自動マッチング用代表RGB
    var rgbTuple: (r: Double, g: Double, b: Double) {
        switch self {
        case .darkBrown: return (0.30, 0.18, 0.13)
        case .amber: return (0.78, 0.48, 0.14)
        case .blue: return (0.22, 0.48, 0.85)
        case .emerald: return (0.16, 0.62, 0.48)
        case .violet: return (0.48, 0.30, 0.78)
        case .crimson: return (0.78, 0.20, 0.28)
        case .charcoal: return (0.20, 0.22, 0.28)
        }
    }
}

enum EyebrowStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case natural
    case sharp
    case gentle
    case bold
    case thin

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .natural: return String(localized: "eyebrowStyle.natural")
        case .sharp: return String(localized: "eyebrowStyle.sharp")
        case .gentle: return String(localized: "eyebrowStyle.gentle")
        case .bold: return String(localized: "eyebrowStyle.bold")
        case .thin: return String(localized: "eyebrowStyle.thin")
        }
    }
}

enum NoseStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case dot
    case slash
    case softShadow
    case minimal

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .dot: return String(localized: "noseStyle.dot")
        case .slash: return String(localized: "noseStyle.slash")
        case .softShadow: return String(localized: "noseStyle.softShadow")
        case .minimal: return String(localized: "noseStyle.minimal")
        }
    }
}

enum MouthStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case smile
    case grin
    case calm
    case pout
    case surprised
    case cat

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .smile: return String(localized: "mouthStyle.smile")
        case .grin: return String(localized: "mouthStyle.grin")
        case .calm: return String(localized: "mouthStyle.calm")
        case .pout: return String(localized: "mouthStyle.pout")
        case .surprised: return String(localized: "mouthStyle.surprised")
        case .cat: return String(localized: "mouthStyle.cat")
        }
    }
}

enum HairStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case naturalShort
    case mash
    case wolf
    case centerPart
    case bob
    case longStraight
    case ponytail
    case twinTails
    case wavyMedium
    case spikyShort
    case himeCut
    case sideBun

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .naturalShort: return String(localized: "hairStyle.naturalShort")
        case .mash: return String(localized: "hairStyle.mash")
        case .wolf: return String(localized: "hairStyle.wolf")
        case .centerPart: return String(localized: "hairStyle.centerPart")
        case .bob: return String(localized: "hairStyle.bob")
        case .longStraight: return String(localized: "hairStyle.longStraight")
        case .ponytail: return String(localized: "hairStyle.ponytail")
        case .twinTails: return String(localized: "hairStyle.twinTails")
        case .wavyMedium: return String(localized: "hairStyle.wavyMedium")
        case .spikyShort: return String(localized: "hairStyle.spikyShort")
        case .himeCut: return String(localized: "hairStyle.himeCut")
        case .sideBun: return String(localized: "hairStyle.sideBun")
        }
    }
}

enum HairColor: String, CaseIterable, Codable, Identifiable, Sendable {
    case black
    case darkBrown
    case chestnut
    case blonde
    case ashGray
    case sakuraPink
    case skyBlue
    case wineRed
    case lavender

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .black: return String(localized: "hairColor.black")
        case .darkBrown: return String(localized: "hairColor.darkBrown")
        case .chestnut: return String(localized: "hairColor.chestnut")
        case .blonde: return String(localized: "hairColor.blonde")
        case .ashGray: return String(localized: "hairColor.ashGray")
        case .sakuraPink: return String(localized: "hairColor.sakuraPink")
        case .skyBlue: return String(localized: "hairColor.skyBlue")
        case .wineRed: return String(localized: "hairColor.wineRed")
        case .lavender: return String(localized: "hairColor.lavender")
        }
    }

    var baseColor: Color {
        switch self {
        case .black: return Color(red: 0.14, green: 0.15, blue: 0.19)
        case .darkBrown: return Color(red: 0.29, green: 0.20, blue: 0.16)
        case .chestnut: return Color(red: 0.56, green: 0.34, blue: 0.22)
        case .blonde: return Color(red: 0.92, green: 0.78, blue: 0.44)
        case .ashGray: return Color(red: 0.56, green: 0.59, blue: 0.65)
        case .sakuraPink: return Color(red: 0.95, green: 0.64, blue: 0.74)
        case .skyBlue: return Color(red: 0.42, green: 0.72, blue: 0.94)
        case .wineRed: return Color(red: 0.62, green: 0.18, blue: 0.26)
        case .lavender: return Color(red: 0.68, green: 0.56, blue: 0.88)
        }
    }

    var highlightColor: Color {
        switch self {
        case .black: return Color(red: 0.32, green: 0.34, blue: 0.42)
        case .darkBrown: return Color(red: 0.48, green: 0.35, blue: 0.28)
        case .chestnut: return Color(red: 0.75, green: 0.52, blue: 0.38)
        case .blonde: return Color(red: 1.00, green: 0.92, blue: 0.68)
        case .ashGray: return Color(red: 0.76, green: 0.79, blue: 0.85)
        case .sakuraPink: return Color(red: 1.00, green: 0.82, blue: 0.88)
        case .skyBlue: return Color(red: 0.68, green: 0.88, blue: 1.00)
        case .wineRed: return Color(red: 0.82, green: 0.36, blue: 0.44)
        case .lavender: return Color(red: 0.84, green: 0.76, blue: 0.98)
        }
    }

    /// 写真からの髪色自動マッチング用代表RGB
    var rgbTuple: (r: Double, g: Double, b: Double) {
        switch self {
        case .black: return (0.14, 0.15, 0.19)
        case .darkBrown: return (0.29, 0.20, 0.16)
        case .chestnut: return (0.56, 0.34, 0.22)
        case .blonde: return (0.92, 0.78, 0.44)
        case .ashGray: return (0.56, 0.59, 0.65)
        case .sakuraPink: return (0.95, 0.64, 0.74)
        case .skyBlue: return (0.42, 0.72, 0.94)
        case .wineRed: return (0.62, 0.18, 0.26)
        case .lavender: return (0.68, 0.56, 0.88)
        }
    }
}

enum AccessoryStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case none
    case roundGlasses
    case squareGlasses
    case darkRimGlasses
    case sunglasses
    case earrings
    case catEars
    case ribbon
    case newYearHairpin
    case festiveCrown

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .none: return String(localized: "accessory.none")
        case .roundGlasses: return String(localized: "accessory.roundGlasses")
        case .squareGlasses: return String(localized: "accessory.squareGlasses")
        case .darkRimGlasses: return String(localized: "accessory.darkRimGlasses")
        case .sunglasses: return String(localized: "accessory.sunglasses")
        case .earrings: return String(localized: "accessory.earrings")
        case .catEars: return String(localized: "accessory.catEars")
        case .ribbon: return String(localized: "accessory.ribbon")
        case .newYearHairpin: return String(localized: "accessory.newYearHairpin")
        case .festiveCrown: return String(localized: "accessory.festiveCrown")
        }
    }
}

enum OutfitStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case hoodie
    case tShirt
    case blazer
    case knit
    case collaredShirt
    case kimono

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .hoodie: return String(localized: "outfit.hoodie")
        case .tShirt: return String(localized: "outfit.tShirt")
        case .blazer: return String(localized: "outfit.blazer")
        case .knit: return String(localized: "outfit.knit")
        case .collaredShirt: return String(localized: "outfit.collaredShirt")
        case .kimono: return String(localized: "outfit.kimono")
        }
    }
}

enum OutfitColor: String, CaseIterable, Codable, Identifiable, Sendable {
    case indigo
    case coral
    case mint
    case charcoal
    case cream
    case lavender

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .indigo: return String(localized: "outfitColor.indigo")
        case .coral: return String(localized: "outfitColor.coral")
        case .mint: return String(localized: "outfitColor.mint")
        case .charcoal: return String(localized: "outfitColor.charcoal")
        case .cream: return String(localized: "outfitColor.cream")
        case .lavender: return String(localized: "outfitColor.lavender")
        }
    }

    var color: Color {
        switch self {
        case .indigo: return Color(red: 0.28, green: 0.34, blue: 0.72)
        case .coral: return Color(red: 0.94, green: 0.44, blue: 0.44)
        case .mint: return Color(red: 0.32, green: 0.74, blue: 0.66)
        case .charcoal: return Color(red: 0.24, green: 0.26, blue: 0.30)
        case .cream: return Color(red: 0.94, green: 0.90, blue: 0.82)
        case .lavender: return Color(red: 0.56, green: 0.46, blue: 0.84)
        }
    }

    /// 写真からの服装色自動マッチング用代表RGB
    var rgbTuple: (r: Double, g: Double, b: Double) {
        switch self {
        case .indigo: return (0.28, 0.34, 0.72)
        case .coral: return (0.94, 0.44, 0.44)
        case .mint: return (0.32, 0.74, 0.66)
        case .charcoal: return (0.24, 0.26, 0.30)
        case .cream: return (0.94, 0.90, 0.82)
        case .lavender: return (0.56, 0.46, 0.84)
        }
    }
}

enum BackgroundStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case pastelBlue
    case sakura
    case sunset
    case mintBreeze
    case cleanWhite
    case starryNight
    case neonCyber
    case animeSpeedLines
    case newYearSunrise

    var id: String { rawValue }

    /// リワード広告視聴でアンロックされるスペシャル背景かどうか
    var isRewarded: Bool {
        switch self {
        case .starryNight, .neonCyber, .animeSpeedLines, .newYearSunrise:
            return true
        case .pastelBlue, .sakura, .sunset, .mintBreeze, .cleanWhite:
            return false
        }
    }

    var localizedName: String {
        switch self {
        case .pastelBlue: return String(localized: "background.pastelBlue")
        case .sakura: return String(localized: "background.sakura")
        case .sunset: return String(localized: "background.sunset")
        case .mintBreeze: return String(localized: "background.mintBreeze")
        case .cleanWhite: return String(localized: "background.cleanWhite")
        case .starryNight: return String(localized: "background.starryNight")
        case .neonCyber: return String(localized: "background.neonCyber")
        case .animeSpeedLines: return String(localized: "background.animeSpeedLines")
        case .newYearSunrise: return String(localized: "background.newYearSunrise")
        }
    }
}

// MARK: - 顔解析サマリー

/// 写真解析で判定された特徴のサマリー（ユーザーへの納得感フィードバック用）
struct FaceAnalysisSummary: Equatable, Sendable {
    let detectedFaceCount: Int
    let faceAspectRatio: Double
    let estimatedSmileScore: Double
    let estimatedEyeOpenness: Double
    let suggestedConfig: AvatarConfig

    /// 検出結果の説明テキストリスト（ローカライズ済み）
    var highlights: [String] {
        [
            String(localized: "analysis.summary.faceShape \(suggestedConfig.faceShape.localizedName)"),
            String(localized: "analysis.summary.eyes \(suggestedConfig.eyeStyle.localizedName)"),
            String(localized: "analysis.summary.hairColor \(suggestedConfig.hairColor.localizedName)"),
            String(localized: "analysis.summary.mouth \(suggestedConfig.mouthStyle.localizedName)")
        ]
    }
}
