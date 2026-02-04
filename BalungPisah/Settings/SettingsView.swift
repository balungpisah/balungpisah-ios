import SwiftUI

struct SettingsView: View {
    @Environment(AuthState.self) var auth
    @AppStorage("appearance") var appearance: String = "system"
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {

                    VStack(alignment: .leading, spacing: 16) {
                        Text("TAMPILAN")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 20)
                            .padding(.top, 20)

                        VStack(spacing: 0) {
                            Picker("Appearance", selection: $appearance) {
                                Text("Sistem").tag("system")
                                Text("Terang").tag("light")
                                Text("Gelap").tag("dark")
                            }
                            .pickerStyle(.segmented)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(colorScheme == .dark ? Color(white: 0.15) : Color.white)
                        }

                        Button("Keluar") {
                            Task {
                                await auth.logout()
                            }
                        }
                        .foregroundColor(.red)
                        .padding()
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        Text("TENTANG")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 20)
                            .padding(.top, 32)
                            .padding(.bottom, 12)

                        VStack(spacing: 0) {
                            SettingsRow(
                                title: "Nama Aplikasi",
                                value: "BalungPisah"
                            )

                            Divider()
                                .padding(.leading, 20)

                            SettingsRow(
                                title: "Versi",
                                value: "1.0.0"
                            )
                        }
                        .background(colorScheme == .dark ? Color(white: 0.15) : Color.white)
                        .cornerRadius(12)
                        .padding(.horizontal, 20)
                    }

                    VStack(spacing: 12) {
                        Image("balung_pisah")
                            .renderingMode(.original)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 60, height: 60)

                        VStack(spacing: 4) {
                            HStack(spacing: 0) {
                                Text("Balung")
                                    .foregroundColor(colorScheme == .dark ? .white : .black)
                                Text("Pisah")
                                    .foregroundColor(Color(red: 0.84, green: 0.69, blue: 0.38))
                            }
                            .font(.system(size: 24, weight: .bold))

                            Text("Rakyat urun data, AI menjernihkan,\nPejabat menuntaskan.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.top, 40)
                    .padding(.bottom, 20)
                }
            }
            .background(colorScheme == .dark ? Color.black : Color(red: 0.95, green: 0.95, blue: 0.97))
            .navigationTitle("Pengaturan")
        }
    }
}
