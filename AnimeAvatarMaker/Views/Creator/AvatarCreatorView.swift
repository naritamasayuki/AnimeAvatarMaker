import PhotosUI
import StoreKit
import SwiftUI

/// 写真からの顔解析とカスタマイズ・保存・シェアを行うメイン画面
struct AvatarCreatorView: View {
    @ObservedObject var appState: AppState
    @Environment(\.requestReview) private var requestReview
    @AppStorage(PhotoExportService.watermarkPreferenceKey) private var exportShowWatermark = true

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isAnalyzing = false
    @State private var showCamera = false
    @State private var showSaveNameAlert = false
    @State private var avatarNameInput = ""
    @State private var alertMessage: String?
    @State private var shareImage: UIImage?
    @State private var showShareSheet = false
    @State private var pickedSourceImage: UIImage?
    @State private var showPhotoToAnimeSheet = false

    private let reviewTracker = ReviewPromptTracker()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // プレビュー＆写真アクションエリア
                VStack(spacing: 10) {
                    // プレビューエリア（写真取り込み時は元写真と並べて比較プレビュー）
                    HStack(spacing: 12) {
                        if let pickedSourceImage {
                            VStack(spacing: 4) {
                                ZStack(alignment: .topTrailing) {
                                    Button {
                                        showPhotoToAnimeSheet = true
                                    } label: {
                                        Image(uiImage: pickedSourceImage)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 156, height: 156)
                                            .clipShape(RoundedRectangle(cornerRadius: 20))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 20)
                                                    .stroke(Color(red: 1.00, green: 0.54, blue: 0.76).opacity(0.6), lineWidth: 2)
                                            )
                                            .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
                                    }
                                    .accessibilityLabel(String(localized: "creator.preview.originalPhoto"))

                                    Button {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            self.pickedSourceImage = nil
                                        }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.white, .black.opacity(0.55))
                                            .padding(6)
                                    }
                                    .accessibilityLabel(String(localized: "creator.preview.clearPhoto"))
                                }

                                Text(String(localized: "creator.preview.originalTapHint"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        VStack(spacing: 4) {
                            let avatarSize: CGFloat = pickedSourceImage == nil ? 220 : 156
                            ZStack {
                                AvatarCanvasView(config: appState.currentConfig, showWatermark: false)
                                    .frame(width: avatarSize, height: avatarSize)
                                    .clipShape(RoundedRectangle(cornerRadius: pickedSourceImage == nil ? 24 : 20))
                                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)

                                if isAnalyzing {
                                    RoundedRectangle(cornerRadius: pickedSourceImage == nil ? 24 : 20)
                                        .fill(.ultraThinMaterial)
                                        .frame(width: avatarSize, height: avatarSize)
                                    VStack(spacing: 8) {
                                        ProgressView()
                                        Text(String(localized: "creator.analyzing"))
                                            .font(.caption.bold())
                                    }
                                }
                            }

                            if pickedSourceImage != nil {
                                Text(String(localized: "creator.preview.animeAvatar"))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    // 解析結果サマリー（差別化機能：似ている理由の可視化）
                    if let summary = appState.analysisSummary {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundStyle(.green)
                                    .font(.caption)
                                ForEach(summary.highlights, id: \.self) { text in
                                    Text(text)
                                        .font(.caption2.weight(.medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color(.tertiarySystemBackground), in: Capsule())
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }

                    // 写真選択（メインCTA）・カメラ・ランダムアクションバー
                    VStack(spacing: 8) {
                        HStack(spacing: 10) {
                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                HStack(spacing: 6) {
                                    Image(systemName: "sparkles")
                                        .font(.subheadline.bold())
                                    Text(String(localized: "creator.action.photoHero"))
                                        .font(.subheadline.bold())
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 1.00, green: 0.40, blue: 0.66),
                                            Color(red: 0.72, green: 0.42, blue: 0.96)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    in: Capsule()
                                )
                                .foregroundStyle(.white)
                                .shadow(color: Color(red: 1.00, green: 0.40, blue: 0.66).opacity(0.35), radius: 8, y: 4)
                            }

                            Button {
                                showCamera = true
                            } label: {
                                VStack(spacing: 2) {
                                    Image(systemName: "camera.fill")
                                        .font(.subheadline.bold())
                                    Text(String(localized: "creator.action.camera"))
                                        .font(.caption2.bold())
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Color(red: 1.00, green: 0.44, blue: 0.68).opacity(0.14), in: RoundedRectangle(cornerRadius: 16))
                                .foregroundStyle(Color(red: 0.88, green: 0.28, blue: 0.54))
                            }

                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                    appState.currentConfig = AvatarConfig.random(
                                        includeRewardedBackgrounds: appState.adService.unlockedRewardedBackgrounds
                                    )
                                    appState.analysisSummary = nil
                                }
                            } label: {
                                Image(systemName: "dice.fill")
                                    .font(.title3)
                                    .padding(11)
                                    .background(Color(.secondarySystemBackground), in: Circle())
                                    .foregroundStyle(Color(red: 0.62, green: 0.40, blue: 0.92))
                            }
                            .accessibilityLabel(String(localized: "creator.action.random"))
                        }
                        .padding(.horizontal, 16)

                        if appState.analysisSummary == nil {
                            Text(String(localized: "creator.action.photoHint"))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 10)

                Divider()

                // カスタマイズパネル
                CustomizationPanelView(
                    config: $appState.currentConfig,
                    adService: appState.adService
                )
            }
            .navigationTitle(String(localized: "tab.creator"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        pickedSourceImage = nil
                        appState.startNewAvatar()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .accessibilityLabel(String(localized: "creator.action.reset"))
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        avatarNameInput = ""
                        showSaveNameAlert = true
                    } label: {
                        Image(systemName: "square.and.arrow.down.on.square")
                    }
                    .accessibilityLabel(String(localized: "creator.action.saveToGallery"))

                    Menu {
                        Button {
                            Task { await exportToPhotos() }
                        } label: {
                            Label(String(localized: "creator.export.savePhoto"), systemImage: "photo.badge.arrow.down")
                        }

                        Menu {
                            ForEach(SNSIconPlatform.allCases) { platform in
                                Button {
                                    prepareSNSIconImage(for: platform)
                                } label: {
                                    Label(platform.localizedTitle, systemImage: platform.systemImage)
                                }
                            }
                        } label: {
                            Label(String(localized: "creator.export.snsMenu"), systemImage: "person.crop.circle.badge.checkmark")
                        }

                        Button {
                            prepareShareImage()
                        } label: {
                            Label(String(localized: "creator.export.share"), systemImage: "square.and.arrow.up")
                        }

                        Button {
                            prepareShareCardImage()
                        } label: {
                            Label(String(localized: "creator.export.shareCard"), systemImage: "person.text.rectangle")
                        }

                        Divider()

                        Toggle(isOn: $exportShowWatermark) {
                            Label(String(localized: "creator.export.watermarkToggle"), systemImage: "signature")
                        }
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
            .onChange(of: selectedPhotoItem) { _, newValue in
                guard let newValue else { return }
                Task { await handlePickedPhoto(newValue) }
            }
            .sheet(isPresented: $showCamera) {
                CameraPickerView { image in
                    pickedSourceImage = image
                    showPhotoToAnimeSheet = true
                }
            }
            .sheet(isPresented: $showPhotoToAnimeSheet) {
                if let pickedSourceImage {
                    PhotoToAnimeSheetView(
                        sourceImage: pickedSourceImage,
                        photoExportService: appState.photoExportService
                    ) {
                        Task { await runFaceAnalysis(on: pickedSourceImage) }
                    }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let shareImage {
                    ActivityShareSheet(items: [shareImage])
                }
            }
            .alert(String(localized: "creator.saveDialog.title"), isPresented: $showSaveNameAlert) {
                TextField(String(localized: "creator.saveDialog.placeholder"), text: $avatarNameInput)
                Button(String(localized: "common.save")) {
                    do {
                        try appState.saveCurrentAvatar(name: avatarNameInput)
                        alertMessage = String(localized: "creator.saveDialog.success")
                        maybeRequestReview()
                    } catch {
                        alertMessage = error.localizedDescription
                    }
                }
                Button(String(localized: "common.cancel"), role: .cancel) {}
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

    // MARK: - アクション実装

    private func handlePickedPhoto(_ item: PhotosPickerItem) async {
        defer { selectedPhotoItem = nil }
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                alertMessage = FaceAnalysisError.invalidImage.localizedDescription
                return
            }
            pickedSourceImage = image
            showPhotoToAnimeSheet = true
        } catch {
            AppLogger.faceAnalysis.error("写真データの読み込みに失敗しました: \(error.localizedDescription)")
            alertMessage = FaceAnalysisError.invalidImage.localizedDescription
        }
    }

    private func runFaceAnalysis(on image: UIImage) async {
        isAnalyzing = true
        defer { isAnalyzing = false }

        do {
            let summary = try await appState.faceAnalysisService.analyze(image: image)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                var newConfig = summary.suggestedConfig
                // 既存の背景設定がリワード解除済みなら維持
                newConfig.backgroundStyle = appState.currentConfig.backgroundStyle
                appState.currentConfig = newConfig
                appState.analysisSummary = summary
            }
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func exportToPhotos() async {
        do {
            let rendered = try appState.photoExportService.renderImage(
                from: AvatarCanvasView(config: appState.currentConfig, showWatermark: exportShowWatermark)
            )
            try await appState.photoExportService.saveToPhotoLibrary(rendered)
            alertMessage = String(localized: "creator.export.savedSuccess")
            maybeRequestReview()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func prepareSNSIconImage(for platform: SNSIconPlatform) {
        do {
            let rendered = try appState.photoExportService.renderImage(
                from: AvatarCanvasView(config: appState.currentConfig, showWatermark: exportShowWatermark),
                size: platform.exportSize
            )
            shareImage = rendered
            showShareSheet = true
            maybeRequestReview()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func prepareShareImage() {
        do {
            let rendered = try appState.photoExportService.renderImage(
                from: AvatarCanvasView(config: appState.currentConfig, showWatermark: exportShowWatermark)
            )
            shareImage = rendered
            showShareSheet = true
            maybeRequestReview()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func prepareShareCardImage() {
        do {
            let currentName = appState.savedAvatars.first(where: { $0.id == appState.editingAvatarID })?.name ?? ""
            let rendered = try appState.photoExportService.renderImage(
                from: AvatarShareCardView(
                    config: appState.currentConfig,
                    title: currentName,
                    showWatermark: exportShowWatermark
                ),
                size: CGSize(width: 1080, height: 1350)
            )
            shareImage = rendered
            showShareSheet = true
            maybeRequestReview()
        } catch {
            alertMessage = error.localizedDescription
        }
    }

    private func maybeRequestReview() {
        if reviewTracker.recordPositiveActionAndShouldRequestReview() {
            requestReview()
        }
    }
}

/// UIActivityViewController ラッパー
private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
