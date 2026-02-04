import Foundation
import Observation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - API Response Models

struct APIResponse<T: Codable>: Codable {
    let success: Bool
    let message: String?
    let data: T?
    let errors: [String]?
    let meta: AnyCodable?
}

// MARK: - Thread Models

struct Thread: Identifiable, Codable {
    let id: String
    let title: String
    let created_at: String
    let updated_at: String
    let message_count: Int?
    
    var createdDate: Date {
        ISO8601DateFormatter().date(from: created_at) ?? Date()
    }
    
    var updatedDate: Date {
        ISO8601DateFormatter().date(from: updated_at) ?? Date()
    }
}

struct ThreadDetail: Codable {
    let id: String
    let title: String
    let message_count: Int
    let created_at: String
    let updated_at: String
}

// MARK: - Message Models

struct MessageResponse: Codable {
    let id: String
    let thread_id: String
    let episode_id: String?
    let role: String
    let content: String
    let created_at: String
    
    var createdDate: Date {
        ISO8601DateFormatter().date(from: created_at) ?? Date()
    }
    
    // Convert to ChatMessage for UI
    func toChatMessage() -> ChatMessage {
        // Parse content blocks if it's JSON, otherwise treat as plain text
        let blocks: [ContentBlock]
        let displayContent: String
        
        if role == "assistant", let data = content.data(using: .utf8),
           let contentBlocks = try? JSONDecoder().decode([ContentBlockResponse].self, from: data) {
            blocks = contentBlocks.map { $0.toContentBlock() }
            displayContent = blocks
                .filter { $0.type == .text }
                .map { $0.content }
                .joined(separator: "\n")
        } else {
            blocks = []
            displayContent = content
        }
        
        return ChatMessage(
            id: id,
            content: displayContent,
            isUser: role == "user",
            blocks: blocks,
            isStreaming: false,
            timestamp: createdDate
        )
    }
}

struct ContentBlockResponse: Codable {
    let block_id: String
    let block_type: String
    let content: String
    let tool_name: String?
    let tool_call_id: String?
    let tool_success: Bool?
    let tool_error: String?
    
    func toContentBlock() -> ContentBlock {
        ContentBlock(
            id: block_id,
            type: BlockType(rawValue: block_type) ?? .text,
            content: content,
            isComplete: true,
            isExecuting: false,
            toolName: tool_name,
            toolCallId: tool_call_id
        )
    }
}

// MARK: - API Service

@MainActor
@Observable
class ChatAPIService {
    private let baseURL: String
    private let authToken: String
    private let session: URLSession
    
    init(baseURL: String, authToken: String) {
        self.baseURL = baseURL
        self.authToken = authToken
        
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 60
        config.httpAdditionalHeaders = [
            "Accept": "application/json",
            "Content-Type": "application/json"
        ]
        self.session = URLSession(configuration: config)
    }
    
    // MARK: - Thread Endpoints
    
    /// Get list of user's conversation threads
    func getThreads() async throws -> [Thread] {
        let url = URL(string: "\(baseURL)/api/citizen-report-agent/threads")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            throw APIError.httpError(statusCode: httpResponse.statusCode)
        }
        
        let apiResponse = try JSONDecoder().decode(APIResponse<[Thread]>.self, from: data)
        
        guard apiResponse.success, let threads = apiResponse.data else {
            let errorMessage = apiResponse.errors?.first ?? apiResponse.message ?? "Unknown error"
            throw APIError.apiError(message: errorMessage)
        }
        
        return threads
    }
    
    /// Get thread details by ID
    func getThread(id: String) async throws -> ThreadDetail {
        let url = URL(string: "\(baseURL)/api/citizen-report-agent/threads/\(id)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            throw APIError.httpError(statusCode: httpResponse.statusCode)
        }
        
        let apiResponse = try JSONDecoder().decode(APIResponse<ThreadDetail>.self, from: data)
        
        guard apiResponse.success, let thread = apiResponse.data else {
            let errorMessage = apiResponse.errors?.first ?? apiResponse.message ?? "Unknown error"
            throw APIError.apiError(message: errorMessage)
        }
        
        return thread
    }
    
    /// Get messages in a thread
    func getMessages(threadId: String) async throws -> [MessageResponse] {
        let url = URL(string: "\(baseURL)/api/citizen-report-agent/threads/\(threadId)/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            throw APIError.httpError(statusCode: httpResponse.statusCode)
        }
        
        let apiResponse = try JSONDecoder().decode(APIResponse<[MessageResponse]>.self, from: data)
        
        guard apiResponse.success, let messages = apiResponse.data else {
            let errorMessage = apiResponse.errors?.first ?? apiResponse.message ?? "Unknown error"
            throw APIError.apiError(message: errorMessage)
        }
        
        return messages
    }
    
    // MARK: - Convenience Methods
    
    /// Load a complete thread with all its messages
    func loadThread(id: String) async throws -> (thread: ThreadDetail, messages: [ChatMessage]) {
        async let thread = getThread(id: id)
        async let messages = getMessages(threadId: id)
        
        let (threadDetail, messageResponses) = try await (thread, messages)
        let chatMessages = messageResponses.map { $0.toChatMessage() }
        
        return (threadDetail, chatMessages)
    }
}

// MARK: - Error Types

enum APIError: LocalizedError {
    case invalidResponse
    case httpError(statusCode: Int)
    case apiError(message: String)
    case decodingError(Error)
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from server"
        case .httpError(let statusCode):
            return "HTTP error: \(statusCode)"
        case .apiError(let message):
            return message
        case .decodingError(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        }
    }
}
