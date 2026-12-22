import SwiftUI

/// 任意のサイズにスケーリングして高品質なアニメ風キャラクターを描画するキャンバスビュー
struct AvatarCanvasView: View {
    let config: AvatarConfig
    var showWatermark: Bool = false

    private let lineColor = Color(red: 0.22, green: 0.16, blue: 0.16)

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                AvatarBackgroundView(style: config.backgroundStyle)

                // 後ろ髪レイヤー
                BackHairLayer(
                    style: config.hairStyle,
                    color: config.hairColor,
                    lineColor: lineColor,
                    size: size
                )

                // 首・服装レイヤー
                OutfitLayer(
                    outfit: config.outfitStyle,
                    outfitColor: config.outfitColor,
                    skinTone: config.skinTone,
                    lineColor: lineColor,
                    size: size
                )

                // 耳・イヤリング
                EarsLayer(
                    skinTone: config.skinTone,
                    hasEarrings: config.accessoryStyle == .earrings,
                    lineColor: lineColor,
                    size: size
                )

                // 顔輪郭
                FaceShapeLayer(
                    shape: config.faceShape,
                    skinTone: config.skinTone,
                    lineColor: lineColor,
                    size: size
                )

                // チーク
                if config.hasBlush {
                    BlushLayer(size: size)
                }

                // 鼻
                NoseLayer(
                    style: config.noseStyle,
                    skinTone: config.skinTone,
                    lineColor: lineColor,
                    size: size
                )

                // 口
                MouthLayer(
                    style: config.mouthStyle,
                    lineColor: lineColor,
                    size: size
                )

                // 目
                EyesLayer(
                    style: config.eyeStyle,
                    color: config.eyeColor,
                    lineColor: lineColor,
                    size: size
                )

                // 眉
                EyebrowsLayer(
                    style: config.eyebrowStyle,
                    hairColor: config.hairColor,
                    size: size
                )

                // 前髪・サイドヘア＋ツヤ
                FrontHairLayer(
                    style: config.hairStyle,
                    color: config.hairColor,
                    lineColor: lineColor,
                    size: size
                )

                // メガネ・サングラス
                GlassesLayer(
                    style: config.accessoryStyle,
                    lineColor: lineColor,
                    size: size
                )

                if showWatermark {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text("AniMe")
                                .font(.system(size: max(10, size * 0.035), weight: .bold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.horizontal, size * 0.025)
                                .padding(.vertical, size * 0.01)
                                .background(.black.opacity(0.28), in: Capsule())
                                .padding(size * 0.03)
                        }
                    }
                }
            }
            .frame(width: size, height: size)
            .clipped()
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - 背景レイヤー

private struct AvatarBackgroundView: View {
    let style: BackgroundStyle

    var body: some View {
        switch style {
        case .pastelBlue:
            LinearGradient(
                colors: [Color(red: 0.78, green: 0.90, blue: 1.00), Color(red: 0.91, green: 0.96, blue: 1.00)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .overlay(softBokehOverlay(color: .white.opacity(0.45)))

        case .sakura:
            LinearGradient(
                colors: [Color(red: 1.00, green: 0.85, blue: 0.90), Color(red: 1.00, green: 0.95, blue: 0.96)],
                startPoint: .top,
                endPoint: .bottom
            )
            .overlay(softBokehOverlay(color: Color(red: 1.0, green: 0.70, blue: 0.80).opacity(0.35)))

        case .sunset:
            LinearGradient(
                colors: [Color(red: 1.00, green: 0.68, blue: 0.54), Color(red: 1.00, green: 0.89, blue: 0.70)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

        case .mintBreeze:
            LinearGradient(
                colors: [Color(red: 0.72, green: 0.94, blue: 0.88), Color(red: 0.90, green: 0.99, blue: 0.96)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

        case .cleanWhite:
            Color(red: 0.97, green: 0.97, blue: 0.98)

        case .starryNight:
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.08, green: 0.10, blue: 0.28), Color(red: 0.22, green: 0.18, blue: 0.48)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                Canvas { context, size in
                    let stars: [(CGFloat, CGFloat, CGFloat)] = [
                        (0.12, 0.15, 3.5), (0.28, 0.09, 2.2), (0.82, 0.14, 4.0),
                        (0.72, 0.28, 2.5), (0.18, 0.42, 2.0), (0.88, 0.48, 3.2),
                        (0.10, 0.72, 2.8), (0.91, 0.78, 2.4), (0.48, 0.08, 2.0)
                    ]
                    for (nx, ny, r) in stars {
                        let rect = CGRect(
                            x: size.width * nx - r,
                            y: size.height * ny - r,
                            width: r * 2,
                            height: r * 2
                        )
                        context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.85)))
                    }
                }
            }

        case .neonCyber:
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.10, green: 0.05, blue: 0.22), Color(red: 0.05, green: 0.18, blue: 0.30)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Canvas { context, size in
                    let step = size.width / 8
                    var path = Path()
                    for i in 1..<8 {
                        let pos = CGFloat(i) * step
                        path.move(to: CGPoint(x: pos, y: 0))
                        path.addLine(to: CGPoint(x: pos, y: size.height))
                        path.move(to: CGPoint(x: 0, y: pos))
                        path.addLine(to: CGPoint(x: size.width, y: pos))
                    }
                    context.stroke(path, with: .color(Color.cyan.opacity(0.22)), lineWidth: 1)
                }
            }

        case .animeSpeedLines:
            ZStack {
                Color(red: 1.00, green: 0.96, blue: 0.84)
                Canvas { context, size in
                    let center = CGPoint(x: size.width * 0.5, y: size.height * 0.46)
                    let outerR = size.width * 0.85
                    let innerR = size.width * 0.32
                    for i in 0..<36 {
                        let angle = Double(i) * (.pi * 2.0 / 36.0)
                        var line = Path()
                        line.move(to: CGPoint(
                            x: center.x + CGFloat(cos(angle)) * innerR,
                            y: center.y + CGFloat(sin(angle)) * innerR
                        ))
                        line.addLine(to: CGPoint(
                            x: center.x + CGFloat(cos(angle)) * outerR,
                            y: center.y + CGFloat(sin(angle)) * outerR
                        ))
                        context.stroke(
                            line,
                            with: .color(Color(red: 0.96, green: 0.52, blue: 0.36).opacity(0.28)),
                            lineWidth: max(1.5, size.width * 0.006)
                        )
                    }
                }
            }

        case .newYearSunrise:
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 1.00, green: 0.95, blue: 0.88),
                        Color(red: 1.00, green: 0.82, blue: 0.72),
                        Color(red: 0.96, green: 0.38, blue: 0.38)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color(red: 1.00, green: 0.32, blue: 0.28), Color(red: 0.96, green: 0.20, blue: 0.24)],
                                    center: .center,
                                    startRadius: 0,
                                    endRadius: w * 0.28
                                )
                            )
                            .frame(width: w * 0.52, height: w * 0.52)
                            .position(x: w * 0.50, y: h * 0.44)
                            .opacity(0.85)
                        Circle()
                            .fill(Color(red: 1.00, green: 0.86, blue: 0.35).opacity(0.7))
                            .frame(width: w * 0.05)
                            .position(x: w * 0.18, y: h * 0.20)
                        Circle()
                            .fill(Color(red: 1.00, green: 0.86, blue: 0.35).opacity(0.6))
                            .frame(width: w * 0.04)
                            .position(x: w * 0.84, y: h * 0.26)
                    }
                }
            }
        }
    }

    private func softBokehOverlay(color: Color) -> some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: geo.size.width * 0.28)
                    .position(x: geo.size.width * 0.16, y: geo.size.height * 0.18)
                Circle()
                    .fill(color)
                    .frame(width: geo.size.width * 0.18)
                    .position(x: geo.size.width * 0.85, y: geo.size.height * 0.24)
                Circle()
                    .fill(color)
                    .frame(width: geo.size.width * 0.22)
                    .position(x: geo.size.width * 0.82, y: geo.size.height * 0.82)
            }
        }
    }
}

