import AppTrackingTransparency
import GoogleMobileAds
import SwiftUI

@main
struct AnimeAvatarMakerApp: App {
    private static var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    init() {
        if !Self.isRunningUnitTests {
            MobileAds.shared.start()
            AppLogger.ads.info("GoogleMobileAds SDK を初期化しました")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .task {
                    guard !Self.isRunningUnitTests else { return }
                    // 起動直後のUI描画完了後に ATT 許可ダイアログを1回リクエストする
                    try? await Task.sleep(for: .seconds(0.8))
                    if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
                        let status = await ATTrackingManager.requestTrackingAuthorization()
                        AppLogger.ads.info("ATT ステータス: \(status.rawValue)")
                    }
                }
        }
    }
}
