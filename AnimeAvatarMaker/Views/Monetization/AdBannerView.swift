import GoogleMobileAds
import SwiftUI
import UIKit

/// 画面下部に表示する Google AdMob バナー広告コンポーネント
struct AdBannerView: View {
    var body: some View {
        GoogleAdBannerRepresentable(adUnitID: AdService.bannerUnitID)
            .frame(height: 50)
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

private struct GoogleAdBannerRepresentable: UIViewRepresentable {
    let adUnitID: String

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeBanner)
        banner.adUnitID = adUnitID
        banner.delegate = context.coordinator
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first(where: { $0.isKeyWindow })?.rootViewController {
            banner.rootViewController = rootVC
        }
        banner.load(Request())
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, BannerViewDelegate {
        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            AppLogger.ads.info("バナー広告の読み込みに成功しました")
        }

        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            AppLogger.ads.warning("バナー広告の読み込みに失敗: \(error.localizedDescription)")
        }
    }
}
