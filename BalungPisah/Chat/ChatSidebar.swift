import SwiftUI

struct ChatSidebar: View {
    @Binding var threads: [Thread]
    @Binding var isShowing: Bool
    @Binding var isLoading: Bool

    let onSelectChat: (Thread) -> Void
    let onNewChat: () -> Void
    let onRefresh: () -> Void
    var debugLogger: DebugLogger

    @Environment(\.colorScheme) var colorScheme

    private var background: Color {
        colorScheme == .dark
        ? Color(white: 0.08)
        : Color(white: 0.96)
    }

    var body: some View {
        VStack(spacing: 0) {

            HStack {
                Text("Riwayat")
                    .font(.title3)
                    .fontWeight(.semibold)

                Spacer()

                Button(action: {
                    debugLogger.log("Refresh button tapped")
                    onRefresh()
                }) {
                    Image( "reload")
                        .rotationEffect(.degrees(isLoading ? 360 : 0))
                        .animation(
                            isLoading
                            ? .linear(duration: 1).repeatForever(autoreverses: false)
                            : .default,
                            value: isLoading
                        )
                }
                .disabled(isLoading)
            }
            .padding()
            .background(background)

            Button(action: {
                debugLogger.log("New chat button tapped")
                onNewChat()
            }) {
                HStack(spacing: 12) {
                    Image("new_message")
                        .resizable()
                        .renderingMode(.template)
                        .foregroundColor(.purple)
                        .frame(width: 14, height: 14)

                    Text("Chat Baru")
                        .fontWeight(.medium)

                    Spacer()
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.accentColor.opacity(0.12))
                )
            }
            .padding(.horizontal)
            .padding(.bottom, 8)

            ScrollView {
                LazyVStack(spacing: 4) {

                    if isLoading && threads.isEmpty {
                        sidebarState(
                            icon: "refresh",
                            text: "Memuat riwayat…"
                        )
                    } else if threads.isEmpty {
                        sidebarState(
                            icon: "messages",
                            text: "Belum ada chat"
                        )
                    } else {
                        ForEach(threads) { thread in
                            ThreadRow(thread: thread)
                                .onTapGesture {
                                    debugLogger.log("Thread tapped: \(thread.title)")
                                    onSelectChat(thread)
                                }
                        }
                    }
                }
                .padding(.vertical, 8)
            }

            Spacer()
        }
        .frame(maxWidth: 300)
        .background(background)
        .offset(x: isShowing ? 0 : -320)
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: isShowing)
        .onTapGesture {
            debugLogger.log("Sidebar tapped")
        }
    }

    @ViewBuilder
    private func sidebarState(icon: String, text: String) -> some View {
        VStack(spacing: 12) {
            Image(icon)
                .resizable()
                .renderingMode(.template)
                .foregroundColor(.purple)
                .frame(width: 14, height: 14)

            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }
}

struct ThreadRow: View {
    let thread: Thread
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        HStack(spacing: 12) {

            Circle()
                .fill(Color.accentColor.opacity(0.2))
                .frame(width: 36, height: 36)
                .overlay(
                    Image("message")
                        .resizable()
                        .renderingMode(.template)
                        .foregroundColor(.purple)
                        .frame(width: 14, height: 14)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(thread.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)

                Text(timeAgo(from: thread.updatedDate))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    private func timeAgo(from date: Date) -> String {
        let now = Date()
        let components = Calendar.current.dateComponents(
            [.minute, .hour, .day],
            from: date,
            to: now
        )

        if let day = components.day, day > 0 {
            return "\(day) hari lalu"
        }
        if let hour = components.hour, hour > 0 {
            return "\(hour) jam lalu"
        }
        if let minute = components.minute, minute > 0 {
            return "\(minute) menit lalu"
        }
        return "Baru saja"
    }
}
