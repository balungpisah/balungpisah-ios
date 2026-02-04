import SwiftUI

struct ContentView: View {
    @AppStorage("appearance") var appearance: String = "system"

    @Environment(AuthState.self) var auth
    
    @State var selectedTab = 0
    @State var isAppReady = false

    var body: some View {
        ZStack {
            if !isAppReady {
                SplashScreen()
            } else if !auth.isLoggedIn {
                AuthView()
            } else {
                TabView(selection: $selectedTab) {
                    ChatView()
                        .tabItem {
                            Image("icon_chat")
                            Text("Chat")
                        }
                        .tag(0)

                    DashboardView()
                        .tabItem {
                            Image("dashboard")
                            Text("Dashboard")
                        }
                        .tag(1)

                    ReportTrackingView()
                        .tabItem {
                            Image("report")
                            Text("Report")
                        }
                        .tag(2)

                    SettingsView()
                        .tabItem {
                            Image("settings")
                            Text("Settings")
                        }
                        .tag(3)
                }
            }
        }
        .preferredColorScheme(
            appearance == "dark" ? .dark :
            appearance == "light" ? .light : nil
        )
        .onAppear {
            // Show splash for 2 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                isAppReady = true
            }
        }
    }
}
