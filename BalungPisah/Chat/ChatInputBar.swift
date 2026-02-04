import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct InputBar: View {
    @Binding var text: String
    let onSend: @MainActor @Sendable () -> Void
    let threadId: String?
    let onAttachmentTapped: (() -> Void)?
    let canUploadAttachment: Bool
    let isDisabled: Bool  // Add this
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        HStack(spacing: 12) {
            // Attachment button - only show when thread exists
            if let _ = threadId, let onAttachmentTapped = onAttachmentTapped {
                Button(action: onAttachmentTapped) {
                    Image(systemName: "paperclip")
                        .font(.system(size: 20))
                        .foregroundColor(canUploadAttachment && !isDisabled ? .blue : .gray)
                }
                .disabled(!canUploadAttachment || isDisabled)
            }
            
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 28)
                    .fill(colorScheme == .dark ? Color(white: 0.15) : Color.white)
                    .opacity(isDisabled ? 0.5 : 1.0)
                
                TextField("Ketik pesan...", text: $text)
                    .foregroundStyle(colorScheme == .dark ? Color.white : Color.black)
                    .padding(.horizontal, 16)
                    .tint(Color.blue)
                    .textFieldStyle(.plain)
                    .disabled(isDisabled)
                    .onSubmit {
                        if !isDisabled {
                            onSend()
                        }
                    }
            }
            .frame(height: 48)

            Button(action: {
                if !isDisabled {
                    onSend()
                }
            }) {
                let isEmpty = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                let grayColor = Color.gray.opacity(0.3)
                Circle()
                    .fill(
                        LinearGradient(
                            colors: (isEmpty || isDisabled) ? [grayColor, grayColor] : [Color(red: 0.4, green: 0.6, blue: 1.0), Color(red: 0.5, green: 0.3, blue: 0.9)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 40, height: 40)
                    .overlay(
                        Image("send")
                            .resizable()
                            .renderingMode(.template)
                            .foregroundColor(.white)
                            .frame(width: 16, height: 16)
                    )
            }
            .disabled(text.isEmpty || isDisabled)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(colorScheme == .dark ? Color.black : Color.white)
    }
}