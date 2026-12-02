import SwiftUI

/// 保存済みキャラクターを一覧表示・再編集・削除するギャラリー画面
struct AvatarGalleryView: View {
    @ObservedObject var appState: AppState

    private let columns = [
        GridItem(.adaptive(minimum: 150), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            Group {
                if appState.savedAvatars.isEmpty {
                    ContentUnavailableView(
                        String(localized: "gallery.empty.title"),
                        systemImage: "person.crop.rectangle.stack",
                        description: Text(String(localized: "gallery.empty.description"))
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(appState.savedAvatars) { avatar in
                                VStack(alignment: .leading, spacing: 8) {
                                    AvatarCanvasView(config: avatar.config)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                        .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
                                        .onTapGesture {
                                            appState.loadForEditing(avatar)
                                        }

                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(avatar.name)
                                                .font(.subheadline.weight(.semibold))
                                                .lineLimit(1)
                                            Text(avatar.updatedAt.formatted(date: .abbreviated, time: .shortened))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Button(role: .destructive) {
                                            appState.deleteAvatar(id: avatar.id)
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.caption)
                                                .padding(6)
                                        }
                                    }
                                }
                                .padding(10)
                                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle(String(localized: "tab.gallery"))
        }
    }
}
