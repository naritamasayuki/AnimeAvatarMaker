import Foundation
import Testing
@testable import AnimeAvatarMaker

@MainActor
struct AvatarStorageServiceTests {

    private func makeTempDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("AnimeAvatarMakerTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test("保存・読み込み・更新・削除が正常に動作すること")
    func saveLoadUpdateDelete() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let service = AvatarStorageService(directory: dir)
        #expect(service.loadAll().isEmpty)

        var avatar = SavedAvatar(name: "テストキャラ", config: .default)
        try service.save(avatar)

        var loaded = service.loadAll()
        #expect(loaded.count == 1)
        #expect(loaded.first?.name == "テストキャラ")

        avatar.name = "更新後キャラ"
        avatar.config.hairColor = .skyBlue
        try service.save(avatar)

        loaded = service.loadAll()
        #expect(loaded.count == 1)
        #expect(loaded.first?.name == "更新後キャラ")
        #expect(loaded.first?.config.hairColor == .skyBlue)

        try service.delete(id: avatar.id)
        #expect(service.loadAll().isEmpty)
    }

    @Test("破損したJSONファイルが存在してもクラッシュせず空配列を返すこと")
    func corruptedFileReturnsEmpty() throws {
        let dir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let fileURL = dir.appendingPathComponent("saved_avatars.json")
        try Data("invalid json".utf8).write(to: fileURL)

        let service = AvatarStorageService(directory: dir)
        #expect(service.loadAll().isEmpty)
    }
}

@MainActor
struct AdServiceTests {

    @Test("リワード広告視聴でスペシャル背景がアンロックされること")
    func rewardedAdUnlocksBackgrounds() async {
        let suiteName = "AnimeAvatarMakerAdTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let adService = AdService(defaults: defaults, simulatePresentation: true)
        #expect(adService.unlockedRewardedBackgrounds == false)

        await adService.watchRewardedAdToUnlockBackgrounds()
        #expect(adService.unlockedRewardedBackgrounds == true)
    }
}