// MARK: - 後ろ髪レイヤー

private struct BackHairLayer: View {
    let style: HairStyle
    let color: HairColor
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let strokeW = max(1.5, size * 0.008)
        ZStack {
            switch style {
            case .longStraight, .himeCut:
                Path { p in
                    p.move(to: CGPoint(x: size * 0.24, y: size * 0.36))
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.20, y: size * 0.95),
                        control: CGPoint(x: size * 0.19, y: size * 0.65)
                    )
                    p.addLine(to: CGPoint(x: size * 0.80, y: size * 0.95))
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.76, y: size * 0.36),
                        control: CGPoint(x: size * 0.81, y: size * 0.65)
                    )
                    p.closeSubpath()
                }
                .fill(color.baseColor)
                .overlay(
                    Path { p in
                        p.move(to: CGPoint(x: size * 0.24, y: size * 0.36))
                        p.addQuadCurve(
                            to: CGPoint(x: size * 0.20, y: size * 0.95),
                            control: CGPoint(x: size * 0.19, y: size * 0.65)
                        )
                        p.move(to: CGPoint(x: size * 0.80, y: size * 0.95))
                        p.addQuadCurve(
                            to: CGPoint(x: size * 0.76, y: size * 0.36),
                            control: CGPoint(x: size * 0.81, y: size * 0.65)
                        )
                    }
                    .stroke(lineColor, lineWidth: strokeW)
                )

            case .sideBun:
                ForEach([-1.0, 1.0], id: \.self) { side in
                    Circle()
                        .fill(color.baseColor)
                        .overlay(Circle().stroke(lineColor, lineWidth: strokeW))
                        .frame(width: size * 0.18, height: size * 0.18)
                        .position(
                            x: size * (0.50 + side * 0.26),
                            y: size * 0.21
                        )
                }

            case .wavyMedium:
                Path { p in
                    p.move(to: CGPoint(x: size * 0.25, y: size * 0.35))
                    p.addCurve(
                        to: CGPoint(x: size * 0.18, y: size * 0.84),
                        control1: CGPoint(x: size * 0.16, y: size * 0.52),
                        control2: CGPoint(x: size * 0.26, y: size * 0.70)
                    )
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.82, y: size * 0.84),
                        control: CGPoint(x: size * 0.50, y: size * 0.90)
                    )
                    p.addCurve(
                        to: CGPoint(x: size * 0.75, y: size * 0.35),
                        control1: CGPoint(x: size * 0.74, y: size * 0.70),
                        control2: CGPoint(x: size * 0.84, y: size * 0.52)
                    )
                    p.closeSubpath()
                }
                .fill(color.baseColor)
                .overlay(
                    Path { p in
                        p.move(to: CGPoint(x: size * 0.25, y: size * 0.35))
                        p.addCurve(
                            to: CGPoint(x: size * 0.18, y: size * 0.84),
                            control1: CGPoint(x: size * 0.16, y: size * 0.52),
                            control2: CGPoint(x: size * 0.26, y: size * 0.70)
                        )
                        p.move(to: CGPoint(x: size * 0.82, y: size * 0.84))
                        p.addCurve(
                            to: CGPoint(x: size * 0.75, y: size * 0.35),
                            control1: CGPoint(x: size * 0.74, y: size * 0.70),
                            control2: CGPoint(x: size * 0.84, y: size * 0.52)
                        )
                    }
                    .stroke(lineColor, lineWidth: strokeW)
                )

            case .bob:
                RoundedRectangle(cornerRadius: size * 0.18)
                    .fill(color.baseColor)
                    .overlay(RoundedRectangle(cornerRadius: size * 0.18).stroke(lineColor, lineWidth: strokeW))
                    .frame(width: size * 0.56, height: size * 0.48)
                    .position(x: size * 0.50, y: size * 0.50)

            case .ponytail:
                Path { p in
                    p.move(to: CGPoint(x: size * 0.62, y: size * 0.24))
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.86, y: size * 0.66),
                        control: CGPoint(x: size * 0.90, y: size * 0.34)
                    )
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.68, y: size * 0.62),
                        control: CGPoint(x: size * 0.76, y: size * 0.74)
                    )
                    p.closeSubpath()
                }
                .fill(color.baseColor)
                .overlay(
                    Path { p in
                        p.move(to: CGPoint(x: size * 0.62, y: size * 0.24))
                        p.addQuadCurve(
                            to: CGPoint(x: size * 0.86, y: size * 0.66),
                            control: CGPoint(x: size * 0.90, y: size * 0.34)
                        )
                    }
                    .stroke(lineColor, lineWidth: strokeW)
                )

            case .twinTails:
                ForEach([-1.0, 1.0], id: \.self) { side in
                    Path { p in
                        let startX = size * (0.50 + side * 0.24)
                        let outerX = size * (0.50 + side * 0.40)
                        let innerX = size * (0.50 + side * 0.27)
                        p.move(to: CGPoint(x: startX, y: size * 0.34))
                        p.addQuadCurve(
                            to: CGPoint(x: outerX, y: size * 0.82),
                            control: CGPoint(x: size * (0.50 + side * 0.44), y: size * 0.55)
                        )
                        p.addQuadCurve(
                            to: CGPoint(x: innerX, y: size * 0.76),
                            control: CGPoint(x: size * (0.50 + side * 0.33), y: size * 0.86)
                        )
                        p.closeSubpath()
                    }
                    .fill(color.baseColor)
                    .overlay(
                        Path { p in
                            let startX = size * (0.50 + side * 0.24)
                            let outerX = size * (0.50 + side * 0.40)
                            p.move(to: CGPoint(x: startX, y: size * 0.34))
                            p.addQuadCurve(
                                to: CGPoint(x: outerX, y: size * 0.82),
                                control: CGPoint(x: size * (0.50 + side * 0.44), y: size * 0.55)
                            )
                        }
                        .stroke(lineColor, lineWidth: strokeW)
                    )
                }

            case .wolf:
                Path { p in
                    p.move(to: CGPoint(x: size * 0.26, y: size * 0.42))
                    p.addLine(to: CGPoint(x: size * 0.20, y: size * 0.74))
                    p.addLine(to: CGPoint(x: size * 0.34, y: size * 0.70))
                    p.addLine(to: CGPoint(x: size * 0.66, y: size * 0.70))
                    p.addLine(to: CGPoint(x: size * 0.80, y: size * 0.74))
                    p.addLine(to: CGPoint(x: size * 0.74, y: size * 0.42))
                    p.closeSubpath()
                }
                .fill(color.baseColor)

            default:
                EmptyView()
            }
        }
    }
}

