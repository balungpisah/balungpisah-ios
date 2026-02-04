import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// NetworkClient for making authenticated requests to the Rust backend API
/// Uses tokens obtained from Logto authentication
public final class NetworkClient: @unchecked Sendable {
    public static let shared = NetworkClient()
    
    private let baseURL: String
    private let session: URLSession
    
    private init() {
        self.baseURL = AppConfig.apiBaseURL 
        self.session = URLSession.shared
    }
    
    /// Make an authenticated request to the Rust backend
    /// - Parameters:
    ///   - endpoint: API endpoint (e.g., "/api/chats")
    ///   - method: HTTP method
    ///   - body: Request body
    ///   - authState: AuthState containing Logto token
    public func request<T: Decodable>(
        endpoint: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        authState: AuthState? = nil
    ) async throws -> T {
        guard let url = URL(string: "\(baseURL)\(endpoint)") else {
            throw NetworkError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        // Add Logto token as Bearer token for Rust backend authentication
        if let authState = authState {
            do {
                // Get access token from AuthState
                let token = try await authState.getAccessToken()
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            } catch {
                throw NetworkError.unauthorized
            }
        }
        
        if let body = body {
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        
        let (data, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            // Handle 401 unauthorized - token might be expired
            if httpResponse.statusCode == 401 {
                throw NetworkError.unauthorized
            }
            throw NetworkError.httpError(statusCode: httpResponse.statusCode)
        }
        
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(T.self, from: data)
    }
    
    /// Make an authenticated request without expecting a response body
    public func requestNoResponse(
        endpoint: String,
        method: String = "POST",
        body: [String: Any]? = nil,
        authState: AuthState? = nil
    ) async throws {
        guard let url = URL(string: "\(baseURL)\(endpoint)") else {
            throw NetworkError.invalidURL
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        // Add Logto token as Bearer token for Rust backend authentication
        if let authState = authState {
            do {
                // Get access token from AuthState
                let token = try await authState.getAccessToken()
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            } catch {
                throw NetworkError.unauthorized
            }
        }
        
        if let body = body {
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        
        let (_, response) = try await session.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.invalidResponse
        }
        
        guard (200...299).contains(httpResponse.statusCode) else {
            if httpResponse.statusCode == 401 {
                throw NetworkError.unauthorized
            }
            throw NetworkError.httpError(statusCode: httpResponse.statusCode)
        }
    }
}

public enum NetworkError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case unauthorized
    case httpError(statusCode: Int)
    case decodingError
    
    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "URL tidak valid"
        case .invalidResponse:
            return "Respons tidak valid"
        case .unauthorized:
            return "Sesi berakhir. Silakan login kembali"
        case .httpError(let statusCode):
            return "HTTP Error: \(statusCode)"
        case .decodingError:
            return "Gagal memproses data"
        }
    }
}
