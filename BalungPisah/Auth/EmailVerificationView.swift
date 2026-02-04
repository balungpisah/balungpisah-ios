import SwiftUI

struct EmailVerificationView: View {
    @Environment(AuthState.self) var auth
    
    let email: String
    let onVerified: () -> Void
    
    @State var verificationCode: String = ""
    @State var showSuccessMessage: Bool = false
    @State var showResendMessage: Bool = false
    @State var hasRequestedCode: Bool = false
    @State var showDebugPanel: Bool = true
    
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 12) {
                        Image(systemName: "envelope.badge.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.blue)
                        
                        Text("Verifikasi Email")
                            .font(.title2)
                            .bold()
                        
                        Text(email)
                            .font(.headline)
                            .foregroundColor(.secondary)
                        
                        Text("Kami akan mengirim kode verifikasi 6 digit ke email Anda")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    
                    if !hasRequestedCode {
                        Button {
                            Task {
                                do {
                                    try await auth.sendVerificationCode(email: email)
                                    hasRequestedCode = true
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
                                Text("Kirim Kode Verifikasi")
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.blue)
                                    .foregroundColor(.white)
                                    .cornerRadius(12)
                            }
                        }
                        .padding(.horizontal, 32)
                        .disabled(auth.isLoading)
                    } else {
                        VStack(spacing: 16) {
                            VStack(spacing: 8) {
                                Text("Masukkan kode verifikasi")
                                    .font(.subheadline)
                                
                                TextField("Kode 6 digit", text: $verificationCode)
                                    .textFieldStyle(.roundedBorder)
                                    .keyboardType(.numberPad)
                            }
                            .padding(.horizontal, 32)
                            
                            Button {
                                Task {
                                    do {
                                        try await auth.verifyEmail(code: verificationCode, email: email)
                                        showSuccessMessage = true
                                        
                                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                                        onVerified()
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
                                    Text("Verifikasi")
                                        .frame(maxWidth: .infinity)
                                        .padding()
                                        .background(Color.blue)
                                        .foregroundColor(.white)
                                        .cornerRadius(12)
                                }
                            }
                            .padding(.horizontal, 32)
                            .disabled(verificationCode.count != 6 || auth.isLoading)
                            
                            if showSuccessMessage {
                                HStack(spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                    Text("Email berhasil diverifikasi!")
                                        .foregroundColor(.green)
                                }
                                .font(.subheadline)
                            }
                            
                            if showResendMessage {
                                HStack(spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                    Text("Kode verifikasi telah dikirim ulang")
                                        .foregroundColor(.green)
                                }
                                .font(.subheadline)
                            }
                            
                            Button {
                                Task {
                                    do {
                                        try await auth.resendVerificationEmail(email: email)
                                        showResendMessage = true
                                        
                                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                                        showResendMessage = false
                                    } catch {
                                    }
                                }
                            } label: {
                                Text("Kirim ulang kode")
                                    .font(.footnote)
                                    .foregroundColor(.blue)
                            }
                            .disabled(auth.isLoading)
                        }
                    }
                    
                    Spacer()
                        .frame(height: 40)
                }
                .padding(.top, 32)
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
