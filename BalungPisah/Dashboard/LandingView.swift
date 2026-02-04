import SwiftUI

struct LandingView: View {
    @Binding var inputText: String
    let onSend: @MainActor @Sendable () -> Void
    var debugLogger: DebugLogger
    @Environment(\.colorScheme) var colorScheme
    @State var textFieldFrame: CGRect = .zero

    var body: some View {
        VStack(spacing: 0) {
            VStack {
                Spacer()

                VStack(spacing: 24) {
                    Image("balung_pisah")
                        .renderingMode(.original)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 80, height: 80)
                        .shadow(color: Color.blue.opacity(0.3), radius: 8, x: 0, y: 4)

                    VStack(spacing: 12) {
                        HStack(spacing: 0) {
                            Text("Balung")
                                .foregroundColor(colorScheme == .dark ? .white : .black)
                            Text("Pisah")
                                .foregroundColor(Color(red: 0.84, green: 0.69, blue: 0.38))
                        }
                        .font(.system(size: 40, weight: .bold))

                        Text("Rakyat urun data, AI menjernihkan,\nPejabat menuntaskan.")
                            .font(.system(size: 18))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                    }
                }

                Spacer()

                VStack(spacing: 16) {
                    Text("Mulai percakapan")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 12) {
                        TextField("Ketik pesan...", text: $inputText)
                            .keyboardType(.default)
                            .textInputAutocapitalization(.sentences)
                            .autocorrectionDisabled(false)
                            .textFieldStyle(.plain)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .padding(.horizontal, 16)
                            .background(
                                GeometryReader { geometry in
                                    Color.clear
                                        .onAppear {
                                            textFieldFrame = geometry.frame(in: .global)
                                            debugLogger.log("TextField frame: \(textFieldFrame)")
                                        }
                                }
                            )
                            .background(colorScheme == .dark ? Color(white: 0.15) : Color.white)
                            .cornerRadius(24)
                            .overlay(
                                RoundedRectangle(cornerRadius: 24)
                                    .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                            )
                            .onTapGesture {
                                debugLogger.log("TextField tapped!")
                            }
                            .onChange(of: inputText) { oldValue, newValue in
                                debugLogger.log("Text changed: '\(newValue)'")
                            }
                        
                        Button(action: {
                            debugLogger.log("Send button tapped")
                            onSend()
                        }) {
                            let isEmpty = inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            let grayColor = Color.gray.opacity(0.3)
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: isEmpty ? [grayColor, grayColor] : [Color(red: 0.4, green: 0.6, blue: 1.0), Color(red: 0.5, green: 0.3, blue: 0.9)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 48, height: 48)
                                .overlay(
                                    Image("send")
                                        .resizable()
                                        .renderingMode(.template)
                                        .foregroundColor(.white)
                                        .frame(width: 20, height: 20)
                                )
                        }
                        .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.horizontal, 24)
                    .background(Color.clear)
                    .onTapGesture {
                        debugLogger.log("HStack area tapped")
                    }
                }
                .padding(.bottom, 32)

                Spacer()
            }
            .onTapGesture {
                debugLogger.log("VStack (main) tapped")
            }
            
        }
        .onAppear {
            debugLogger.log("LandingView appeared")
        }
    }
}
