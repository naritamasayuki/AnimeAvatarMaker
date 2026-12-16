import SwiftUI

/// メールアプリ・アカウント不要で送れる完全匿名フィードバック画面
struct FeedbackView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var category: FeedbackCategory = .feature
    @State private var message: String = ""
    @State private var isSubmitting: Bool = false
    @State private var errorMessage: String?
    @State private var showSuccessAlert: Bool = false
    @FocusState private var isEditorFocused: Bool

    private let feedbackService: FeedbackService

    init(feedbackService: FeedbackService = FeedbackService()) {
        self.feedbackService = feedbackService
    }

    private var trimmedMessage: String {
        message.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSubmit: Bool {
        !trimmedMessage.isEmpty && trimmedMessage.count <= FeedbackService.maxMessageLength && !isSubmitting
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "hand.raised.shield.fill")
                            .font(.title3)
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(String(localized: "feedback.anonymous.title"))
                                .font(.subheadline.weight(.semibold))
                            Text(String(localized: "feedback.anonymous.description"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section(String(localized: "feedback.section.category")) {
                    Picker(String(localized: "feedback.section.category"), selection: $category) {
                        ForEach(FeedbackCategory.allCases) { item in
                            Text(item.localizedTitle).tag(item)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section {
                    ZStack(alignment: .topLeading) {
                        if message.isEmpty {
                            Text(String(localized: "feedback.message.placeholder"))
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $message)
                            .frame(minHeight: 150)
                            .focused($isEditorFocused)
                    }

                    HStack {
                        Spacer()
                        Text("\(trimmedMessage.count) / \(FeedbackService.maxMessageLength)")
                            .font(.caption2)
                            .foregroundStyle(
                                trimmedMessage.count > FeedbackService.maxMessageLength ? .red : .secondary
                            )
                    }
                } header: {
                    Text(String(localized: "feedback.section.message"))
                } footer: {
                    Text(String(localized: "feedback.footer.noPersonalInfo"))
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task {
                            await submitFeedback()
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if isSubmitting {
                                ProgressView()
                                    .padding(.trailing, 6)
                                Text(String(localized: "feedback.button.sending"))
                            } else {
                                Image(systemName: "paperplane.fill")
                                Text(String(localized: "feedback.button.send"))
                            }
                            Spacer()
                        }
                        .font(.headline)
                    }
                    .disabled(!canSubmit)
                }
            }
            .navigationTitle(String(localized: "feedback.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "feedback.button.close")) {
                        dismiss()
                    }
                    .disabled(isSubmitting)
                }
            }
            .alert(String(localized: "feedback.success.title"), isPresented: $showSuccessAlert) {
                Button(String(localized: "common.ok")) {
                    dismiss()
                }
            } message: {
                Text(String(localized: "feedback.success.message"))
            }
        }
    }

    private func submitFeedback() async {
        isEditorFocused = false
        errorMessage = nil
        isSubmitting = true
        defer { isSubmitting = false }

        do {
            try await feedbackService.submit(category: category, message: message)
            showSuccessAlert = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
