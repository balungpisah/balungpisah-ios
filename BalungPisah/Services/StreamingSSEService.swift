import Foundation
import Observation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@MainActor
@Observable
class StreamingSSEService: NSObject, URLSessionDataDelegate {
    private var session: URLSession!
    private var currentTask: URLSessionDataTask?
    private var buffer = ""
    private let decoder = JSONDecoder()
    
    var onMessageStarted: ((MessageStartedEvent) -> Void)?
    var onBlockCreated: ((BlockCreatedEvent) -> Void)?
    var onBlockDelta: ((BlockDeltaEvent) -> Void)?
    var onBlockCompleted: ((BlockCompletedEvent) -> Void)?
    var onToolExecutionStarted: ((ToolExecutionEvent) -> Void)?
    var onToolExecutionCompleted: ((ToolExecutionEvent) -> Void)?
    var onToolExecutionFailed: ((ToolExecutionEvent) -> Void)?
    var onMessageCompleted: ((MessageCompletedEvent) -> Void)?
    var onError: ((SSEErrorEvent) -> Void)?
    
    override init() {
        super.init()
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 300
        config.timeoutIntervalForResource = 300
        config.httpAdditionalHeaders = [
            "Accept": "text/event-stream",
            "Connection": "keep-alive"
        ]
        self.session = URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }
    
    func sendMessage(
        content: String,
        threadId: String? = nil,
        userMessageId: String? = nil,
        authToken: String,
        baseURL: String = AppConfig.apiBaseURL
    ) {
        cancel()
        
        print("🔵 Starting SSE connection")
        print("🔵 Base URL: \(baseURL)")
        print("🔵 Full URL: \(baseURL)/api/citizen-report-agent/chat")
        print("🔵 Thread ID: \(threadId ?? "nil")")
        
        guard let url = URL(string: "\(baseURL)/api/citizen-report-agent/chat") else {
            print("🔴 Invalid URL")
            let error = SSEErrorEvent(type: "client_error", message: "Invalid URL")
            onError?(error)
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("keep-alive", forHTTPHeaderField: "Connection")
        request.timeoutInterval = 300
        
        let chatRequest = ChatRequest(
            thread_id: threadId,
            user_message_id: userMessageId,
            content: content
        )
        
        do {
            request.httpBody = try JSONEncoder().encode(chatRequest)
            print("🟢 Request body encoded successfully")
        } catch {
            print("🔴 Encoding error: \(error)")
            let sseError = SSEErrorEvent(type: "encoding_error", message: error.localizedDescription)
            onError?(sseError)
            return
        }
        
        buffer = ""
        currentTask = session.dataTask(with: request)
        currentTask?.resume()
        print("🟢 SSE task started")
    }
    
    func cancel() {
        currentTask?.cancel()
        currentTask = nil
        buffer = ""
    }
    
    nonisolated func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        guard let httpResponse = response as? HTTPURLResponse else {
            print("🔴 Invalid response type")
            completionHandler(.cancel)
            return
        }
        
        print("🟢 Response status: \(httpResponse.statusCode)")
        
        if httpResponse.statusCode == 200 {
            completionHandler(.allow)
        } else {
            Task { @MainActor in
                let message = "HTTP Error: \(httpResponse.statusCode)"
                print("🔴 \(message)")
                let error = SSEErrorEvent(type: "http_error", message: message)
                self.onError?(error)
            }
            completionHandler(.cancel)
        }
    }
    
    nonisolated func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive data: Data
    ) {
        guard let text = String(data: data, encoding: .utf8) else {
            print("🔴 Failed to decode data as UTF-8")
            return
        }
        
        print("🟢 Received data: \(data.count) bytes")
        
        Task { @MainActor in
            self.buffer += text
            self.processBuffer()
        }
    }
    
    nonisolated func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        if let error = error {
            if (error as NSError).code != NSURLErrorCancelled {
                print("🔴 Connection error: \(error.localizedDescription)")
                Task { @MainActor in
                    let sseError = SSEErrorEvent(
                        type: "network_error",
                        message: error.localizedDescription
                    )
                    self.onError?(sseError)
                }
            } else {
                print("🟡 Connection cancelled")
            }
        } else {
            print("🟢 Connection completed successfully")
        }
    }
    
    private func processBuffer() {
        let lines = buffer.components(separatedBy: "\n")
        
        buffer = lines.last ?? ""
        
        var currentEvent: String?
        var currentData = ""
        
        for line in lines.dropLast() {
            if line.isEmpty {
                if let eventType = currentEvent, !currentData.isEmpty {
                    handleEvent(type: eventType, data: currentData)
                    currentEvent = nil
                    currentData = ""
                }
            } else if line.hasPrefix("event: ") {
                currentEvent = String(line.dropFirst(7))
            } else if line.hasPrefix("data: ") {
                currentData = String(line.dropFirst(6))
            } else if line.hasPrefix(": ") {
                continue
            }
        }
    }
    
    private func handleEvent(type: String, data: String) {
        print("🟢 Handling event: \(type)")
        
        guard let eventType = SSEEventType(rawValue: type),
              let jsonData = data.data(using: .utf8) else {
            print("🔴 Unknown event type or invalid data: \(type)")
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
                break
            }
        } catch {
            print("🔴 Parse error for \(type): \(error)")
            let sseError = SSEErrorEvent(
                type: "parse_error",
                message: "Failed to parse \(type): \(error.localizedDescription)"
            )
            onError?(sseError)
        }
    }
}
