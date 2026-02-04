import Foundation
import Combine

@MainActor
class AttachmentService: ObservableObject {
    private let baseURL: String
    private let authToken: String
    
    @Published var attachments: [ThreadAttachment] = []
    @Published var attachmentCount: AttachmentCount?
    @Published var isUploading = false
    @Published var uploadError: String?
    
    init(baseURL: String, authToken: String) {
        self.baseURL = baseURL
        self.authToken = authToken
    }
    
    // Fetch attachments for a thread
    func fetchAttachments(threadId: String) async throws {
        let url = URL(string: "\(baseURL)/api/citizen-report-agent/threads/\(threadId)/attachments")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw NSError(domain: "AttachmentService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to fetch attachments"])
        }
        
        let apiResponse = try JSONDecoder().decode(APIResponse<[ThreadAttachment]>.self, from: data)
        
        if apiResponse.success, let attachments = apiResponse.data {
            self.attachments = attachments
        }
    }
    
    // Get attachment count
    func fetchAttachmentCount(threadId: String) async throws {
        let url = URL(string: "\(baseURL)/api/citizen-report-agent/threads/\(threadId)/attachments/count")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw NSError(domain: "AttachmentService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to fetch attachment count"])
        }
        
        let apiResponse = try JSONDecoder().decode(APIResponse<AttachmentCount>.self, from: data)
        
        if apiResponse.success, let count = apiResponse.data {
            self.attachmentCount = count
        }
    }
    
    // Upload attachment
    func uploadAttachment(threadId: String, fileURL: URL) async throws -> ThreadAttachment {
        isUploading = true
        uploadError = nil
        
        defer { isUploading = false }
        
        let url = URL(string: "\(baseURL)/api/citizen-report-agent/threads/\(threadId)/attachments")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        
        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        var body = Data()
        
        // Add file data
        let filename = fileURL.lastPathComponent
        let mimeType = mimeType(for: fileURL)
        
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        
        let fileData = try Data(contentsOf: fileURL)
        body.append(fileData)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        
        request.httpBody = body
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NSError(domain: "AttachmentService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid response"])
        }
        
        guard httpResponse.statusCode == 201 else {
            let errorMsg = String(data: data, encoding: .utf8) ?? "Upload failed"
            throw NSError(domain: "AttachmentService", code: httpResponse.statusCode, userInfo: [NSLocalizedDescriptionKey: errorMsg])
        }
        
        let apiResponse = try JSONDecoder().decode(APIResponse<ThreadAttachment>.self, from: data)
        
        guard apiResponse.success, let attachment = apiResponse.data else {
            throw NSError(domain: "AttachmentService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to parse attachment"])
        }
        
        // Refresh attachments list
        try await fetchAttachments(threadId: threadId)
        try await fetchAttachmentCount(threadId: threadId)
        
        return attachment
    }
    
    // Delete attachment
    func deleteAttachment(threadId: String, attachmentId: String) async throws {
        let url = URL(string: "\(baseURL)/api/citizen-report-agent/threads/\(threadId)/attachments/\(attachmentId)")!
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        
        let (_, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw NSError(domain: "AttachmentService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to delete attachment"])
        }
        
        // Refresh attachments list
        try await fetchAttachments(threadId: threadId)
        try await fetchAttachmentCount(threadId: threadId)
    }
    
    private func mimeType(for url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "gif": return "image/gif"
        case "pdf": return "application/pdf"
        case "doc": return "application/msword"
        case "docx": return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        default: return "application/octet-stream"
        }
    }
}
