import SwiftUI
struct ReportTrackingView: View {
    @Environment(AuthState.self) var auth
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Text("Lacak status laporan Anda di sini")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
            }
            .background(colorScheme == .dark ? Color.black : Color(red: 0.95, green: 0.95, blue: 0.97))
            .navigationTitle("Laporan Saya")
        }
    }
}