// MARK: - 首・服装レイヤー

private struct OutfitLayer: View {
    let outfit: OutfitStyle
    let outfitColor: OutfitColor
    let skinTone: SkinTone
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let strokeW = max(1.5, size * 0.008)
        ZStack {
            // 首（小顔バランスでスッキリ細めに）
            RoundedRectangle(cornerRadius: size * 0.035)
                .fill(skinTone.baseColor)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.035)
                        .stroke(lineColor, lineWidth: strokeW * 0.9)
                )
                .frame(width: size * 0.13, height: size * 0.17)
                .position(x: size * 0.50, y: size * 0.74)

            // 顎下のアニメ影
            Path { p in
                p.move(to: CGPoint(x: size * 0.42, y: size * 0.69))
                p.addLine(to: CGPoint(x: size * 0.58, y: size * 0.69))
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.42, y: size * 0.69),
                    control: CGPoint(x: size * 0.50, y: size * 0.76)
                )
                p.closeSubpath()
            }
            .fill(skinTone.shadowColor)

            // 肩・胴体ベース
            Path { p in
                p.move(to: CGPoint(x: size * 0.16, y: size * 1.02))
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.41, y: size * 0.77),
                    control: CGPoint(x: size * 0.22, y: size * 0.80)
                )
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.59, y: size * 0.77),
                    control: CGPoint(x: size * 0.50, y: size * 0.83)
                )
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.84, y: size * 1.02),
                    control: CGPoint(x: size * 0.78, y: size * 0.80)
                )
                p.closeSubpath()
            }
            .fill(outfitColor.color)
            .overlay(
                Path { p in
                    p.move(to: CGPoint(x: size * 0.16, y: size * 1.02))
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.41, y: size * 0.77),
                        control: CGPoint(x: size * 0.22, y: size * 0.80)
                    )
                    p.move(to: CGPoint(x: size * 0.59, y: size * 0.77))
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.84, y: size * 1.02),
                        control: CGPoint(x: size * 0.78, y: size * 0.80)
                    )
                }
                .stroke(lineColor, lineWidth: strokeW)
            )

            // 服スタイル別のディテール
            switch outfit {
            case .hoodie:
                // フード紐
                ForEach([-1.0, 1.0], id: \.self) { side in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.9))
                        .frame(width: size * 0.014, height: size * 0.11)
                        .position(x: size * (0.50 + side * 0.055), y: size * 0.88)
                }
            case .blazer:
                // 白シャツVネック＋ネクタイ
                Path { p in
                    p.move(to: CGPoint(x: size * 0.42, y: size * 0.77))
                    p.addLine(to: CGPoint(x: size * 0.50, y: size * 0.94))
                    p.addLine(to: CGPoint(x: size * 0.58, y: size * 0.77))
                    p.closeSubpath()
                }
                .fill(.white)
                Path { p in
                    p.move(to: CGPoint(x: size * 0.48, y: size * 0.81))
                    p.addLine(to: CGPoint(x: size * 0.52, y: size * 0.81))
                    p.addLine(to: CGPoint(x: size * 0.515, y: size * 0.96))
                    p.addLine(to: CGPoint(x: size * 0.485, y: size * 0.96))
                    p.closeSubpath()
                }
                .fill(Color(red: 0.78, green: 0.22, blue: 0.28))
            case .collaredShirt:
                Path { p in
                    p.move(to: CGPoint(x: size * 0.41, y: size * 0.77))
                    p.addLine(to: CGPoint(x: size * 0.47, y: size * 0.85))
                    p.addLine(to: CGPoint(x: size * 0.50, y: size * 0.81))
                    p.addLine(to: CGPoint(x: size * 0.53, y: size * 0.85))
                    p.addLine(to: CGPoint(x: size * 0.59, y: size * 0.77))
                }
                .stroke(.white.opacity(0.95), lineWidth: strokeW * 1.4)
            case .knit:
                RoundedRectangle(cornerRadius: size * 0.03)
                    .stroke(.white.opacity(0.35), lineWidth: strokeW)
                    .frame(width: size * 0.22, height: size * 0.08)
                    .position(x: size * 0.50, y: size * 0.80)
            case .tShirt:
                Path { p in
                    p.move(to: CGPoint(x: size * 0.41, y: size * 0.77))
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.59, y: size * 0.77),
                        control: CGPoint(x: size * 0.50, y: size * 0.86)
                    )
                }
                .stroke(.white.opacity(0.85), lineWidth: strokeW * 1.2)
            case .kimono:
                // 和風合わせ襟（右前）＋半襟
                ZStack {
                    Path { p in
                        p.move(to: CGPoint(x: size * 0.41, y: size * 0.77))
                        p.addLine(to: CGPoint(x: size * 0.56, y: size * 1.00))
                        p.move(to: CGPoint(x: size * 0.59, y: size * 0.77))
                        p.addLine(to: CGPoint(x: size * 0.48, y: size * 0.90))
                    }
                    .stroke(.white.opacity(0.95), style: StrokeStyle(lineWidth: strokeW * 2.2, lineCap: .round))
                    Path { p in
                        p.move(to: CGPoint(x: size * 0.41, y: size * 0.77))
                        p.addLine(to: CGPoint(x: size * 0.56, y: size * 1.00))
                    }
                    .stroke(lineColor, lineWidth: strokeW * 0.8)
                }
            }
        }
    }
}

