import SwiftUI

struct DebugPanel: View {
    var logger: DebugLogger
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Debug Log")
                    .font(.caption)
                    .fontWeight(.bold)
                Spacer()
                Button("Clear") {
                    logger.clear()
                }
                .font(.caption)
            }
            .padding(8)
            .background(colorScheme == .dark ? Color(white: 0.2) : Color(white: 0.9))
            
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(logger.logs.indices, id: \.self) { index in
                        Text(logger.logs[index])
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(colorScheme == .dark ? .green : .blue)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
            }
            .frame(height: 150)
            .background(colorScheme == .dark ? Color.black : Color.white)
        }
        .border(Color.gray, width: 1)
    }
}
