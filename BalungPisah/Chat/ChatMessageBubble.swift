import SwiftUI

struct MessageBubble: View {
    let message: ChatMessage
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if !message.isUser {
                // AI Avatar - smaller and cleaner
                Circle()
                    .fill(Color(red: 0.84, green: 0.69, blue: 0.38))
                    .frame(width: 28, height: 28)
                    .overlay(
                        Image("brain")
                            .resizable()
                            .renderingMode(.template)
                            .foregroundColor(.white)
                            .frame(width: 14, height: 14)
                    )
            }
            
            VStack(alignment: message.isUser ? .trailing : .leading, spacing: 6) {
                if message.isUser {
                    // User message bubble
                    Text(message.content)
                        .font(.system(size: 15))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(red: 0.84, green: 0.69, blue: 0.38))
                        .foregroundColor(.white)
                        .cornerRadius(18)
                        .frame(maxWidth: 280, alignment: .trailing)
                } else {
                    // AI message content
                    if message.blocks.isEmpty && !message.isStreaming {
                        Text(message.content)
                            .font(.system(size: 15))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(
                                colorScheme == .dark
                                    ? Color(white: 0.2)
                                    : Color(white: 0.95)
                            )
                            .foregroundColor(colorScheme == .dark ? .white : .black)
                            .cornerRadius(18)
                            .frame(maxWidth: 280, alignment: .leading)
                    } else {
                        ForEach(message.blocks) { block in
                            BlockView(block: block)
                        }
                        
                        if message.isStreaming {
                            HStack(spacing: 4) {
                                ForEach(0..<3) { index in
                                    Circle()
                                        .fill(Color.gray.opacity(0.6))
                                        .frame(width: 4, height: 4)
                                }
                                Text("mengetik...")
                                    .font(.system(size: 12))
                                    .foregroundColor(.gray)
                            }
                            .padding(.top, 2)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: message.isUser ? .trailing : .leading)
            
            if message.isUser {
                // User Avatar - smaller and cleaner
                Circle()
                    .fill(Color.blue)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Image("user")
                            .resizable()
                            .renderingMode(.template)
                            .foregroundColor(.white)
                            .frame(width: 14, height: 14)
                    )
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }
}

struct BlockView: View {
    let block: ContentBlock
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        switch block.type {
        case .text:
            TextBlockView(block: block)
        case .thought:
            ThoughtBlockView(block: block)
        case .toolCall:
            ToolCallBlockView(block: block)
        case .toolResult:
            ToolResultBlockView(block: block)
        }
    }
}

struct TextBlockView: View {
    let block: ContentBlock
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        if !block.content.isEmpty {
            Text(block.content)
                .font(.system(size: 15))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    colorScheme == .dark
                        ? Color(white: 0.2)
                        : Color(white: 0.95)
                )
                .foregroundColor(colorScheme == .dark ? .white : .black)
                .cornerRadius(18)
                .frame(maxWidth: 280, alignment: .leading)
        }
    }
}

struct ThoughtBlockView: View {
    let block: ContentBlock
    @State var isExpanded: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: { isExpanded.toggle() }) {
                HStack(spacing: 8) {
                    Image("brain")
                        .resizable()
                        .renderingMode(.template)
                        .foregroundColor(.purple)
                        .frame(width: 14, height: 14)
                    
                    Text("Thinking")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.purple)
                    
                    Spacer()
                    
                    Image(isExpanded ? "chevron_up" : "chevron_down")
                        .resizable()
                        .renderingMode(.template)
                        .foregroundColor(.purple)
                        .frame(width: 10, height: 10)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.purple.opacity(0.12))
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())
            
            if isExpanded && !block.content.isEmpty {
                Text(block.content)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.purple.opacity(0.06))
                    .cornerRadius(12)
            }
        }
        .frame(maxWidth: 280, alignment: .leading)
    }
}

struct ToolCallBlockView: View {
    let block: ContentBlock
    
    var body: some View {
        HStack(spacing: 10) {
            if block.isExecuting {
                ProgressView()
                    .scaleEffect(0.7)
                    .frame(width: 16, height: 16)
            } else {
                Image("tool")
                    .resizable()
                    .renderingMode(.template)
                    .foregroundColor(.orange)
                    .frame(width: 14, height: 14)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(block.toolName ?? "Tool")
                    .font(.system(size: 13, weight: .medium))
                
                if block.isExecuting {
                    Text("Executing...")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                } else if block.isComplete {
                    Text("Completed")
                        .font(.system(size: 11))
                        .foregroundColor(.green)
                }
            }
            
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.12))
        .cornerRadius(12)
        .frame(maxWidth: 280, alignment: .leading)
    }
}

struct ToolResultBlockView: View {
    let block: ContentBlock
    @State var isExpanded: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: { isExpanded.toggle() }) {
                HStack(spacing: 8) {
                    Image(block.toolSuccess == true ? "circle_check" : "xbox_x")
                        .resizable()
                        .renderingMode(.template)
                        .foregroundColor(block.toolSuccess == true ? .green : .red)
                        .frame(width: 14, height: 14)
                    
                    Text(block.toolName ?? "Tool Result")
                        .font(.system(size: 13, weight: .medium))
                    
                    Spacer()
                    
                    Image(isExpanded ? "chevron_up" : "chevron_down")
                        .resizable()
                        .renderingMode(.template)
                        .frame(width: 10, height: 10)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background((block.toolSuccess == true ? Color.green : Color.red).opacity(0.12))
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())
            
            if isExpanded {
                if let error = block.toolError {
                    Text(error)
                        .font(.system(size: 13))
                        .foregroundColor(.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.red.opacity(0.06))
                        .cornerRadius(12)
                } else if !block.content.isEmpty {
                    Text(block.content)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.green.opacity(0.06))
                        .cornerRadius(12)
                }
            }
        }
        .frame(maxWidth: 280, alignment: .leading)
    }
}