// MARK: - 耳・イヤリング

private struct EarsLayer: View {
    let skinTone: SkinTone
    let hasEarrings: Bool
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let strokeW = max(1.4, size * 0.007)
        ForEach([-1.0, 1.0], id: \.self) { side in
            let earX = size * (0.50 + side * 0.225)
            let earY = size * 0.52
            ZStack {
                Ellipse()
                    .fill(skinTone.baseColor)
                    .overlay(Ellipse().stroke(lineColor, lineWidth: strokeW))
                    .frame(width: size * 0.075, height: size * 0.105)
                    .position(x: earX, y: earY)

                if hasEarrings {
                    Circle()
                        .fill(Color(red: 1.0, green: 0.84, blue: 0.30))
                        .overlay(Circle().stroke(lineColor, lineWidth: strokeW * 0.7))
                        .frame(width: size * 0.028, height: size * 0.028)
                        .position(x: earX, y: earY + size * 0.055)
                }
            }
        }
    }
}

// MARK: - 顔輪郭

private struct FaceShapeLayer: View {
    let shape: FaceShape
    let skinTone: SkinTone
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let strokeW = max(1.6, size * 0.008)
        let path = facePath(in: size)
        path
            .fill(skinTone.baseColor)
            .overlay(path.stroke(lineColor, lineWidth: strokeW))
    }

    private func facePath(in s: CGFloat) -> Path {
        let widthFactor: CGFloat
        let chinY: CGFloat
        let jawPinch: CGFloat

        switch shape {
        case .oval:
            widthFactor = 0.225; chinY = 0.715; jawPinch = 0.165
        case .round:
            widthFactor = 0.245; chinY = 0.700; jawPinch = 0.185
        case .sharp:
            widthFactor = 0.215; chinY = 0.730; jawPinch = 0.135
        case .long:
            widthFactor = 0.205; chinY = 0.740; jawPinch = 0.155
        case .soft:
            widthFactor = 0.235; chinY = 0.710; jawPinch = 0.175
        }

        return Path { p in
            p.move(to: CGPoint(x: s * 0.50, y: s * 0.23))
            p.addCurve(
                to: CGPoint(x: s * (0.50 + widthFactor), y: s * 0.49),
                control1: CGPoint(x: s * (0.50 + widthFactor * 0.92), y: s * 0.23),
                control2: CGPoint(x: s * (0.50 + widthFactor), y: s * 0.35)
            )
            p.addCurve(
                to: CGPoint(x: s * 0.50, y: s * chinY),
                control1: CGPoint(x: s * (0.50 + jawPinch), y: s * 0.64),
                control2: CGPoint(x: s * 0.56, y: s * chinY)
            )
            p.addCurve(
                to: CGPoint(x: s * (0.50 - widthFactor), y: s * 0.49),
                control1: CGPoint(x: s * 0.44, y: s * chinY),
                control2: CGPoint(x: s * (0.50 - jawPinch), y: s * 0.64)
            )
            p.addCurve(
                to: CGPoint(x: s * 0.50, y: s * 0.23),
                control1: CGPoint(x: s * (0.50 - widthFactor), y: s * 0.35),
                control2: CGPoint(x: s * (0.50 - widthFactor * 0.92), y: s * 0.23)
            )
            p.closeSubpath()
        }
    }
}

// MARK: - チーク

private struct BlushLayer: View {
    let size: CGFloat

    var body: some View {
        ForEach([-1.0, 1.0], id: \.self) { side in
            let cx = size * (0.50 + side * 0.155)
            let cy = size * 0.562
            ZStack {
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 1.0, green: 0.48, blue: 0.60).opacity(0.42),
                                Color(red: 1.0, green: 0.62, blue: 0.72).opacity(0.0)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: size * 0.062
                        )
                    )
                    .frame(width: size * 0.125, height: size * 0.065)
                    .position(x: cx, y: cy)

                // 可愛いアニメ風のツヤ点（光沢）
                Circle()
                    .fill(Color.white.opacity(0.65))
                    .frame(width: size * 0.013, height: size * 0.013)
                    .position(x: cx + side * size * 0.018, y: cy - size * 0.008)
            }
        }
    }
}

// MARK: - 鼻

private struct NoseLayer: View {
    let style: NoseStyle
    let skinTone: SkinTone
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let strokeW = max(1.2, size * 0.006)
        switch style {
        case .dot:
            Circle()
                .fill(lineColor.opacity(0.75))
                .frame(width: size * 0.012, height: size * 0.012)
                .position(x: size * 0.50, y: size * 0.565)
        case .slash:
            Path { p in
                p.move(to: CGPoint(x: size * 0.502, y: size * 0.535))
                p.addLine(to: CGPoint(x: size * 0.492, y: size * 0.570))
            }
            .stroke(lineColor.opacity(0.75), style: StrokeStyle(lineWidth: strokeW, lineCap: .round))
        case .softShadow:
            Path { p in
                p.move(to: CGPoint(x: size * 0.50, y: size * 0.53))
                p.addLine(to: CGPoint(x: size * 0.515, y: size * 0.568))
                p.addLine(to: CGPoint(x: size * 0.492, y: size * 0.570))
                p.closeSubpath()
            }
            .fill(skinTone.shadowColor)
        case .minimal:
            Path { p in
                p.move(to: CGPoint(x: size * 0.493, y: size * 0.568))
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.507, y: size * 0.568),
                    control: CGPoint(x: size * 0.50, y: size * 0.576)
                )
            }
            .stroke(lineColor.opacity(0.65), style: StrokeStyle(lineWidth: strokeW, lineCap: .round))
        }
    }
}

// MARK: - 口

