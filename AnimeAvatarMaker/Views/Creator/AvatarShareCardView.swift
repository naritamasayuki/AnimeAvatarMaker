import SwiftUI

/// SNS（X / Instagram / LINE 等）での拡散・プロフィール共有に最適な 4:5 シェアカードビュー
struct AvatarShareCardView: View {
    let config: AvatarConfig
    let title: String
    var showWatermark: Bool = true

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.42, green: 0.39, blue: 0.95),
                    Color(red: 0.78, green: 0.42, blue: 0.88),
                    Color(red: 1.00, green: 0.54, blue: 0.66)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 32) {
                HStack {
                    Text(String(localized: "shareCard.badge"))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(.white.opacity(0.22), in: Capsule())
                    Spacer()
                }

                AvatarCanvasView(config: config, showWatermark: false)
                    .frame(width: 780, height: 780)
                    .clipShape(RoundedRectangle(cornerRadius: 56))
                    .overlay(
                        RoundedRectangle(cornerRadius: 56)
                            .stroke(.white.opacity(0.9), lineWidth: 14)
                    )
                    .shadow(color: .black.opacity(0.22), radius: 28, y: 14)

                VStack(spacing: 16) {
                    Text(title.isEmpty ? String(localized: "avatar.defaultName") : title)
                        .font(.system(size: 48, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    HStack(spacing: 16) {
                        tagChip(config.hairStyle.localizedName)
                        tagChip(config.eyeStyle.localizedName)
                        tagChip(config.outfitStyle.localizedName)
                    }
                }

                Spacer(minLength: 0)

                if showWatermark {
                    Text(String(localized: "shareCard.footer"))
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            .padding(64)
        }
        .frame(width: 1080, height: 1350)
    }

    private func tagChip(_ text: String) -> some View {
        Text("#\(text)")
            .font(.system(size: 28, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .padding(.vertical, 10)
            .background(.black.opacity(0.22), in: Capsule())
    }
}
