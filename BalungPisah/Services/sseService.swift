import Foundation
import Observation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - SSE Event Types

enum SSEEventType: String {
    case messageStarted = "message.started"
    case blockCreated = "block.created"
    case blockDelta = "block.delta"
    case blockCompleted = "block.completed"
    case toolExecutionStarted = "tool.execution_started"
    case toolExecutionCompleted = "tool.execution_completed"
    case toolExecutionFailed = "tool.execution_failed"
    case messageUsage = "message.usage"
    case messageCompleted = "message.completed"
    case error = "error"
}

// MARK: - Event Data Models

struct MessageStartedEvent: Codable {
    let message_id: String
    let thread_id: String
    let role: String
    let model: String
    let timestamp: String
}

struct BlockCreatedEvent: Codable {
    let message_id: String
    let block_id: String
    let block_type: String
    let index: Int
    let tool_name: String?
    let tool_call_id: String?
}

struct BlockDeltaEvent: Codable {
    let message_id: String
    let block_id: String
    let block_type: String
    let delta: Delta
    let tool_name: String?
    let tool_call_id: String?
    let partial_arguments: String?
    
    struct Delta: Codable {
        let text: String?
        let arguments: String?
        let result: AnyCodable?
        let error: String?
        let success: Bool?
    }
}

struct BlockCompletedEvent: Codable {
    let message_id: String
    let block_id: String
    let block_type: String
    let final_content: String?
    let tool_name: String?
    let tool_call_id: String?
    let final_arguments: String?
    let parsed_arguments: AnyCodable?
    let success: Bool?
    let result: AnyCodable?
    let error: String?
    let execution_time_ms: Int?
}

struct ToolExecutionEvent: Codable {
    let message_id: String
    let block_id: String
    let tool_call_id: String
    let tool_name: String
    let arguments: AnyCodable?
    let success: Bool?
    let result: AnyCodable?  
    let error: ErrorDetail?
    let execution_time_ms: Int?
    let started_at: String?
    let completed_at: String?
    let failed_at: String?
    
    struct ErrorDetail: Codable {
        let code: String
        let message: String
        let details: String?
    }
}

struct MessageCompletedEvent: Codable {
    let message_id: String
    let thread_id: String
    let total_blocks: Int
    let finish_reason: String
    let timestamp: String
}

struct SSEErrorEvent: Codable {
    let type: String
    let message: String
}

// Helper for dynamic JSON
struct AnyCodable: Codable {
    let value: Any
    
    init(_ value: Any) {
        self.value = value
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map { $0.value }
        } else if let dict = try? container.decode([String: AnyCodable].self) {
            value = dict.mapValues { $0.value }
        } else {
            value = NSNull()
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let bool as Bool:
            try container.encode(bool)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let string as String:
            try container.encode(string)
        case let array as [Any]:
            try container.encode(array.map { AnyCodable($0) })
        case let dict as [String: Any]:
            try container.encode(dict.mapValues { AnyCodable($0) })
        default:
            try container.encodeNil()
        }
    }
}

// MARK: - Chat Request/Response Models

struct ChatRequest: Codable {
    let thread_id: String?
    let user_message_id: String?
    let content: String
}

// MARK: - SSE Service

@MainActor
@Observable
class SSEService {
    private var currentTask: URLSessionDataTask?
    private let decoder = JSONDecoder()
    
    // Event handlers
    var onMessageStarted: ((MessageStartedEvent) -> Void)?
    var onBlockCreated: ((BlockCreatedEvent) -> Void)?
    var onBlockDelta: ((BlockDeltaEvent) -> Void)?
    var onBlockCompleted: ((BlockCompletedEvent) -> Void)?
    var onToolExecutionStarted: ((ToolExecutionEvent) -> Void)?
    var onToolExecutionCompleted: ((ToolExecutionEvent) -> Void)?
    var onToolExecutionFailed: ((ToolExecutionEvent) -> Void)?
    var onMessageCompleted: ((MessageCompletedEvent) -> Void)?
    var onError: ((SSEErrorEvent) -> Void)?
    