private struct MouthLayer: View {
    let style: MouthStyle
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let strokeW = max(1.5, size * 0.0075)
        switch style {
        case .smile:
            Path { p in
                p.move(to: CGPoint(x: size * 0.445, y: size * 0.625))
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.555, y: size * 0.625),
                    control: CGPoint(x: size * 0.50, y: size * 0.655)
                )
            }
            .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW, lineCap: .round))

        case .grin:
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: size * 0.435, y: size * 0.618))
                    p.addLine(to: CGPoint(x: size * 0.565, y: size * 0.618))
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.435, y: size * 0.618),
                        control: CGPoint(x: size * 0.50, y: size * 0.688)
                    )
                    p.closeSubpath()
                }
                .fill(Color(red: 0.86, green: 0.34, blue: 0.40))
                .overlay(
                    Path { p in
                        p.move(to: CGPoint(x: size * 0.435, y: size * 0.618))
                        p.addLine(to: CGPoint(x: size * 0.565, y: size * 0.618))
                        p.addQuadCurve(
                            to: CGPoint(x: size * 0.435, y: size * 0.618),
                            control: CGPoint(x: size * 0.50, y: size * 0.688)
                        )
                        p.closeSubpath()
                    }
                    .stroke(lineColor, lineWidth: strokeW)
                )
            }

        case .calm:
            Path { p in
                p.move(to: CGPoint(x: size * 0.460, y: size * 0.630))
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.540, y: size * 0.628),
                    control: CGPoint(x: size * 0.50, y: size * 0.636)
                )
            }
            .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW, lineCap: .round))

        case .pout:
            Path { p in
                p.move(to: CGPoint(x: size * 0.475, y: size * 0.635))
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.525, y: size * 0.635),
                    control: CGPoint(x: size * 0.50, y: size * 0.622)
                )
            }
            .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW, lineCap: .round))

        case .surprised:
            Ellipse()
                .fill(Color(red: 0.86, green: 0.36, blue: 0.42))
                .overlay(Ellipse().stroke(lineColor, lineWidth: strokeW))
                .frame(width: size * 0.042, height: size * 0.052)
                .position(x: size * 0.50, y: size * 0.635)

        case .cat:
            Path { p in
                p.move(to: CGPoint(x: size * 0.445, y: size * 0.625))
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.50, y: size * 0.628),
                    control: CGPoint(x: size * 0.472, y: size * 0.648)
                )
                p.addQuadCurve(
                    to: CGPoint(x: size * 0.555, y: size * 0.625),
                    control: CGPoint(x: size * 0.528, y: size * 0.648)
                )
            }
            .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - 目レイヤー（アニメ塗りハイライト付き）

private struct EyesLayer: View {
    let style: EyeStyle
    let color: EyeColor
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        ZStack {
            SingleAnimeEye(
                isLeft: true,
                style: style,
                color: color,
                lineColor: lineColor,
                size: size
            )
            SingleAnimeEye(
                isLeft: false,
                style: style,
                color: color,
                lineColor: lineColor,
                size: size
            )
        }
    }
}

private struct SingleAnimeEye: View {
    let isLeft: Bool
    let style: EyeStyle
    let color: EyeColor
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let centerX = size * (isLeft ? 0.388 : 0.612)
        let centerY = size * 0.490
        let strokeW = max(1.6, size * 0.0085)

        if style == .wink && !isLeft {
            // 右目ウィンク
            Path { p in
                p.move(to: CGPoint(x: centerX - size * 0.048, y: centerY + size * 0.005))
                p.addQuadCurve(
                    to: CGPoint(x: centerX + size * 0.048, y: centerY + size * 0.005),
                    control: CGPoint(x: centerX, y: centerY - size * 0.032)
                )
            }
            .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW * 1.35, lineCap: .round))
        } else {
            let eyeHeight: CGFloat = {
                switch style {
                case .bright, .sparkle, .wink: return size * 0.118
                case .gentle: return size * 0.110
                case .cat: return size * 0.105
                case .cool: return size * 0.086
                }
            }()
            let eyeWidth = size * 0.112
            let slantAngle: Angle = {
                let sign: Double = isLeft ? 1 : -1
                switch style {
                case .cat: return .degrees(sign * -8)
                case .gentle: return .degrees(sign * 7)
                default: return .zero
                }
            }()
            let outerSign: CGFloat = isLeft ? -1 : 1

            ZStack {
                // 白目（上部にごく淡い影を入れてうるうる立体感）
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.88, green: 0.86, blue: 0.94),
                                .white,
                                .white
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: eyeWidth, height: eyeHeight)

                // 虹彩グラデーション（3層で宝石のような輝き）
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [
                                lineColor.opacity(0.92),
                                color.color,
                                color.highlightColor
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: eyeWidth * 0.72, height: eyeHeight * 0.88)
                    .offset(y: eyeHeight * 0.02)

                // 下部の三日月反射光
                Ellipse()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.0), color.highlightColor.opacity(0.9)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: eyeWidth * 0.50, height: eyeHeight * 0.28)
                    .offset(y: eyeHeight * 0.24)

                // 瞳孔
                Ellipse()
                    .fill(lineColor.opacity(0.92))
                    .frame(width: eyeWidth * 0.34, height: eyeHeight * 0.42)
                    .offset(y: -eyeHeight * 0.03)

                // アニメ風大小ハイライト
                Circle()
                    .fill(.white)
                    .frame(width: eyeWidth * 0.27, height: eyeWidth * 0.27)
                    .offset(x: -eyeWidth * 0.16, y: -eyeHeight * 0.20)

                Circle()
                    .fill(.white.opacity(0.92))
                    .frame(width: eyeWidth * 0.12, height: eyeWidth * 0.12)
                    .offset(x: eyeWidth * 0.16, y: eyeHeight * 0.19)

                Circle()
                    .fill(.white.opacity(0.75))
                    .frame(width: eyeWidth * 0.075, height: eyeWidth * 0.075)
                    .offset(x: eyeWidth * 0.02, y: -eyeHeight * 0.27)

                if style == .sparkle {
                    Image(systemName: "sparkle")
                        .font(.system(size: eyeWidth * 0.26, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(x: eyeWidth * 0.18, y: -eyeHeight * 0.12)
                }

                // 上まつ毛＆目尻アイライン（相対座標で確実に中央配置）
                Path { p in
                    let w = eyeWidth
                    let h = eyeHeight
                    let startX = isLeft ? w * -0.06 : w * 0.02
                    let endX = isLeft ? w * 0.98 : w * 1.06
                    p.move(to: CGPoint(x: startX, y: h * 0.34))
                    p.addQuadCurve(
                        to: CGPoint(x: endX, y: h * 0.34),
                        control: CGPoint(x: w * 0.50, y: h * -0.06)
                    )
                    // 目尻のキュッとしたハネ
                    let flickStartX = isLeft ? w * -0.04 : w * 1.04
                    let flickTipX = isLeft ? w * -0.14 : w * 1.14
                    p.move(to: CGPoint(x: flickStartX, y: h * 0.32))
                    p.addLine(to: CGPoint(x: flickTipX, y: h * 0.22))
                }
                .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW * 2.1, lineCap: .round, lineJoin: .round))
                .frame(width: eyeWidth, height: eyeHeight)

                // 二重ライン
                Path { p in
                    p.move(to: CGPoint(x: eyeWidth * 0.18, y: eyeHeight * -0.05))
                    p.addQuadCurve(
                        to: CGPoint(x: eyeWidth * 0.82, y: eyeHeight * -0.05),
                        control: CGPoint(x: eyeWidth * 0.50, y: eyeHeight * -0.16)
                    )
                }
                .stroke(lineColor.opacity(0.35), style: StrokeStyle(lineWidth: strokeW * 0.7, lineCap: .round))
                .frame(width: eyeWidth, height: eyeHeight)

                // さりげない下まつ毛ライン
                Path { p in
                    p.move(to: CGPoint(x: eyeWidth * (0.50 + outerSign * 0.10), y: eyeHeight * 0.97))
                    p.addQuadCurve(
                        to: CGPoint(x: eyeWidth * (0.50 + outerSign * 0.32), y: eyeHeight * 0.91),
                        control: CGPoint(x: eyeWidth * (0.50 + outerSign * 0.22), y: eyeHeight * 0.98)
                    )
                }
                .stroke(lineColor.opacity(0.42), style: StrokeStyle(lineWidth: strokeW * 0.75, lineCap: .round))
                .frame(width: eyeWidth, height: eyeHeight)
            }
            .rotationEffect(slantAngle)
            .position(x: centerX, y: centerY)
        }
    }
}

