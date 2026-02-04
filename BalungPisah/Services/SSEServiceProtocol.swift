import Foundation

@MainActor
protocol SSEServiceProtocol {
    var onMessageStarted: ((MessageStartedEvent) -> Void)? { get set }
    var onBlockCreated: ((BlockCreatedEvent) -> Void)? { get set }
    var onBlockDelta: ((BlockDeltaEvent) -> Void)? { get set }
    var onBlockCompleted: ((BlockCompletedEvent) -> Void)? { get set }
    var onToolExecutionStarted: ((ToolExecutionEvent) -> Void)? { get set }
    var onToolExecutionCompleted: ((ToolExecutionEvent) -> Void)? { get set }
    var onToolExecutionFailed: ((ToolExecutionEvent) -> Void)? { get set }
    var onMessageCompleted: ((MessageCompletedEvent) -> Void)? { get set }
    var onError: ((SSEErrorEvent) -> Void)? { get set }
    
    func sendMessage(
        content: String,
        threadId: String?,
        userMessageId: String?,
        authToken: String,
        baseURL: String
    )
    
    func cancel()
}