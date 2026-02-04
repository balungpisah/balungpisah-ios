import SwiftUI
struct ThinkingIndicator: View {
    @State var animating = false
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        HStack {
            HStack(spacing: 8) {
                ForEach(0..<3) { index in
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 8, height: 8)
                        .opacity(animating ? 0.3 : 1.0)
                        .animation(
                            Animation.easeInOut(duration: 0.6)
                                .repeatForever()
                                .delay(Double(index) * 0.2),
                            value: animating
                        )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(colorScheme == .dark ? Color(white: 0.2) : Color(white: 0.95))
            .cornerRadius(20)

            Spacer(minLength: 40)
        }
        .onAppear {
            animating = true
        }
    }
}