// MARK: - 眉レイヤー

private struct EyebrowsLayer: View {
    let style: EyebrowStyle
    let hairColor: HairColor
    let size: CGFloat

    var body: some View {
        let strokeW: CGFloat = {
            let base = max(1.4, size * 0.007)
            switch style {
            case .bold: return base * 1.8
            case .thin: return base * 0.75
            default: return base * 1.15
            }
        }()

        ForEach([-1.0, 1.0], id: \.self) { side in
            let cx = size * (0.50 + side * 0.112)
            let cy = size * 0.415
            let halfW = size * 0.048
            let innerLift: CGFloat = {
                switch style {
                case .sharp: return size * 0.010
                case .gentle: return -size * 0.010
                default: return 0
                }
            }()

            Path { p in
                p.move(to: CGPoint(x: cx - side * halfW, y: cy + innerLift))
                p.addQuadCurve(
                    to: CGPoint(x: cx + side * halfW, y: cy - innerLift),
                    control: CGPoint(x: cx, y: cy - size * 0.018)
                )
            }
            .stroke(hairColor.baseColor, style: StrokeStyle(lineWidth: strokeW, lineCap: .round))
        }
    }
}

// MARK: - 前髪・トップヘアレイヤー

private struct FrontHairLayer: View {
    let style: HairStyle
    let color: HairColor
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let strokeW = max(1.5, size * 0.008)
        let hairGradient = LinearGradient(
            colors: [
                color.highlightColor.opacity(0.95),
                color.baseColor,
                color.baseColor
            ],
            startPoint: .top,
            endPoint: .bottom
        )

