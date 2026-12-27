import SwiftUI

/// 写真そのものを残したままオンデバイスで可愛いアニメ絵に変換・プレビュー・保存・シェアする画面
struct PhotoToAnimeSheetView: View {
    enum PreviewMode: String, CaseIterable, Identifiable {
        case compare
        case anime
        case original

        var id: String { rawValue }

        var localizedTitle: String {
            switch self {
            case .compare: return String(localized: "photoAnime.preview.compare")
            case .anime: return String(localized: "photoAnime.preview.anime")
            case .original: return String(localized: "photoAnime.preview.original")
            }
        }
    }

    let sourceImage: UIImage
    let photoExportService: PhotoExportService
    let onSwitchToAvatar: () -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var previewMode: PreviewMode = .compare
    @State private var selectedStyle: AnimePhotoStyle = .aiPortrait
    @State private var intensity: Double = 0.90
    @State private var convertedImage: UIImage?
    @State private var isConverting = false
    @State private var showOriginalOnPress = false
    @State private var alertMessage: String?
    @State private var shareImage: UIImage?
    @State private var showShareSheet = false

    private let converter = AnimePhotoConverterService()

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                // プレビュー表示切替（並べて比較 / アニメ / 元写真）
                Picker(String(localized: "photoAnime.preview.mode"), selection: $previewMode) {
                    ForEach(PreviewMode.allCases) { mode in
                        Text(mode.localizedTitle).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                // プレビューエリア
                Group {
                    if previewMode == .compare {
                        HStack(spacing: 10) {
                            previewCard(
                                image: sourceImage,
                                label: String(localized: "photoAnime.preview.original"),
                                isLoading: false
                            )
                            previewCard(
                                image: convertedImage ?? sourceImage,
                                label: String(localized: "photoAnime.preview.anime"),
                                isLoading: isConverting
                            )
                        }
                        .frame(maxHeight: 310)
                    } else if previewMode == .original || showOriginalOnPress {
                        previewCard(
                            image: sourceImage,
                            label: String(localized: "photoAnime.preview.original"),
                            isLoading: false
                        )
                        .frame(maxWidth: .infinity, maxHeight: 350)
                    } else {
                        previewCard(
                            image: convertedImage ?? sourceImage,
                            label: String(localized: "photoAnime.preview.anime"),
                            isLoading: isConverting
                        )
                        .frame(maxWidth: .infinity, maxHeight: 350)
                        .onLongPressGesture(minimumDuration: 0.1, pressing: { pressing in
                            showOriginalOnPress = pressing
                        }, perform: {})
                    }
                }
                .padding(.horizontal, 16)

                if previewMode == .anime {
                    Text(String(localized: "photoAnime.compareHint"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                // スタイル選択ピッカー（4画風）
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(AnimePhotoStyle.allCases) { style in
                            Button {
                                selectedStyle = style
                            } label: {
                                Label(style.localizedName, systemImage: style.systemImage)
                                    .font(.caption.bold())
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 9)
                                    .background(
                                        selectedStyle == style
                                        ? AnyShapeStyle(LinearGradient(
                                            colors: [
                                                Color(red: 1.00, green: 0.42, blue: 0.68),
                                                Color(red: 0.74, green: 0.44, blue: 0.96)
                                            ],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ))
                                        : AnyShapeStyle(Color(.secondarySystemBackground)),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(selectedStyle == style ? .white : .primary)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                // 変換強度スライダー
                VStack(spacing: 4) {
                    HStack {
                        Text(String(localized: "photoAnime.intensity"))
                            .font(.caption.weight(.semibold))
                        Spacer()
                        Text("\(Int(intensity * 100))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $intensity, in: 0.3...1.0, step: 0.05)
                        .tint(Color(red: 1.00, green: 0.42, blue: 0.68))
                }
                .padding(.horizontal, 20)

                // 保存＆シェアアクション
                HStack(spacing: 10) {
                    Button {
                        Task { await saveConvertedPhoto() }
                    } label: {
                        Label(String(localized: "creator.export.savePhoto"), systemImage: "square.and.arrow.down")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                LinearGradient(
                                    colors: [
                                        Color(red: 1.00, green: 0.42, blue: 0.68),
                                        Color(red: 0.74, green: 0.44, blue: 0.96)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                in: Capsule()
                            )
                            .foregroundStyle(.white)
                    }
                    .disabled(convertedImage == nil || isConverting)

                    Button {
                        if let convertedImage {
                            shareImage = convertedImage
                            showShareSheet = true
                        }
                    } label: {
                        Label(String(localized: "creator.export.share"), systemImage: "square.and.arrow.up")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(Color(.secondarySystemBackground), in: Capsule())
                            .foregroundStyle(.primary)
                    }
                    .disabled(convertedImage == nil || isConverting)
                }
                .padding(.horizontal, 16)

                // 着せ替えアバター生成への導線
                Button {
                    dismiss()
                    onSwitchToAvatar()
                } label: {
                    Label(String(localized: "photoAnime.switchToAvatar"), systemImage: "person.crop.circle.badge.plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(red: 0.62, green: 0.34, blue: 0.88))
                }
                .padding(.bottom, 8)

                Spacer(minLength: 0)
            }
            .padding(.top, 8)
            .navigationTitle(String(localized: "photoAnime.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "feedback.button.close")) {
                        dismiss()
                    }
                }
            }
            .task(id: "\(selectedStyle.rawValue)-\(Int(intensity * 100))") {
                await runConversion()
            }
            .sheet(isPresented: $showShareSheet) {
                if let shareImage {
                    PhotoShareActivityView(items: [shareImage])
                }
            }
            .alert(String(localized: "common.notice"), isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button(String(localized: "common.ok"), role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private func previewCard(image: UIImage, label: String, isLoading: Bool) -> some View {
        VStack(spacing: 4) {
            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                if isLoading {
                    Color.black.opacity(0.25)
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.2)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color(red: 1.00, green: 0.54, blue: 0.76).opacity(0.5), lineWidth: 2)
            )
            .shadow(color: Color(red: 1.00, green: 0.46, blue: 0.70).opacity(0.18), radius: 10, y: 4)

            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private func runConversion() async {
        isConverting = true
        defer { isConverting = false }
        convertedImage = await converter.convert(
            image: sourceImage,
            style: selectedStyle,
            intensity: intensity
        )
    }

    private func saveConvertedPhoto() async {
        guard let convertedImage else { return }
        do {
            try await photoExportService.saveToPhotoLibrary(convertedImage)
            alertMessage = String(localized: "creator.export.savedSuccess")
        } catch {
            alertMessage = error.localizedDescription
        }
    }
}

private struct PhotoShareActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
