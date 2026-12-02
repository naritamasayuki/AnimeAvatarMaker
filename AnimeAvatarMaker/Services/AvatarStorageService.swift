import Foundation

/// 保存済みアバターのローカル永続化を管理するサービス
@MainActor
final class AvatarStorageService {
    private let fileURL: URL

    init(directory: URL? = nil) {
        let baseDir = directory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.fileURL = baseDir.appendingPathComponent("saved_avatars.json")
    }

    /// 保存済みアバター一覧を読み込む
    func loadAll() -> [SavedAvatar] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let items = try decoder.decode([SavedAvatar].self, from: data)
            return items.sorted { $0.updatedAt > $1.updatedAt }
        } catch {
            AppLogger.storage.error("アバター一覧の読み込みに失敗しました: \(error.localizedDescription)")
            return []
        }
    }

    /// アバターを新規保存または更新する
    func save(_ avatar: SavedAvatar) throws {
        var current = loadAll()
        if let index = current.firstIndex(where: { $0.id == avatar.id }) {
            current[index] = avatar
        } else {
            current.insert(avatar, at: 0)
        }
        try persist(current)
    }

    /// 指定IDのアバターを削除する
    func delete(id: UUID) throws {
        var current = loadAll()
        current.removeAll { $0.id == id }
        try persist(current)
    }

    private func persist(_ items: [SavedAvatar]) throws {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(items)
            try data.write(to: fileURL, options: [.atomic])
            AppLogger.storage.info("アバターを保存しました: 件数=\(items.count)")
        } catch {
            AppLogger.storage.error("アバターの書き込みに失敗しました: \(error.localizedDescription)")
            throw error
        }
    }
}
