import SwiftUI

/// アプリ情報・プライバシー・広告設定・関連アイテムを表示する設定画面
struct SettingsView: View {
    @ObservedObject var adService: AdService
    @ObservedObject var storeService: StoreService
    @AppStorage(PhotoExportService.watermarkPreferenceKey) private var exportShowWatermark = true
    @State private var isShowingFeedbackSheet = false

    private var appVersionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section(String(localized: "settings.section.privacy")) {
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(String(localized: "settings.privacy.onDeviceTitle"))
                                .font(.subheadline.weight(.semibold))
                            Text(String(localized: "settings.privacy.onDeviceBody"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(.green)
                    }
                }

                Section(String(localized: "settings.section.ads")) {
                    HStack {
                        Text(String(localized: "settings.ads.rewardedStatusTitle"))
                        Spacer()
                        Text(
                            adService.unlockedRewardedBackgrounds
                            ? String(localized: "settings.ads.unlocked")
                            : String(localized: "settings.ads.locked")
                        )
                        .foregroundStyle(adService.unlockedRewardedBackgrounds ? .green : .secondary)
                    }

                    if !adService.unlockedRewardedBackgrounds {
                        Button {
                            Task {
                                await adService.watchRewardedAdToUnlockBackgrounds()
                            }
                        } label: {
                            Label(String(localized: "ads.rewarded.unlockButton"), systemImage: "play.circle.fill")
                        }
                        .disabled(adService.isShowingRewardedAd)
                    }
                }

                Section {
                    if storeService.isProUnlocked {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "store.pro.unlockedTitle"))
                                    .font(.subheadline.weight(.semibold))
                                Text(String(localized: "store.pro.unlockedBody"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "crown.fill")
                                .foregroundStyle(.yellow)
                        }
                    } else {
                        Button {
                            Task {
                                await storeService.purchaseProUnlock()
                            }
                        } label: {
                            HStack {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(String(localized: "store.pro.title"))
                                            .font(.subheadline.weight(.semibold))
                                        Text(String(localized: "store.pro.description"))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: "crown.fill")
                                        .foregroundStyle(.orange)
                                }
                                Spacer()
                                if storeService.isPurchasing {
                                    ProgressView()
                                } else if let product = storeService.proProduct {
                                    Text(product.displayPrice)
                                        .font(.subheadline.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Color.accentColor, in: Capsule())
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .disabled(storeService.isPurchasing)

                        Button {
                            Task {
                                await storeService.restorePurchases()
                            }
                        } label: {
                            Label(String(localized: "store.pro.restoreButton"), systemImage: "arrow.clockwise")
                        }
                        .disabled(storeService.isPurchasing)
                    }
                } header: {
                    Text(String(localized: "settings.section.pro"))
                } footer: {
                    Text(String(localized: "store.pro.footer"))
                }

                Section {
                    Toggle(isOn: $exportShowWatermark) {
                        Label(String(localized: "settings.export.watermarkToggle"), systemImage: "signature")
                    }
                } header: {
                    Text(String(localized: "settings.section.export"))
                } footer: {
                    Text(String(localized: "settings.export.watermarkFooter"))
                }

                Section(String(localized: "settings.section.recommended")) {
                    if let amazonURL = buildAmazonSearchURL() {
                        Link(destination: amazonURL) {
                            HStack {
                                Label(String(localized: "settings.amazon.goodsTitle"), systemImage: "bag.fill")
                                Spacer()
                                Text("PR")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.2), in: Capsule())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section {
                    Button {
                        isShowingFeedbackSheet = true
                    } label: {
                        Label(String(localized: "settings.feedback.button"), systemImage: "bubble.left.and.text.bubble.right.fill")
                    }
                } header: {
                    Text(String(localized: "settings.section.feedback"))
                } footer: {
                    Text(String(localized: "settings.feedback.footer"))
                }

                Section(String(localized: "settings.section.about")) {
                    HStack {
                        Text(String(localized: "settings.about.version"))
                        Spacer()
                        Text(appVersionText)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(String(localized: "tab.settings"))
            .sheet(isPresented: $isShowingFeedbackSheet) {
                FeedbackView()
            }
            .alert(
                String(localized: "common.notice"),
                isPresented: Binding(
                    get: { storeService.statusMessage != nil },
                    set: { if !$0 { storeService.statusMessage = nil } }
                )
            ) {
                Button(String(localized: "common.ok"), role: .cancel) {}
            } message: {
                Text(storeService.statusMessage ?? "")
            }
        }
    }

    private func buildAmazonSearchURL() -> URL? {
        let isJapan = Locale.current.region?.identifier == "JP" || Locale.current.language.languageCode?.identifier == "ja"
        var components = URLComponents()
        components.scheme = "https"
        components.host = isJapan ? "www.amazon.co.jp" : "www.amazon.com"
        components.path = "/s"
        let keyword = isJapan ? "オリジナル アクリルスタンド キーホルダー 作成" : "custom anime avatar merch"
        var queryItems = [URLQueryItem(name: "k", value: keyword)]
        if isJapan {
            queryItems.append(URLQueryItem(name: "tag", value: "shirokumacamp-22"))
        }
        components.queryItems = queryItems
        return components.url
    }
}
