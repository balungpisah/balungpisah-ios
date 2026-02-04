import SwiftUI
import Observation

@Observable
class DebugLogger {
    var logs: [String] = []
    
    func log(_ message: String) {
        let timestamp = Date().formatted(date: .omitted, time: .standard)
        let logMessage = "[\(timestamp)] \(message)"
        logs.insert(logMessage, at: 0)
        
        // Keep only last 50 logs
        if logs.count > 50 {
            logs.removeLast()
        }
        
        print(logMessage)
    }
    
    func clear() {
        logs.removeAll()
    }
}
