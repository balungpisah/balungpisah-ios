import SwiftUI
import UniformTypeIdentifiers

struct AttachmentPreviewPanel: View {
    let threadId: String
    @ObservedObject var attachmentService: AttachmentService
    @State private var showingFilePicker = false
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        if !attachmentService.attachments.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Lampiran (\(attachmentService.attachments.count)/\(Int(attachmentService.attachmentCount?.maxAllowed ?? Int64(AppConfig.maxAttachmentsPerThread))))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 16)
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(attachmentService.attachments) { attachment in
                            AttachmentThumbnail(
                                attachment: attachment,
                                onDelete: {
                                    Task {
                                        do {
                                            try await attachmentService.deleteAttachment(
                                                threadId: threadId,
                                                attachmentId: attachment.id
                                            )
                                        } catch {
                                            print("Failed to delete attachment: \(error)")
                                        }
                                    }
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .frame(height: 80)
            }
            .padding(.vertical, 8)
            .background(colorScheme == .dark ? Color(white: 0.1) : Color(white: 0.95))
        }
    }
}

struct AttachmentThumbnail: View {
    let attachment: ThreadAttachment
    let onDelete: () -> Void
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 4) {
                // Icon based on content type
                Image(systemName: iconName)
                    .font(.system(size: 24))
                    .foregroundColor(.blue)
                    .frame(width: 60, height: 40)
                
                Text(attachment.originalFilename)
                    .font(.caption2)
                    .lineLimit(1)
                    .frame(width: 60)
            }
            .padding(8)
            .background(colorScheme == .dark ? Color(white: 0.2) : Color.white)
            .cornerRadius(8)
            
            // Delete button
            Button(action: onDelete) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.red)
                    .background(Circle().fill(Color.white))
            }
            .offset(x: 8, y: -8)
        }
    }
    
    var iconName: String {
        if attachment.contentType.starts(with: "image/") {
            return "photo"
        } else if attachment.contentType.starts(with: "application/pdf") {
            return "doc.fill"
        } else {
            return "doc"
        }
    }
}
