import Combine
import Foundation
import SwiftUI

/// アプリ全体の状態と永続化・広告サービスを統括する ObservableObject
@MainActor
final class AppState: ObservableObject {
    enum Tab: Hashable {
        case creator
        case gallery
        case settings
    }

    @Published var selectedTab: Tab = .creator
    @Published var currentConfig: AvatarConfig = .default
    @Published var editingAvatarID: UUID?
    @Published var analysisSummary: FaceAnalysisSummary?
    @Published var savedAvatars: [SavedAvatar] = []

    let storageService: AvatarStorageService
    let faceAnalysisService: FaceAnalysisService
    let photoExportService: PhotoExportService
    let adService: AdService
    let storeService: StoreService

    private var cancellables = Set<AnyCancellable>()

    init(
        storageService: AvatarStorageService? = nil,
        faceAnalysisService: FaceAnalysisService = FaceAnalysisService(),
        photoExportService: PhotoExportService? = nil,
        adService: AdService? = nil,
        storeService: StoreService? = nil
    ) {
        self.storageService = storageService ?? AvatarStorageService()
        self.faceAnalysisService = faceAnalysisService
        self.photoExportService = photoExportService ?? PhotoExportService()
        self.adService = adService ?? AdService()
        self.storeService = storeService ?? StoreService()
        self.savedAvatars = self.storageService.loadAll()

        self.adService.applyProUnlock(self.storeService.isProUnlocked)
        self.storeService.$isProUnlocked
            .receive(on: RunLoop.main)
            .sink { [weak self] unlocked in
                self?.adService.applyProUnlock(unlocked)
            }
            .store(in: &cancellables)
    }

    /// 現在のキャラをギャラリーへ保存する
    func saveCurrentAvatar(name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? String(localized: "avatar.defaultName") : trimmed

        let now = Date()
        let item: SavedAvatar
        if let existingID = editingAvatarID,
           var existing = savedAvatars.first(where: { $0.id == existingID }) {
            existing.name = finalName
            existing.config = currentConfig
            existing.updatedAt = now
            item = existing
        } else {
            item = SavedAvatar(name: finalName, config: currentConfig, createdAt: now, updatedAt: now)
            editingAvatarID = item.id
        }

        try storageService.save(item)
        savedAvatars = storageService.loadAll()
    }

    /// ギャラリーから選択したキャラを編集状態に読み込む
    func loadForEditing(_ avatar: SavedAvatar) {
        currentConfig = avatar.config
        editingAvatarID = avatar.id
        analysisSummary = nil
        selectedTab = .creator
    }

    /// 新規作成用にリセットする
    func startNewAvatar() {
        currentConfig = .default
        editingAvatarID = nil
        analysisSummary = nil
    }

    /// 保存済みキャラを削除する
    func deleteAvatar(id: UUID) {
        do {
            try storageService.delete(id: id)
            if editingAvatarID == id {
                editingAvatarID = nil
            }
            savedAvatars = storageService.loadAll()
        } catch {
            AppLogger.storage.error("削除処理に失敗しました: \(error.localizedDescription)")
        }
    }
}