        ZStack {
            // 小顔に見せる両サイドのふわっと後れ毛・もみあげ
            ForEach([-1.0, 1.0], id: \.self) { side in
                Path { p in
                    let outerX = size * (0.50 + side * 0.285)
                    let innerX = size * (0.50 + side * 0.215)
                    let tipX = size * (0.50 + side * (style == .himeCut ? 0.225 : 0.205))
                    let tipY = size * (style == .himeCut ? 0.69 : 0.64)
                    p.move(to: CGPoint(x: outerX, y: size * 0.36))
                    p.addQuadCurve(
                        to: CGPoint(x: tipX, y: tipY),
                        control: CGPoint(x: size * (0.50 + side * 0.295), y: size * 0.56)
                    )
                    if style == .himeCut {
                        p.addLine(to: CGPoint(x: size * (0.50 + side * 0.19), y: tipY))
                    }
                    p.addQuadCurve(
                        to: CGPoint(x: innerX, y: size * 0.36),
                        control: CGPoint(x: size * (0.50 + side * 0.21), y: size * 0.54)
                    )
                    p.closeSubpath()
                }
                .fill(hairGradient)
                .overlay(
                    Path { p in
                        let outerX = size * (0.50 + side * 0.285)
                        let tipX = size * (0.50 + side * (style == .himeCut ? 0.225 : 0.205))
                        let tipY = size * (style == .himeCut ? 0.69 : 0.64)
                        p.move(to: CGPoint(x: outerX, y: size * 0.36))
                        p.addQuadCurve(
                            to: CGPoint(x: tipX, y: tipY),
                            control: CGPoint(x: size * (0.50 + side * 0.295), y: size * 0.56)
                        )
                    }
                    .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW * 0.9, lineCap: .round))
                )
            }

            // 頭頂部ベース＆前髪シルエット
            let frontHairPath = Path { p in
                p.move(to: CGPoint(x: size * 0.215, y: size * 0.45))
                p.addCurve(
                    to: CGPoint(x: size * 0.50, y: size * 0.145),
                    control1: CGPoint(x: size * 0.19, y: size * 0.23),
                    control2: CGPoint(x: size * 0.34, y: size * 0.14)
                )
                p.addCurve(
                    to: CGPoint(x: size * 0.785, y: size * 0.45),
                    control1: CGPoint(x: size * 0.66, y: size * 0.14),
                    control2: CGPoint(x: size * 0.81, y: size * 0.23)
                )

                // スタイル別の軽やかなアニメ前髪
                switch style {
                case .mash, .bob, .himeCut:
                    p.addQuadCurve(to: CGPoint(x: size * 0.68, y: size * 0.39), control: CGPoint(x: size * 0.75, y: size * 0.42))
                    p.addQuadCurve(to: CGPoint(x: size * 0.61, y: size * 0.43), control: CGPoint(x: size * 0.64, y: size * 0.38))
                    p.addQuadCurve(to: CGPoint(x: size * 0.54, y: size * 0.40), control: CGPoint(x: size * 0.57, y: size * 0.43))
                    p.addQuadCurve(to: CGPoint(x: size * 0.48, y: size * 0.435), control: CGPoint(x: size * 0.51, y: size * 0.38))
                    p.addQuadCurve(to: CGPoint(x: size * 0.40, y: size * 0.40), control: CGPoint(x: size * 0.44, y: size * 0.43))
                    p.addQuadCurve(to: CGPoint(x: size * 0.32, y: size * 0.42), control: CGPoint(x: size * 0.36, y: size * 0.38))
                    p.addQuadCurve(to: CGPoint(x: size * 0.215, y: size * 0.45), control: CGPoint(x: size * 0.26, y: size * 0.43))
                case .centerPart:
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.50, y: size * 0.26),
                        control: CGPoint(x: size * 0.65, y: size * 0.42)
                    )
                    p.addQuadCurve(
                        to: CGPoint(x: size * 0.215, y: size * 0.45),
                        control: CGPoint(x: size * 0.35, y: size * 0.42)
                    )
                case .spikyShort:
                    p.addLine(to: CGPoint(x: size * 0.67, y: size * 0.34))
                    p.addLine(to: CGPoint(x: size * 0.59, y: size * 0.425))
                    p.addLine(to: CGPoint(x: size * 0.51, y: size * 0.31))
                    p.addLine(to: CGPoint(x: size * 0.43, y: size * 0.43))
                    p.addLine(to: CGPoint(x: size * 0.34, y: size * 0.34))
                    p.addLine(to: CGPoint(x: size * 0.215, y: size * 0.45))
                default:
                    // 立体感のあるソフトな5束アニメ前髪
                    p.addQuadCurve(to: CGPoint(x: size * 0.69, y: size * 0.39), control: CGPoint(x: size * 0.74, y: size * 0.46))
                    p.addQuadCurve(to: CGPoint(x: size * 0.59, y: size * 0.44), control: CGPoint(x: size * 0.64, y: size * 0.36))
                    p.addQuadCurve(to: CGPoint(x: size * 0.49, y: size * 0.455), control: CGPoint(x: size * 0.54, y: size * 0.32))
                    p.addQuadCurve(to: CGPoint(x: size * 0.38, y: size * 0.435), control: CGPoint(x: size * 0.43, y: size * 0.33))
                    p.addQuadCurve(to: CGPoint(x: size * 0.29, y: size * 0.40), control: CGPoint(x: size * 0.33, y: size * 0.35))
                    p.addQuadCurve(to: CGPoint(x: size * 0.215, y: size * 0.45), control: CGPoint(x: size * 0.25, y: size * 0.45))
                }
                p.closeSubpath()
            }

            frontHairPath
                .fill(hairGradient)
                .overlay(
                    frontHairPath
                        .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW * 0.9, lineCap: .round, lineJoin: .round))
                )

            // ふわっと可愛いアニメ風の天使の輪ハイライト（破線ではなく滑らかな光沢）
            ForEach([0.33, 0.46, 0.60], id: \.self) { centerFrac in
                let widthFrac: CGFloat = centerFrac == 0.46 ? 0.052 : 0.036
                Ellipse()
                    .fill(color.highlightColor.opacity(0.68))
                    .frame(width: size * widthFrac * 2.1, height: size * 0.036)
                    .rotationEffect(.degrees(centerFrac < 0.45 ? -10 : (centerFrac > 0.55 ? 10 : 0)))
                    .position(x: size * centerFrac, y: size * 0.275)
            }

            // 頭頂部の可愛いアホ毛ワンポイント
            Path { p in
                p.move(to: CGPoint(x: size * 0.495, y: size * 0.15))
                p.addCurve(
                    to: CGPoint(x: size * 0.555, y: size * 0.095),
                    control1: CGPoint(x: size * 0.47, y: size * 0.095),
                    control2: CGPoint(x: size * 0.525, y: size * 0.085)
                )
            }
            .stroke(color.baseColor, style: StrokeStyle(lineWidth: max(2.2, size * 0.015), lineCap: .round))
        }
    }
}

// MARK: - メガネ・サングラスレイヤー

private struct GlassesLayer: View {
    let style: AccessoryStyle
    let lineColor: Color
    let size: CGFloat