    func sendMessage(
        content: String,
        threadId: String? = nil,
        userMessageId: String? = nil,
        authToken: String
    ) {
        // Cancel any existing stream
        cancel()
        
        guard let url = URL(string: "\(AppConfig.apiBaseURL)/api/citizen-report-agent/chat") else {
            let error = SSEErrorEvent(type: "client_error", message: "Invalid URL")
            onError?(error)
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        
        let chatRequest = ChatRequest(
            thread_id: threadId,
            user_message_id: userMessageId,
            content: content
        )
        
        do {
            request.httpBody = try JSONEncoder().encode(chatRequest)
        } catch {
            let sseError = SSEErrorEvent(type: "encoding_error", message: error.localizedDescription)
            onError?(sseError)
            return
        }
        
        let task = URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self = self else { return }
            
            if let error = error {
                Task { @MainActor in
                    let sseError = SSEErrorEvent(type: "network_error", message: error.localizedDescription)
                    self.onError?(sseError)
                }
                return
            }
            
            guard let httpResponse = response as? HTTPURLResponse else {
                Task { @MainActor in
                    let sseError = SSEErrorEvent(type: "response_error", message: "Invalid response")
                    self.onError?(sseError)
                }
                return
            }
            
            guard httpResponse.statusCode == 200 else {
                Task { @MainActor in
                    let message = "HTTP Error: \(httpResponse.statusCode)"
                    let sseError = SSEErrorEvent(type: "http_error", message: message)
                    self.onError?(sseError)
                }
                return
            }
            
            guard let data = data else { return }
            
            Task { @MainActor in
                self.parseSSEData(data)
            }
        }
        
        currentTask = task
        task.resume()
    }
    
    private func parseSSEData(_ data: Data) {
        guard let text = String(data: data, encoding: .utf8) else { return }
        
        let lines = text.components(separatedBy: "\n")
        var currentEvent: String?
        var currentData = ""
        
        for line in lines {
            if line.hasPrefix("event: ") {
                currentEvent = String(line.dropFirst(7))
            } else if line.hasPrefix("data: ") {
                currentData = String(line.dropFirst(6))
                
                // Process event when we have both event type and data
                if let eventType = currentEvent, !currentData.isEmpty {
                    handleEvent(type: eventType, data: currentData)
                    currentEvent = nil
                    currentData = ""
                }
            } else if line.hasPrefix(": ") {
                // Keepalive ping - ignore
                continue
            }
        }
    }
    
    private func handleEvent(type: String, data: String) {
        guard let eventType = SSEEventType(rawValue: type),
              let jsonData = data.data(using: .utf8) else {
            return
        }
        
        do {
            switch eventType {
            case .messageStarted:
                let event = try decoder.decode(MessageStartedEvent.self, from: jsonData)
                onMessageStarted?(event)
                
            case .blockCreated:
                let event = try decoder.decode(BlockCreatedEvent.self, from: jsonData)
                onBlockCreated?(event)
                
            case .blockDelta:
                let event = try decoder.decode(BlockDeltaEvent.self, from: jsonData)
                onBlockDelta?(event)
                
            case .blockCompleted:
                let event = try decoder.decode(BlockCompletedEvent.self, from: jsonData)
                onBlockCompleted?(event)
                
            case .toolExecutionStarted:
                let event = try decoder.decode(ToolExecutionEvent.self, from: jsonData)
                onToolExecutionStarted?(event)
                
            case .toolExecutionCompleted:
                let event = try decoder.decode(ToolExecutionEvent.self, from: jsonData)
                onToolExecutionCompleted?(event)
                
            case .toolExecutionFailed:
                let event = try decoder.decode(ToolExecutionEvent.self, from: jsonData)
                onToolExecutionFailed?(event)
                
            case .messageCompleted:
                let event = try decoder.decode(MessageCompletedEvent.self, from: jsonData)
                onMessageCompleted?(event)
                
            case .error:
                let event = try decoder.decode(SSEErrorEvent.self, from: jsonData)
                onError?(event)
                
            case .messageUsage:
                // Optional: handle usage statistics if needed
                break
            }
        } catch {
            let sseError = SSEErrorEvent(
                type: "parse_error",
                message: "Failed to parse \(type): \(error.localizedDescription)"
            )
            onError?(sseError)
        }
    }
    
    func cancel() {
        currentTask?.cancel()
        currentTask = nil
    }
}
