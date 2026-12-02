import SwiftUI

/// カスタマイズパネルのカテゴリ
enum CustomizationCategory: String, CaseIterable, Identifiable {
    case hair
    case eyes
    case face
    case mouthAndBrow
    case outfitAndAccessories
    case background

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .hair: return String(localized: "category.hair")
        case .eyes: return String(localized: "category.eyes")
        case .face: return String(localized: "category.face")
        case .mouthAndBrow: return String(localized: "category.mouthAndBrow")
        case .outfitAndAccessories: return String(localized: "category.outfitAndAccessories")
        case .background: return String(localized: "category.background")
        }
    }

    var systemImage: String {
        switch self {
        case .hair: return "comb.fill"
        case .eyes: return "eye.fill"
        case .face: return "face.smiling"
        case .mouthAndBrow: return "mouth.fill"
        case .outfitAndAccessories: return "tshirt.fill"
        case .background: return "sparkles"
        }
    }
}

/// パーツごとの手動微調整と表情ワンタッププリセットを提供するパネル
struct CustomizationPanelView: View {
    @Binding var config: AvatarConfig
    @ObservedObject var adService: AdService
    @State private var selectedCategory: CustomizationCategory = .hair

    var body: some View {
        VStack(spacing: 12) {
            // 表情ワンタッププリセットバー
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Text(String(localized: "expression.bar.title"))
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .padding(.leading, 4)

                    ForEach(ExpressionPreset.allCases) { preset in
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                                preset.apply(to: &config)
                            }
                        } label: {
                            Label(preset.localizedName, systemImage: preset.systemImage)
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.accentColor.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
            }

            // カテゴリタブ
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CustomizationCategory.allCases) { category in
                        let isSelected = selectedCategory == category
                        Button {
                            selectedCategory = category
                        } label: {
                            Label(category.localizedTitle, systemImage: category.systemImage)
                                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .foregroundStyle(isSelected ? .white : .primary)
                                .background(
                                    isSelected ? Color.accentColor : Color(.secondarySystemBackground),
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
            }

            // 選択カテゴリのオプション
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    categoryContent
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
    }

    @ViewBuilder
    private var categoryContent: some View {
        switch selectedCategory {
        case .hair:
            optionSection(title: String(localized: "section.hairStyle")) {
                chipGrid(HairStyle.allCases, selection: $config.hairStyle) { $0.localizedName }
            }
            optionSection(title: String(localized: "section.hairColor")) {
                colorDotRow(HairColor.allCases, selection: $config.hairColor) { $0.baseColor }
            }

        case .eyes:
            optionSection(title: String(localized: "section.eyeStyle")) {
                chipGrid(EyeStyle.allCases, selection: $config.eyeStyle) { $0.localizedName }
            }
            optionSection(title: String(localized: "section.eyeColor")) {
                colorDotRow(EyeColor.allCases, selection: $config.eyeColor) { $0.color }
            }

        case .face:
            optionSection(title: String(localized: "section.faceShape")) {
                chipGrid(FaceShape.allCases, selection: $config.faceShape) { $0.localizedName }
            }
            optionSection(title: String(localized: "section.skinTone")) {
                colorDotRow(SkinTone.allCases, selection: $config.skinTone) { $0.baseColor }
            }
            Toggle(String(localized: "toggle.blush"), isOn: $config.hasBlush)
                .font(.subheadline)

        case .mouthAndBrow:
            optionSection(title: String(localized: "section.mouthStyle")) {
                chipGrid(MouthStyle.allCases, selection: $config.mouthStyle) { $0.localizedName }
            }
            optionSection(title: String(localized: "section.eyebrowStyle")) {
                chipGrid(EyebrowStyle.allCases, selection: $config.eyebrowStyle) { $0.localizedName }
            }
            optionSection(title: String(localized: "section.noseStyle")) {
                chipGrid(NoseStyle.allCases, selection: $config.noseStyle) { $0.localizedName }
            }

        case .outfitAndAccessories:
            optionSection(title: String(localized: "section.accessory")) {
                chipGrid(AccessoryStyle.allCases, selection: $config.accessoryStyle) { $0.localizedName }
            }
            optionSection(title: String(localized: "section.outfit")) {
                chipGrid(OutfitStyle.allCases, selection: $config.outfitStyle) { $0.localizedName }
            }
            optionSection(title: String(localized: "section.outfitColor")) {
                colorDotRow(OutfitColor.allCases, selection: $config.outfitColor) { $0.color }
            }

        case .background:
            optionSection(title: String(localized: "section.background")) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                    ForEach(BackgroundStyle.allCases) { bg in
                        let isLocked = bg.isRewarded && !adService.unlockedRewardedBackgrounds
                        let isSelected = config.backgroundStyle == bg
                        Button {
                            if isLocked {
                                Task {
                                    await adService.watchRewardedAdToUnlockBackgrounds()
                                    if adService.unlockedRewardedBackgrounds {
                                        config.backgroundStyle = bg
                                    }
                                }
                            } else {
                                config.backgroundStyle = bg
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if isLocked {
                                    Image(systemName: "play.rectangle.fill")
                                        .font(.caption2)
                                }
                                Text(bg.localizedName)
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 10)
                            .foregroundStyle(isSelected ? .white : (isLocked ? .secondary : .primary))
                            .background(
                                isSelected ? Color.accentColor : Color(.secondarySystemBackground),
                                in: RoundedRectangle(cornerRadius: 8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !adService.unlockedRewardedBackgrounds {
                Button {
                    Task {
                        await adService.watchRewardedAdToUnlockBackgrounds()
                    }
                } label: {
                    HStack {
                        if adService.isShowingRewardedAd {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "play.circle.fill")
                        }
                        Text(String(localized: "ads.rewarded.unlockButton"))
                            .font(.caption.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(.orange)
                }
                .disabled(adService.isShowingRewardedAd)
            }
        }
    }

    private func optionSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func chipGrid<T: Identifiable & Equatable>(
        _ items: [T],
        selection: Binding<T>,
        label: @escaping (T) -> String
    ) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 8)], spacing: 8) {
            ForEach(items) { item in
                let isSelected = selection.wrappedValue == item
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selection.wrappedValue = item
                    }
                } label: {
                    Text(label(item))
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 9)
                        .foregroundStyle(isSelected ? .white : .primary)
                        .background(
                            isSelected ? Color.accentColor : Color(.secondarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func colorDotRow<T: Identifiable & Equatable>(
        _ items: [T],
        selection: Binding<T>,
        color: @escaping (T) -> Color
    ) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(items) { item in
                    let isSelected = selection.wrappedValue == item
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selection.wrappedValue = item
                        }
                    } label: {
                        Circle()
                            .fill(color(item))
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle()
                                    .stroke(isSelected ? Color.accentColor : Color(.separator), lineWidth: isSelected ? 3 : 1)
                            )
                            .padding(2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