    var body: some View {
        let strokeW = max(1.6, size * 0.008)
        switch style {
        case .none, .earrings:
            EmptyView()
        case .roundGlasses:
            glassesFrame(isRound: true, frameColor: lineColor, lensFill: .clear, strokeW: strokeW)
        case .squareGlasses:
            glassesFrame(isRound: false, frameColor: Color(red: 0.32, green: 0.36, blue: 0.44), lensFill: .clear, strokeW: strokeW)
        case .darkRimGlasses:
            glassesFrame(isRound: false, frameColor: .black, lensFill: .clear, strokeW: strokeW * 1.7)
        case .sunglasses:
            glassesFrame(isRound: false, frameColor: .black, lensFill: Color.black.opacity(0.76), strokeW: strokeW * 1.4)
        case .catEars:
            ForEach([-1.0, 1.0], id: \.self) { side in
                let baseOuterX = size * (0.50 + side * 0.24)
                let baseInnerX = size * (0.50 + side * 0.08)
                let tipX = size * (0.50 + side * 0.21)
                let baseY = size * 0.23
                let tipY = size * 0.09
                ZStack {
                    Path { p in
                        p.move(to: CGPoint(x: baseOuterX, y: baseY))
                        p.addLine(to: CGPoint(x: tipX, y: tipY))
                        p.addLine(to: CGPoint(x: baseInnerX, y: size * 0.19))
                        p.closeSubpath()
                    }
                    .fill(Color(red: 0.22, green: 0.18, blue: 0.24))
                    .overlay(
                        Path { p in
                            p.move(to: CGPoint(x: baseOuterX, y: baseY))
                            p.addLine(to: CGPoint(x: tipX, y: tipY))
                            p.addLine(to: CGPoint(x: baseInnerX, y: size * 0.19))
                            p.closeSubpath()
                        }
                        .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW, lineJoin: .round))
                    )
                    Path { p in
                        p.move(to: CGPoint(x: size * (0.50 + side * 0.21), y: size * 0.21))
                        p.addLine(to: CGPoint(x: size * (0.50 + side * 0.20), y: size * 0.13))
                        p.addLine(to: CGPoint(x: size * (0.50 + side * 0.12), y: size * 0.19))
                        p.closeSubpath()
                    }
                    .fill(Color(red: 1.00, green: 0.68, blue: 0.78))
                }
            }
        case .ribbon:
            ZStack {
                let cx = size * 0.70
                let cy = size * 0.22
                Path { p in
                    p.move(to: CGPoint(x: cx, y: cy))
                    p.addLine(to: CGPoint(x: cx - size * 0.075, y: cy - size * 0.045))
                    p.addLine(to: CGPoint(x: cx - size * 0.065, y: cy + size * 0.045))
                    p.closeSubpath()
                    p.move(to: CGPoint(x: cx, y: cy))
                    p.addLine(to: CGPoint(x: cx + size * 0.075, y: cy - size * 0.045))
                    p.addLine(to: CGPoint(x: cx + size * 0.065, y: cy + size * 0.045))
                    p.closeSubpath()
                }
                .fill(Color(red: 0.96, green: 0.34, blue: 0.50))
                .overlay(
                    Path { p in
                        p.move(to: CGPoint(x: cx, y: cy))
                        p.addLine(to: CGPoint(x: cx - size * 0.075, y: cy - size * 0.045))
                        p.addLine(to: CGPoint(x: cx - size * 0.065, y: cy + size * 0.045))
                        p.closeSubpath()
                        p.move(to: CGPoint(x: cx, y: cy))
                        p.addLine(to: CGPoint(x: cx + size * 0.075, y: cy - size * 0.045))
                        p.addLine(to: CGPoint(x: cx + size * 0.065, y: cy + size * 0.045))
                        p.closeSubpath()
                    }
                    .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW * 0.9, lineJoin: .round))
                )
                Circle()
                    .fill(Color(red: 1.00, green: 0.54, blue: 0.66))
                    .overlay(Circle().stroke(lineColor, lineWidth: strokeW * 0.8))
                    .frame(width: size * 0.036, height: size * 0.036)
                    .position(x: cx, y: cy)
            }
        case .newYearHairpin:
            ZStack {
                let cx = size * 0.72
                let cy = size * 0.25
                // 金色のさがり飾り
                ForEach([-1, 0, 1], id: \.self) { idx in
                    Path { p in
                        let startX = cx + CGFloat(idx) * size * 0.015
                        p.move(to: CGPoint(x: startX, y: cy + size * 0.02))
                        p.addLine(to: CGPoint(x: startX + size * 0.01, y: cy + size * 0.11))
                    }
                    .stroke(Color(red: 0.96, green: 0.76, blue: 0.24), style: StrokeStyle(lineWidth: strokeW * 1.1, lineCap: .round))
                }
                // 紅梅の花びら
                ForEach(0..<5, id: \.self) { i in
                    let angle = Double(i) * (.pi * 2.0 / 5.0)
                    Circle()
                        .fill(Color(red: 0.96, green: 0.26, blue: 0.38))
                        .overlay(Circle().stroke(lineColor, lineWidth: strokeW * 0.6))
                        .frame(width: size * 0.042, height: size * 0.042)
                        .position(
                            x: cx + CGFloat(cos(angle)) * size * 0.028,
                            y: cy + CGFloat(sin(angle)) * size * 0.028
                        )
                }
                Circle()
                    .fill(Color(red: 1.00, green: 0.86, blue: 0.30))
                    .frame(width: size * 0.028, height: size * 0.028)
                    .position(x: cx, y: cy)
            }
        case .festiveCrown:
            ZStack {
                Path { p in
                    let baseY = size * 0.185
                    let leftX = size * 0.39
                    let rightX = size * 0.61
                    p.move(to: CGPoint(x: leftX, y: baseY))
                    p.addLine(to: CGPoint(x: leftX + size * 0.015, y: baseY - size * 0.075))
                    p.addLine(to: CGPoint(x: size * 0.455, y: baseY - size * 0.035))
                    p.addLine(to: CGPoint(x: size * 0.50, y: baseY - size * 0.095))
                    p.addLine(to: CGPoint(x: size * 0.545, y: baseY - size * 0.035))
                    p.addLine(to: CGPoint(x: rightX - size * 0.015, y: baseY - size * 0.075))
                    p.addLine(to: CGPoint(x: rightX, y: baseY))
                    p.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [Color(red: 1.00, green: 0.86, blue: 0.28), Color(red: 0.94, green: 0.66, blue: 0.14)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    Path { p in
                        let baseY = size * 0.185
                        let leftX = size * 0.39
                        let rightX = size * 0.61
                        p.move(to: CGPoint(x: leftX, y: baseY))
                        p.addLine(to: CGPoint(x: leftX + size * 0.015, y: baseY - size * 0.075))
                        p.addLine(to: CGPoint(x: size * 0.455, y: baseY - size * 0.035))
                        p.addLine(to: CGPoint(x: size * 0.50, y: baseY - size * 0.095))
                        p.addLine(to: CGPoint(x: size * 0.545, y: baseY - size * 0.035))
                        p.addLine(to: CGPoint(x: rightX - size * 0.015, y: baseY - size * 0.075))
                        p.addLine(to: CGPoint(x: rightX, y: baseY))
                        p.closeSubpath()
                    }
                    .stroke(lineColor, style: StrokeStyle(lineWidth: strokeW, lineJoin: .round))
                )
                Circle()
                    .fill(Color(red: 0.95, green: 0.25, blue: 0.35))
                    .frame(width: size * 0.026, height: size * 0.026)
                    .position(x: size * 0.50, y: size * 0.155)
            }
        }
    }

    private func glassesFrame(
        isRound: Bool,
        frameColor: Color,
        lensFill: Color,
        strokeW: CGFloat
    ) -> some View {
        let lensW = size * 0.145
        let lensH = isRound ? size * 0.145 : size * 0.115
        let y = size * 0.490
        let leftX = size * 0.388
        let rightX = size * 0.612

        return ZStack {
            // ブリッジ
            Path { p in
                p.move(to: CGPoint(x: leftX + lensW * 0.5, y: y - lensH * 0.1))
                p.addQuadCurve(
                    to: CGPoint(x: rightX - lensW * 0.5, y: y - lensH * 0.1),
                    control: CGPoint(x: size * 0.50, y: y - lensH * 0.25)
                )
            }
            .stroke(frameColor, lineWidth: strokeW)

            ForEach([leftX, rightX], id: \.self) { cx in
                RoundedRectangle(cornerRadius: isRound ? lensW * 0.5 : size * 0.025)
                    .fill(lensFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: isRound ? lensW * 0.5 : size * 0.025)
                            .stroke(frameColor, lineWidth: strokeW)
                    )
                    .frame(width: lensW, height: lensH)
                    .position(x: cx, y: y)
            }
        }
    }
}
