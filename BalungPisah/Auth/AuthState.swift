import Foundation
import Observation

public enum AuthError: Error, LocalizedError, Equatable {
    case invalidCredentials
    case emailNotVerified
    case networkError
    case userAlreadyExists
    case invalidToken
    case signInCancelled
    case invalidVerificationCode
    case unknown(String)
    
    public var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return "Email atau password salah"
        case .emailNotVerified:
            return "Email belum diverifikasi. Silakan cek inbox Anda"
        case .networkError:
            return "Koneksi bermasalah. Silakan coba lagi"
        case .userAlreadyExists:
            return "Email sudah terdaftar"
        case .invalidToken:
            return "Sesi tidak valid. Silakan login kembali"
        case .signInCancelled:
            return "Login dibatalkan"
        case .invalidVerificationCode:
            return "Kode verifikasi salah atau sudah kadaluarsa"
        case .unknown(let message):
            return message
        }
    }
    
    public static func == (lhs: AuthError, rhs: AuthError) -> Bool {
        switch (lhs, rhs) {
        case (.invalidCredentials, .invalidCredentials),
             (.emailNotVerified, .emailNotVerified),
             (.networkError, .networkError),
             (.userAlreadyExists, .userAlreadyExists),
             (.invalidToken, .invalidToken),
             (.signInCancelled, .signInCancelled),
             (.invalidVerificationCode, .invalidVerificationCode):
            return true
        case (.unknown(let lhsMessage), .unknown(let rhsMessage)):
            return lhsMessage == rhsMessage
        default:
            return false
        }
    }
}

@Observable
@MainActor
public final class AuthState {
    public var isLoading = false
    public var error: AuthError?
    public var debugLog: [String] = []
    
    private var accessToken: String?
    private var refreshToken: String?
    private var user: LogtoUser?
    private var m2mToken: String?
    private var m2mTokenExpiry: Date?
    private var pendingVerificationEmail: String?
    
    private let logtoEndpoint: String
    private let logtoAppId: String
    private let logtoAppSecret: String
    
    public init() {
        self.logtoEndpoint = AppConfig.logtoEndpoint
        self.logtoAppId = AppConfig.logtoAppId
        self.logtoAppSecret = AppConfig.logtoAppSecret
    }
    
    private func addDebugLog(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        debugLog.append("[\(timestamp)] \(message)")
        print(message)
    }
    
