import Foundation

/// ローカルギャラリーに保存されるキャラクターデータ
struct SavedAvatar: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    var config: AvatarConfig
    let createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        config: AvatarConfig,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.config = config
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
