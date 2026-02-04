import Foundation

// MARK: - Content Block Types

enum BlockType: String, Codable, Equatable {
    case text
    case thought
    case toolCall = "tool_call"
    case toolResult = "tool_result"
}

// MARK: - Content Block

struct ContentBlock: Identifiable, Codable, Equatable {
    let id: String
    let type: BlockType
    var content: String
    var isComplete: Bool
    var isExecuting: Bool
    var toolName: String?
    var toolCallId: String?
    var toolSuccess: Bool?
    var toolError: String?
    
    init(
        id: String,
        type: BlockType,
        content: String = "",
        isComplete: Bool = false,
        isExecuting: Bool = false,
        toolName: String? = nil,
        toolCallId: String? = nil
    ) {
        self.id = id
        self.type = type
        self.content = content
        self.isComplete = isComplete
        self.isExecuting = isExecuting
        self.toolName = toolName
        self.toolCallId = toolCallId
    }
}

// MARK: - Chat Message

struct ChatMessage: Identifiable, Codable {
    let id: String
    let content: String
    let isUser: Bool
    var blocks: [ContentBlock]
    var isStreaming: Bool
    var timestamp: Date
    
    init(
        id: String = UUID().uuidString,
        content: String,
        isUser: Bool,
        blocks: [ContentBlock] = [],
        isStreaming: Bool = false,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.content = content
        self.isUser = isUser
        self.blocks = blocks
        self.isStreaming = isStreaming
        self.timestamp = timestamp
    }
    
    var displayContent: String {
        if isUser {
            return content
        } else {
            return blocks
                .filter { $0.type == .text }
                .map { $0.content }
                .joined(separator: "\n")
        }
    }
}

// MARK: - Chat History

struct ChatHistory: Identifiable, Codable {
    let id: String
    let title: String
    let lastMessage: String
    let timestamp: Date
}

struct ThreadAttachment: Identifiable, Codable {
    let id: String
    let threadId: String
    let fileId: String
    let originalFilename: String
    let contentType: String
    let fileSize: Int64
    let url: String
    let createdAt: String
    
    enum CodingKeys: String, CodingKey {
        case id, fileId = "file_id", threadId = "thread_id"
        case originalFilename = "original_filename"
        case contentType = "content_type", fileSize = "file_size"
        case url, createdAt = "created_at"
    }
}

struct AttachmentCount: Codable {
    let count: Int64
    let maxAllowed: Int64
    let canUpload: Bool
    
    enum CodingKeys: String, CodingKey {
        case count, maxAllowed = "max_allowed", canUpload = "can_upload"
    }
}

// Update CreateReportResult for the new payload structure
struct CreateReportResult: Codable {
    let success: Bool
    let action: String
    let message: String
    let referenceNumber: String?
    let reportId: String?
    let willBeProcessed: Bool?
    let error: String?
    
    enum CodingKeys: String, CodingKey {
        case success, action, message
        case referenceNumber = "reference_number"
        case reportId = "report_id"
        case willBeProcessed = "will_be_processed"
        case error
    }
}