    private func getM2MToken() async throws -> String {
        if let token = m2mToken, let expiry = m2mTokenExpiry, expiry > Date() {
            addDebugLog("Using cached M2M token")
            return token
        }
        
        let tokenUrl = "\(logtoEndpoint)/oidc/token"
        addDebugLog("Getting M2M token from: \(tokenUrl)")
        
        guard let url = URL(string: tokenUrl) else {
            addDebugLog("ERROR: Invalid M2M token URL")
            throw AuthError.networkError
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        let formData = [
            "grant_type": "client_credentials",
            "client_id": logtoAppId,
            "client_secret": logtoAppSecret,
            "resource": "https://default.logto.app/api",
            "scope": "all"
        ]
        
        let formBody = formData.map { key, value in
            let encodedKey = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? key
            let encodedValue = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
            return "\(encodedKey)=\(encodedValue)"
        }.joined(separator: "&")
        
        request.httpBody = formBody.data(using: .utf8)
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                addDebugLog("ERROR: Invalid M2M response")
                throw AuthError.networkError
            }
            
            addDebugLog("M2M response status: \(httpResponse.statusCode)")
            
            if let responseString = String(data: data, encoding: .utf8) {
                addDebugLog("M2M response body: \(responseString)")
            }
            
            guard httpResponse.statusCode == 200 else {
                addDebugLog("ERROR: M2M token failed with status \(httpResponse.statusCode)")
                throw AuthError.unknown("M2M token request failed: \(httpResponse.statusCode)")
            }
            
            let tokenResponse = try JSONDecoder().decode(M2MTokenResponse.self, from: data)
            
            self.m2mToken = tokenResponse.accessToken
            self.m2mTokenExpiry = Date().addingTimeInterval(TimeInterval(tokenResponse.expiresIn - 300))
            
            addDebugLog("SUCCESS: Got M2M token (expires in \(tokenResponse.expiresIn)s)")
            return tokenResponse.accessToken
            
        } catch let error as AuthError {
            throw error
        } catch {
            addDebugLog("ERROR: M2M token exception - \(error.localizedDescription)")
            throw AuthError.networkError
        }
    }

    public var isLoggedIn: Bool {
        return accessToken != nil && user != nil
    }
    
    public var currentUser: LogtoUser? {
        return user
    }
    
    public func register(email: String, password: String, username: String?) async throws {
        isLoading = true
        error = nil
        debugLog = []
        defer { isLoading = false }
        
        addDebugLog("=== STARTING REGISTRATION ===")
        addDebugLog("Email: \(email)")
        
        let m2mToken = try await getM2MToken()
        
        let registerUrl = "\(logtoEndpoint)/api/users"
        addDebugLog("Register URL: \(registerUrl)")
        
        guard let url = URL(string: registerUrl) else {
            addDebugLog("ERROR: Invalid register URL")
            let authError = AuthError.networkError
            self.error = authError
            throw authError
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(m2mToken)", forHTTPHeaderField: "Authorization")
        
        let registerData: [String: Any] = [
            "username": username ?? email.components(separatedBy: "@").first ?? "user",
            "primaryEmail": email,
            "password": password
        ]
        
        addDebugLog("Register payload: \(registerData)")
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: registerData)
            
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                addDebugLog("ERROR: Invalid HTTP response")
                let authError = AuthError.networkError
                self.error = authError
                throw authError
            }
            
            addDebugLog("Register response status: \(httpResponse.statusCode)")
            
            if let responseString = String(data: data, encoding: .utf8) {
                addDebugLog("Register response body: \(responseString)")
            }
            
            if httpResponse.statusCode == 409 || httpResponse.statusCode == 422 {
                addDebugLog("ERROR: User already exists")
                let authError = AuthError.userAlreadyExists
                self.error = authError
                throw authError
            }
            
            guard httpResponse.statusCode == 200 || httpResponse.statusCode == 201 else {
                addDebugLog("ERROR: Server error \(httpResponse.statusCode)")
                let authError = AuthError.unknown("Server error: \(httpResponse.statusCode)")
                self.error = authError
                throw authError
            }
            
            addDebugLog("SUCCESS: User registered")
            self.pendingVerificationEmail = email
            try await sendVerificationCode(email: email)
            
        } catch let error as AuthError {
            self.error = error
            throw error
        } catch {
            addDebugLog("ERROR: Registration exception - \(error.localizedDescription)")
            let authError = AuthError.networkError
            self.error = authError
            throw authError
        }
    }
    
    public func sendVerificationCode(email: String) async throws {
        isLoading = true
        error = nil
        defer { isLoading = false }
        
        addDebugLog("=== SENDING VERIFICATION CODE ===")
        addDebugLog("Email: \(email)")
        
        let m2mToken = try await getM2MToken()
        
        let verificationUrl = "\(logtoEndpoint)/api/verification-codes"
        addDebugLog("Verification URL: \(verificationUrl)")
        
        guard let url = URL(string: verificationUrl) else {
            addDebugLog("ERROR: Invalid verification URL")
            let authError = AuthError.networkError
            self.error = authError
            throw authError
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(m2mToken)", forHTTPHeaderField: "Authorization")
        
        let verificationData: [String: Any] = [
            "email": email
        ]
        
        addDebugLog("Verification payload: \(verificationData)")
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: verificationData)
            
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                addDebugLog("ERROR: Invalid HTTP response")
                let authError = AuthError.networkError
                self.error = authError
                throw authError
            }
            
            addDebugLog("Verification response status: \(httpResponse.statusCode)")
            
            if data.count > 0 {
                if let responseString = String(data: data, encoding: .utf8) {
                    addDebugLog("Verification response body: \(responseString)")
                }
            } else {
                addDebugLog("Verification response: (empty body - 204 No Content)")
            }
            
            guard httpResponse.statusCode == 200 || httpResponse.statusCode == 204 else {
                addDebugLog("ERROR: Failed with status \(httpResponse.statusCode)")
                let authError = AuthError.unknown("Failed to send verification code: \(httpResponse.statusCode)")
                self.error = authError
                throw authError
            }
            
            self.pendingVerificationEmail = email
            addDebugLog("SUCCESS: Verification code sent to \(email)")
            
        } catch let error as AuthError {
            self.error = error
            throw error
        } catch {
            addDebugLog("ERROR: Send code exception - \(error.localizedDescription)")
            let authError = AuthError.networkError
            self.error = authError
            throw authError
        }
    }
    
    public func verifyEmail(code: String, email: String) async throws {
        isLoading = true
        error = nil
        defer { isLoading = false }
        
        addDebugLog("=== VERIFYING EMAIL ===")
        addDebugLog("Email: \(email), Code: \(code)")
        
        let m2mToken = try await getM2MToken()
        
        let verifyUrl = "\(logtoEndpoint)/api/verification-codes/verify"
        addDebugLog("Verify URL: \(verifyUrl)")
        
        guard let url = URL(string: verifyUrl) else {
            addDebugLog("ERROR: Invalid verify URL")
            let authError = AuthError.networkError
            self.error = authError
            throw authError
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(m2mToken)", forHTTPHeaderField: "Authorization")
        
        let verifyData: [String: Any] = [
            "email": email,
            "verificationCode": code
        ]
        
        addDebugLog("Verify payload: \(verifyData)")
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: verifyData)
            
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                addDebugLog("ERROR: Invalid HTTP response")
                let authError = AuthError.networkError
                self.error = authError
                throw authError
            }
            
            addDebugLog("Verify response status: \(httpResponse.statusCode)")
            
            if data.count > 0 {
                if let responseString = String(data: data, encoding: .utf8) {
                    addDebugLog("Verify response body: \(responseString)")
                }
            } else {
                addDebugLog("Verify response: (empty body)")
            }
            
            if httpResponse.statusCode == 400 || httpResponse.statusCode == 401 || httpResponse.statusCode == 404 {
                addDebugLog("ERROR: Invalid code or verification not found")
                let authError = AuthError.invalidVerificationCode
                self.error = authError
                throw authError
            }
            
            guard httpResponse.statusCode == 200 || httpResponse.statusCode == 204 else {
                addDebugLog("ERROR: Verification failed with \(httpResponse.statusCode)")
                let authError = AuthError.unknown("Verification failed: \(httpResponse.statusCode)")
                self.error = authError
                throw authError
            }
            
            addDebugLog("SUCCESS: Email verified!")
            self.pendingVerificationEmail = nil
            
        } catch let error as AuthError {
            self.error = error
            throw error
        } catch {
            addDebugLog("ERROR: Verify exception - \(error.localizedDescription)")
            let authError = AuthError.invalidVerificationCode
            self.error = authError
            throw authError
        }
    }
    
    public func resendVerificationEmail(email: String) async throws {
        try await sendVerificationCode(email: email)
    }
    
    public func login(email: String, password: String) async throws {
        isLoading = true
        error = nil
        defer { isLoading = false }
        
        let loginUrl = "\(AppConfig.apiBaseURL)/api/auth/login"
        
        guard let url = URL(string: loginUrl) else {
            let authError = AuthError.networkError
            self.error = authError
            throw authError
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        
        let loginData: [String: Any] = [
            "email": email,
            "password": password
        ]
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: loginData)
            
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                addDebugLog("ERROR: Invalid login response")
                let authError = AuthError.networkError
                self.error = authError
                throw authError
            }
            
            addDebugLog("Login response status: \(httpResponse.statusCode)")
            
            
            if let responseString = String(data: data, encoding: .utf8) {
                addDebugLog("Login response body: \(responseString)")
            }
            
            if httpResponse.statusCode == 400 || httpResponse.statusCode == 401 {
                let authError = AuthError.invalidCredentials
                self.error = authError
                throw authError
            }
            
            guard httpResponse.statusCode == 200 else {
                let authError = AuthError.unknown("Server error: \(httpResponse.statusCode)")
                self.error = authError
                throw authError
            }
            
            do {
                let root = try JSONDecoder().decode(RootResponse.self, from: data)
                if let loginData = root.data {
                    self.accessToken = loginData.accessToken
                    self.refreshToken = loginData.refreshToken
                    self.user = loginData.user
                }
            } catch {
                addDebugLog("Login response Decoding failed: \(error)")
                print("Decoding failed: \(error)")
            }
                        
            
        } catch let error as AuthError {
            self.error = error
            throw error
        } catch {
            print("Login error: \(error)")
            let authError = AuthError.invalidCredentials
            self.error = authError
            throw authError
        }
    }
    
    public func logout() async {
        isLoading = true
        defer { isLoading = false }
        
        accessToken = nil
        refreshToken = nil
        user = nil
        m2mToken = nil
        m2mTokenExpiry = nil
        pendingVerificationEmail = nil
        debugLog = []
    }
    
    public func getAccessToken(for resource: String? = nil) async throws -> String {
        guard let token = accessToken else {
            throw AuthError.invalidToken
        }
        
        return token
    }
    
    public func refreshAccessToken() async throws {
        guard let refreshToken = refreshToken else {
            throw AuthError.invalidToken
        }
        
        let refreshUrl = "\(AppConfig.apiBaseURL)/api/auth/refresh"
        
        guard let url = URL(string: refreshUrl) else {
            throw AuthError.networkError
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let refreshData: [String: Any] = [
            "refreshToken": refreshToken
        ]
        
        request.httpBody = try? JSONSerialization.data(withJSONObject: refreshData)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        let tokenResponse = try JSONDecoder().decode(RefreshResponse.self, from: data)
        
        self.accessToken = tokenResponse.accessToken
        if let newRefreshToken = tokenResponse.refreshToken {
            self.refreshToken = newRefreshToken
        }
    }
}

public struct LogtoUser: Codable {
    public let id: String
    public let name: String?
    public let username: String?
    public let email: String?
    public let emailVerified: Bool?
    public let avatar: String?

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case username
        case email
        case emailVerified = "email_verified"
        case avatar
    }
}

struct RootResponse: Codable {
    let success: Bool
    let message: String?
    let data: LoginResponse?
    let errors: [String]?
}

private struct RegisterResponse: Codable {
    let accessToken: String
}

struct LoginResponse: Codable {
    let accessToken: String
    let refreshToken: String?
    let expiresIn: Int64
    let tokenType: String
    let user: LogtoUser

    private enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
        case tokenType = "token_type"
        case user
    }
}

private struct RefreshResponse: Codable {
    let accessToken: String
    let refreshToken: String?
}

private struct M2MTokenResponse: Codable {
    let accessToken: String
    let expiresIn: Int
    let tokenType: String
    
    private enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case expiresIn = "expires_in"
        case tokenType = "token_type"
    }
}
