import Foundation
import SwiftUI
import Testing
@testable import AnimeAvatarMaker

struct ReviewAndExportTests {

    private func makeIsolatedDefaults() -> UserDefaults {
        let suiteName = "ReviewAndExportTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @Test("ReviewPromptTracker は2回目のアクションでトリガーし、同一バージョンでは重複しないこと")
    func reviewPromptTriggersAndRespectsVersion() {
        let defaults = makeIsolatedDefaults()
        let tracker = ReviewPromptTracker(userDefaults: defaults, minimumActionCount: 2, cooldownDays: 90)
        let now = Date()

        #expect(tracker.recordPositiveActionAndShouldRequestReview(currentVersion: "1.3.0", now: now) == false)
        #expect(tracker.recordPositiveActionAndShouldRequestReview(currentVersion: "1.3.0", now: now) == true)
        // 同一バージョンでは再表示しない
        #expect(tracker.recordPositiveActionAndShouldRequestReview(currentVersion: "1.3.0", now: now.addingTimeInterval(86400 * 100)) == false)
        // 別バージョンでもクールダウン期間内は表示しない
        #expect(tracker.recordPositiveActionAndShouldRequestReview(currentVersion: "1.4.0", now: now.addingTimeInterval(86400 * 30)) == false)
        // 別バージョンかつ90日経過後は再表示する
        #expect(tracker.recordPositiveActionAndShouldRequestReview(currentVersion: "1.4.0", now: now.addingTimeInterval(86400 * 95)) == true)
    }

    @Test("SNSアイコン書き出しと透かしON/OFFレンダリングが期待サイズで成功すること")
    @MainActor
    func snsIconAndWatermarkRender() throws {
        let service = PhotoExportService()

        for platform in SNSIconPlatform.allCases {
            let renderedWithWatermark = try service.renderImage(
                from: AvatarCanvasView(config: .default, showWatermark: true),
                size: platform.exportSize
            )
            #expect(Int(renderedWithWatermark.size.width * renderedWithWatermark.scale) == Int(platform.exportSize.width))
            #expect(Int(renderedWithWatermark.size.height * renderedWithWatermark.scale) == Int(platform.exportSize.height))

            let renderedWithoutWatermark = try service.renderImage(
                from: AvatarCanvasView(config: .default, showWatermark: false),
                size: platform.exportSize
            )
            #expect(Int(renderedWithoutWatermark.size.width * renderedWithoutWatermark.scale) == Int(platform.exportSize.width))
        }

        let cardNoWatermark = try service.renderImage(
            from: AvatarShareCardView(config: .default, title: "Test", showWatermark: false),
            size: CGSize(width: 1080, height: 1350)
        )
        #expect(Int(cardNoWatermark.size.width * cardNoWatermark.scale) == 1080)
        #expect(Int(cardNoWatermark.size.height * cardNoWatermark.scale) == 1350)
    }
}
