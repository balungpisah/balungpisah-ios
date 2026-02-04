import SwiftUI
struct SplashScreen: View {
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        ZStack {
            colorScheme == .dark ? Color.black.ignoresSafeArea() : Color.white.ignoresSafeArea()
            VStack(spacing: 24) {
                Image("balung_pisah")
                    .renderingMode(.original)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 120, height: 120)

                VStack(spacing: 8) {
                    HStack(spacing: 0) {
                        Text("Balung")
                            .foregroundColor(colorScheme == .dark ? .white : .black)
                        Text("Pisah")
                            .foregroundColor(Color(red: 0.84, green: 0.69, blue: 0.38))
                    }
                    .font(.system(size: 40, weight: .bold))

                    Text("Gotong Royong Menyambung yang terpisah.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}