import SwiftUI

struct AuthView: View {
    @Environment(AuthState.self) var auth
    
    @State var email: String = ""
    @State var password: String = ""
    @State var isSignUp: Bool = false
    @State var showVerification: Bool = false
    @State var registeredEmail: String = ""
    @State var showDebugPanel: Bool = true
    
    var body: some View {
        if showVerification {
            EmailVerificationView(email: registeredEmail) {
                showVerification = false
            }
        } else {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 32) {
                        Spacer()
                            .frame(height: 40)
                        
                        Image("balung_pisah")
                            .resizable()
                            .frame(width: 80, height: 80)
                        
                        VStack(spacing: 8) {
                            Text("Selamat Datang")
                                .font(.largeTitle)
                                .bold()
                            
                            Text("Untuk melanjutkan ke BalungPisah")
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.horizontal, 32)
                        
                        VStack(spacing: 16) {
                            TextField("Email", text: $email)
                                .textFieldStyle(.roundedBorder)
                                .textContentType(.emailAddress)
                            
                            SecureField("Password", text: $password)
                                .textFieldStyle(.roundedBorder)
                                .textContentType(isSignUp ? .newPassword : .password)
                        }
                        .padding(.horizontal, 32)
                        
                        Button {
                            Task {
                                do {
                                    if isSignUp {
                                        try await auth.register(email: email, password: password, username: nil)
                                        registeredEmail = email
                                        showVerification = true
                                    } else {
                                        try await auth.login(email: email, password: password)
                                    }
                                } catch {
                                }
                            }
                        } label: {
                            if auth.isLoading {
                                ProgressView()
                                    .progressViewStyle(.circular)
                                    .tint(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.blue)
                                    .cornerRadius(12)
                            } else {
                                Text(isSignUp ? "Daftar" : "Masuk")
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(12)
                            }
                        }
                        .disabled(auth.isLoading || email.isEmpty || password.isEmpty)
                        .padding(.horizontal, 32)
                        
                        Button {
                            isSignUp.toggle()
                        } label: {
                            Text(isSignUp ? "Sudah punya akun? Masuk" : "Belum punya akun? Daftar")
                                .font(.footnote)
                                .foregroundColor(.blue)
                        }
                        .disabled(auth.isLoading)
                        
                        Spacer()
                    }
                }
                
                if !auth.debugLog.isEmpty {
                    VStack(spacing: 0) {
                        HStack {
                            Text("Debug Log")
                                .font(.caption)
                                .bold()
                            Spacer()
                            Button {
                                showDebugPanel.toggle()
                            } label: {
                                Image(systemName: showDebugPanel ? "chevron.down" : "chevron.up")
                                    .font(.caption)
                            }
                        }
                        .padding(8)
                        .background(Color.gray.opacity(0.2))
                        
                        if showDebugPanel {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 4) {
                                    ForEach(auth.debugLog, id: \.self) { log in
                                        Text(log)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(log.contains("ERROR") ? .red : log.contains("SUCCESS") ? .green : .primary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(8)
                            }
                            .frame(height: 200)
                            .background(Color.black.opacity(0.05))
                        }
                    }
                }
            }
            .alert("Error", isPresented: .constant(auth.error != nil)) {
                Button("OK", role: .cancel) {
                    auth.error = nil
                }
            } message: {
                if let error = auth.error {
                    Text(error.errorDescription ?? "Terjadi kesalahan")
                }
            }
        }
    }
}
