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

    private let reviewTracker = ReviewPromptTracker()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // プレビュー＆写真アクションエリア
                VStack(spacing: 10) {
                    ZStack {
                        AvatarCanvasView(config: appState.currentConfig, showWatermark: false)
                            .frame(width: 220, height: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 24))
                            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)

                        if isAnalyzing {
                            RoundedRectangle(cornerRadius: 24)
                                .fill(.ultraThinMaterial)
                                .frame(width: 220, height: 220)
                            VStack(spacing: 8) {
                                ProgressView()
                                Text(String(localized: "creator.analyzing"))
                                    .font(.caption.bold())
                            }
                        }
                    }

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

                    // 写真選択・カメラ・ランダム・保存アクションバー
                    HStack(spacing: 10) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label(String(localized: "creator.action.photo"), systemImage: "photo.on.rectangle")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.accentColor, in: Capsule())
                                .foregroundStyle(.white)
                        }

                        Button {
                            showCamera = true
                        } label: {
                            Label(String(localized: "creator.action.camera"), systemImage: "camera.fill")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.accentColor.opacity(0.15), in: Capsule())
                                .foregroundStyle(Color.accentColor)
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
                                .font(.subheadline)
                                .padding(8)
                                .background(Color(.secondarySystemBackground), in: Circle())
                        }
                        .accessibilityLabel(String(localized: "creator.action.random"))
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
                    Task { await runFaceAnalysis(on: image) }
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
            await runFaceAnalysis(on: image)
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
