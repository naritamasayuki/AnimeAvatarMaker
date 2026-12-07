import GoogleMobileAds
import SwiftUI
import UIKit

/// 画面下部に表示する Google AdMob アダプティブバナー広告コンポーネント
struct AdBannerView: View {
    @State private var bannerHeight: CGFloat = 50

    var body: some View {
        AdBannerViewControllerRepresentable(
            adUnitID: AdService.bannerUnitID,
            bannerHeight: $bannerHeight
        )
        .frame(height: max(50, bannerHeight))
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemBackground))
        .overlay(
            Rectangle()
                .frame(height: 0.5)
                .foregroundStyle(Color(.separator)),
            alignment: .top
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(String(localized: "ads.banner.accessibilityLabel"))
    }
}

/// 自身を rootViewController としてバナー広告を確実にロード・リトライする ViewController ラッパー
private struct AdBannerViewControllerRepresentable: UIViewControllerRepresentable {
    let adUnitID: String
    @Binding var bannerHeight: CGFloat

    func makeUIViewController(context: Context) -> AdBannerHostingController {
        AdBannerHostingController(adUnitID: adUnitID) { height in
            DispatchQueue.main.async {
                if abs(bannerHeight - height) > 1 {
                    bannerHeight = height
                }
            }
        }
    }

    func updateUIViewController(_ uiViewController: AdBannerHostingController, context: Context) {}
}

@MainActor
private final class AdBannerHostingController: UIViewController, BannerViewDelegate {
    private let adUnitID: String
    private let onHeightChange: (CGFloat) -> Void
    private let bannerView = BannerView()
    private var hasLoadedOnce = false
    private var lastLoadedWidth: CGFloat = 0
    private var retryCount = 0
    private let maxRetries = 3
    private var retryTask: Task<Void, Never>?
    private var sdkObserver: NSObjectProtocol?

    init(adUnitID: String, onHeightChange: @escaping (CGFloat) -> Void) {
        self.adUnitID = adUnitID
        self.onHeightChange = onHeightChange
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        retryTask?.cancel()
        if let sdkObserver {
            NotificationCenter.default.removeObserver(sdkObserver)
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        bannerView.adUnitID = adUnitID
        bannerView.rootViewController = self
        bannerView.delegate = self
        bannerView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(bannerView)
        NSLayoutConstraint.activate([
            bannerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            bannerView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        sdkObserver = NotificationCenter.default.addObserver(
            forName: AdService.sdkInitializedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.loadBannerIfNeeded(force: false)
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        loadBannerIfNeeded(force: false)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        loadBannerIfNeeded(force: false)
    }

    private func loadBannerIfNeeded(force: Bool) {
        let availableWidth = view.bounds.inset(by: view.safeAreaInsets).width
        guard availableWidth > 0 else { return }

        if !force && hasLoadedOnce && abs(availableWidth - lastLoadedWidth) < 2 {
            return
        }

        let adSize = largeAnchoredAdaptiveBanner(width: availableWidth)
        bannerView.adSize = adSize
        onHeightChange(adSize.size.height)

        hasLoadedOnce = true
        lastLoadedWidth = availableWidth
        AppLogger.ads.info("バナー広告読み込み開始: unitID=\(self.adUnitID), width=\(Int(availableWidth))")
        bannerView.load(Request())
    }

    // MARK: - BannerViewDelegate

    func bannerViewDidReceiveAd(_ bannerView: BannerView) {
        retryCount = 0
        retryTask?.cancel()
        AppLogger.ads.info("バナー広告の読み込みに成功しました")
    }

    func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
        AppLogger.ads.warning("バナー広告の読み込みに失敗(\(self.retryCount + 1)/\(self.maxRetries)): \(error.localizedDescription)")
        guard retryCount < maxRetries else { return }
        retryCount += 1
        retryTask?.cancel()
        retryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled else { return }
            self?.loadBannerIfNeeded(force: true)
        }
    }
}
