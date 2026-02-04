import SwiftUI
import PhotosUI

struct ChatView: View {
    @Environment(AuthState.self) var auth
    @State var messages: [ChatMessage] = []
    @State var inputText = ""
    @State var isThinking = false
    @State var showingSidebar = false
    @State var currentThreadId: String? = nil
    @State var chatHistories: [Thread] = []
    @State var isLoadingHistory = false
    @State var errorMessage: String?
    @State var loadTask: Task<Void, Never>? = nil
    @State var isThreadClosed = false
    @State var closureMessage: String?
    @State var showClosedNotification = false
    @GestureState var dragOffset: CGFloat = 0
    @Environment(\.colorScheme) var colorScheme
    
    @State var debugLogger = DebugLogger()
    
    @State var sseService = StreamingSSEService()
    @State var apiService: ChatAPIService?
    @State var attachmentService: AttachmentService?
    @State var currentMessageId: String?
    @State var currentBlocks: [String: ContentBlock] = [:]
    
    @State private var showingFilePicker = false
    @State private var showReportSubmittedAlert = false
    @State private var reportSubmissionResult: CreateReportResult?
    
    let baseURL = AppConfig.apiBaseURL
    let sidebarWidth: CGFloat = 300

    var sidebarXOffset: CGFloat {
        showingSidebar ? 0 : -sidebarWidth
    }
    
    var canUploadAttachment: Bool {
        guard let count = attachmentService?.attachmentCount else { return false }
        return count.canUpload
    }

    var alertTitle: String {
        guard let result = reportSubmissionResult else { return "Notifikasi" }
        
        switch result.action {
        case "closed":
            return "Percakapan Ditutup"
        case "submitted":
            if result.willBeProcessed == true {
                return "Laporan Berhasil Dibuat"
            } else {
                return "Laporan Memerlukan Informasi Tambahan"
            }
        default:
            return "Notifikasi"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .leading) {

                VStack(spacing: 0) {
                    if messages.isEmpty {
                        LandingView(
                            inputText: $inputText,
                            onSend: sendMessage,
                            debugLogger: debugLogger
                        )
                        .opacity(messages.isEmpty ? 1 : 0)
                        .allowsHitTesting(messages.isEmpty)
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView {
                                LazyVStack(spacing: 16) {
                                    ForEach(messages) { message in
                                        MessageBubble(message: message)
                                            .id(message.id)
                                    }
                                    if isThinking {
                                        ThinkingIndicator()
                                    }
                                }
                                .padding()
                            }
                            .onChange(of: messages.count) {
                                if let last = messages.last {
                                    withAnimation {
                                        proxy.scrollTo(last.id, anchor: .bottom)
                                    }
                                }
                            }
                            .onChange(of: currentBlocks) {
                                if let last = messages.last, last.isStreaming {
                                    proxy.scrollTo(last.id, anchor: .bottom)
                                }
                            }
                        }

                        Divider()
                        
                        if let threadId = currentThreadId, let service = attachmentService {
                            AttachmentPreviewPanel(
                                threadId: threadId,
                                attachmentService: service
                            )
                        }

                        VStack(spacing: 0) {
                            if isThreadClosed {
                                HStack(spacing: 10) {
                                    Image(systemName: "lock.circle.fill")
                                        .foregroundColor(.orange)
                                        .font(.system(size: 20))
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Percakapan telah ditutup")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(.primary)
                                        
                                        if let message = closureMessage {
                                            Text(message)
                                                .font(.system(size: 12))
                                                .foregroundColor(.secondary)
                                                .lineLimit(2)
                                        }
                                    }
                                    
                                    Spacer()
                                    
                                    Button(action: startNewChat) {
                                        HStack(spacing: 4) {
                                            Image(systemName: "plus.message.fill")
                                                .font(.system(size: 12))
                                            Text("Chat Baru")
                                                .font(.system(size: 13, weight: .medium))
                                        }
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.blue)
                                        .cornerRadius(16)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(Color.orange.opacity(0.15))
                                .overlay(
                                    Rectangle()
                                        .frame(height: 1)
                                        .foregroundColor(Color.orange.opacity(0.3)),
                                    alignment: .top
                                )
                            }
                            
                            InputBar(
                                text: $inputText,
                                onSend: sendMessage,
                                threadId: currentThreadId,
                                onAttachmentTapped: { showingFilePicker = true },
                                canUploadAttachment: canUploadAttachment,
                                isDisabled: isThreadClosed
                            )
                        }
                    }
                    
                    if let error = errorMessage {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text(error)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                            Button("Dismiss") {
                                errorMessage = nil
                            }
                            .font(.caption)
                        }
                        .padding()
                        .background(Color.orange.opacity(0.1))
                    }
                }
                .background(colorScheme == .dark ? Color.black : Color(red: 0.95, green: 0.95, blue: 0.97))
                .scaleEffect(showingSidebar ? 0.95 : 1)
                .offset(x: showingSidebar ? sidebarWidth * 0.3 : 0)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: showingSidebar)
                .allowsHitTesting(!showingSidebar)
                .gesture(
                    DragGesture()
                        .onEnded { value in
                            debugLogger.log("Drag gesture: \(value.translation.width)")
                            if value.startLocation.x < 20 && value.translation.width > 80 {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                    showingSidebar = true
                                    debugLogger.log("Sidebar opened via drag")
                                }
                            }
                        }
                )
                .onTapGesture {
                    debugLogger.log("Main content area tapped")
                }
                .fileImporter(
                    isPresented: $showingFilePicker,
                    allowedContentTypes: [.image, .pdf, .plainText],
                    allowsMultipleSelection: false
                ) { result in
                    handleFileSelection(result)
                }
                .overlay(
                    Group {
                        if showClosedNotification {
                            VStack {
                                Spacer()
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                    Text("Percakapan telah ditutup")
                                        .font(.system(size: 14, weight: .medium))
                                    Spacer()
                                }
                                .padding()
                                .background(Color(white: 0.2))
                                .foregroundColor(.white)
                                .cornerRadius(12)
                                .shadow(radius: 10)
                                .padding(.horizontal)
                                .padding(.bottom, 100)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                        }
                    }
                    .animation(.spring(), value: showClosedNotification)
                )
                .alert(alertTitle, isPresented: $showReportSubmittedAlert) {
                    Button("OK", role: .cancel) {
                        reportSubmissionResult = nil
                    }
                } message: {
                    if let result = reportSubmissionResult {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(result.message)
                            
                            if result.action == "submitted" {
                                if let refNumber = result.referenceNumber {
                                    Text("Nomor Referensi: \(refNumber)")
                                        .font(.caption)
                                        .bold()
                                }
                                
                                if let willProcess = result.willBeProcessed {
                                    Text(willProcess ? "✓ Laporan akan diproses" : "⚠ Memerlukan informasi tambahan")
                                        .font(.caption)
                                        .foregroundColor(willProcess ? .green : .orange)
                                }
                            }
                        }
                    }
                }

                if showingSidebar {
                    Color.black.opacity(0.45)
                        .ignoresSafeArea()
                        .onTapGesture {
                            debugLogger.log("Overlay tapped - closing sidebar")
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                showingSidebar = false
                            }
                        }
                        .zIndex(1)
                    
                    ChatSidebar(
                        threads: $chatHistories,
                        isShowing: $showingSidebar,
                        isLoading: $isLoadingHistory,
                        onSelectChat: loadThread,
                        onNewChat: startNewChat,
                        onRefresh: loadChatHistories,
                        debugLogger: debugLogger
                    )
                    .frame(width: sidebarWidth)
                    .offset(x: sidebarXOffset + dragOffset)
                    .shadow(color: .black.opacity(0.4), radius: 20, x: 6, y: 0)
                    .zIndex(2)
                    .gesture(
                        DragGesture()
                            .updating($dragOffset) { value, state, _ in
                                if value.translation.width < 0 {
                                    state = value.translation.width
                                }
                            }
                            .onEnded { value in
                                if value.translation.width < -sidebarWidth * 0.35 {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                        showingSidebar = false
                                        debugLogger.log("Sidebar closed via drag")
                                    }
                                }
                            }
                    )
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button {
                        debugLogger.log("Menu button tapped")
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            showingSidebar.toggle()
                            if showingSidebar && chatHistories.isEmpty {
                                loadChatHistories()
                            }
                        }
                    } label: {
                        Image(showingSidebar ? "close" : "menu")
                            .foregroundColor(colorScheme == .dark ? .white : .black)
                    }
                }

                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image("balung_pisah")
                            .resizable()
                            .frame(width: 22, height: 22)

                        HStack(spacing: 0) {
                            Text("Balung")
                            Text("Pisah")
                                .foregroundColor(Color(red: 0.84, green: 0.69, blue: 0.38))
                        }
                        .foregroundColor(colorScheme == .dark ? .white : .black)
                        .font(.headline)
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Button(action: startNewChat) {
                        Image("new_message")
                            .foregroundColor(colorScheme == .dark ? .white : .black)
                    }
                }
            }
            .onAppear {
                Task {
                    await setupServices()
                    setupSSEHandlers()
                }
            }
        }
    }

    @MainActor
    func setupServices() async {
        do {
            let token = try await auth.getAccessToken()
            
            guard !token.isEmpty else {
                print("Token is empty")
                return
            }
            
            apiService = ChatAPIService(baseURL: baseURL, authToken: token)
            attachmentService = AttachmentService(baseURL: baseURL, authToken: token)

            loadChatHistories()
            
        } catch {
            print("Failed to fetch token: \(error)")
            self.errorMessage = "Authentication failed"
        }
    }
    
    @MainActor
    func setupSSEHandlers() {
        sseService.onMessageStarted = { event in
            currentMessageId = event.message_id
            currentThreadId = event.thread_id
            currentBlocks = [:]
            
            if let service = attachmentService, let threadId = currentThreadId {
                Task {
                    do {
                        try await service.fetchAttachments(threadId: threadId)
                        try await service.fetchAttachmentCount(threadId: threadId)
                    } catch {
                        print("Failed to fetch attachments: \(error)")
                    }
                }
            }
            
            let newMessage = ChatMessage(
                id: event.message_id,
                content: "",
                isUser: false,
                blocks: [],
                isStreaming: true
            )
            messages.append(newMessage)
            isThinking = false
        }
        
        sseService.onBlockCreated = { event in
            let block = ContentBlock(
                id: event.block_id,
                type: BlockType(rawValue: event.block_type) ?? .text,
                toolName: event.tool_name,
                toolCallId: event.tool_call_id
            )
            currentBlocks[event.block_id] = block
            updateCurrentMessage()
        }
        
        sseService.onBlockDelta = { event in
            guard var block = currentBlocks[event.block_id] else { return }
            
            if let text = event.delta.text {
                block.content += text
                currentBlocks[event.block_id] = block
                updateCurrentMessage()
            }
        }
        
        sseService.onBlockCompleted = { event in
            guard var block = currentBlocks[event.block_id] else { return }
            
            block.isComplete = true
            if let finalContent = event.final_content {
                block.content = finalContent
            }
            if let success = event.success {
                block.toolSuccess = success
            }
            if let error = event.error {
                block.toolError = error
            }
            
            currentBlocks[event.block_id] = block
            if block.toolName != "create_report" {
                updateCurrentMessage()
            }
        }
        
        sseService.onToolExecutionStarted = { event in
            guard var block = currentBlocks[event.block_id] else { return }
            block.isExecuting = true
            currentBlocks[event.block_id] = block
            updateCurrentMessage()
        }
        
        sseService.onToolExecutionCompleted = { event in
            debugLogger.log("🔧 ============ TOOL EXECUTION COMPLETED ============")
            debugLogger.log("🔧 Tool name: \(event.tool_name ?? "nil")")
            debugLogger.log("🔧 Message ID: \(event.message_id)")
            debugLogger.log("🔧 Block ID: \(event.block_id)")
            debugLogger.log("🔧 Tool call ID: \(event.tool_call_id ?? "nil")")
            debugLogger.log("🔧 Has result: \(event.result != nil)")
            debugLogger.log("🔧 Has error: \(event.error != nil)")

            if let result = event.result {
                debugLogger.log("🔧 Result value type: \(type(of: result.value))")
                debugLogger.log("🔧 Result value: \(result.value)")
                
                if let jsonData = try? JSONSerialization.data(withJSONObject: result.value, options: .prettyPrinted),
                let jsonString = String(data: jsonData, encoding: .utf8) {
                    debugLogger.log("🔧 Result JSON:\n\(jsonString)")
                }
            } else {
                debugLogger.log("🔧 Result is nil")
            }
            
            if let error = event.error {
                debugLogger.log("🔧 Error: \(error)")
            }
            
            debugLogger.log("🔧 ===============================================")
            
            debugLogger.log("🔍 Checking currentBlocks for block_id: \(event.block_id)")
            debugLogger.log("🔍 currentBlocks keys: \(currentBlocks.keys)")
            debugLogger.log("🔍 Block exists: \(currentBlocks[event.block_id] != nil)")
            
            guard var block = currentBlocks[event.block_id] else {
                debugLogger.log("⚠️⚠️⚠️ GUARD FAILED - Block not found in currentBlocks!")
                
                if event.tool_name == "create_report", let resultData = event.result {
                    debugLogger.log("📋 create_report completed (no block found), handling submission anyway")
                    handleReportSubmission(resultData: resultData, blockId: event.block_id)
                }
                return
            }
            
            debugLogger.log("✅ Block found, continuing...")
            block.isExecuting = false
            currentBlocks[event.block_id] = block
            
            if event.tool_name == "create_report", let resultData = event.result {
                debugLogger.log("📋 create_report tool completed, handling submission")
                handleReportSubmission(resultData: resultData, blockId: event.block_id)
            } else {
                debugLogger.log("🔧 Non-report tool completed: \(event.tool_name ?? "unknown")")
                updateCurrentMessage()
            }
        }
        
        sseService.onToolExecutionFailed = { event in
            guard var block = currentBlocks[event.block_id] else { return }
            block.isExecuting = false
            block.toolSuccess = false
            block.toolError = event.error?.message
            currentBlocks[event.block_id] = block
            updateCurrentMessage()
        }
        
        sseService.onMessageCompleted = { event in
            debugLogger.log("✅ Message completed: \(event.message_id)")
            if let index = messages.firstIndex(where: { $0.id == event.message_id }) {
                messages[index].isStreaming = false
                
                messages[index].blocks = messages[index].blocks.filter { block in
                    if let toolName = block.toolName, toolName == "create_report" {
                        return false
                    }
                    return true
                }
            }
            isThinking = false
            
            if !isThreadClosed {
                currentMessageId = nil
                currentBlocks = [:]
            }
            
            loadChatHistories()
        }
        
        sseService.onError = { event in
            isThinking = false
            errorMessage = event.message
        }
    }
    
    @MainActor
    func updateCurrentMessage() {
        guard let messageId = currentMessageId,
              let index = messages.firstIndex(where: { $0.id == messageId }) else {
            return
        }
        
        let blocks = Array(currentBlocks.values).sorted { $0.id < $1.id }
        messages[index].blocks = blocks
    }
    
    @MainActor
    func handleReportSubmission(resultData: AnyCodable, blockId: String) {
        debugLogger.log("📋 ============ HANDLE REPORT SUBMISSION ============")
        debugLogger.log("📋 Block ID: \(blockId)")
        debugLogger.log("📋 Result data value: \(resultData.value)")
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: resultData.value)
            debugLogger.log("📋 JSON data created, length: \(jsonData.count)")
            
            let jsonString = String(data: jsonData, encoding: .utf8) ?? "Unable to convert to string"
            debugLogger.log("📋 JSON string: \(jsonString)")
            
            let result = try JSONDecoder().decode(CreateReportResult.self, from: jsonData)
            debugLogger.log("📋 ✅ Successfully decoded CreateReportResult")
            debugLogger.log("📋 Report result - action: \(result.action)")
            debugLogger.log("📋 Report message: \(result.message)")
            debugLogger.log("📋 Reference number: \(result.referenceNumber ?? "nil")")
            debugLogger.log("📋 Will be processed: \(result.willBeProcessed?.description ?? "nil")")
            
            let shouldCloseThread = (result.action == "closed") || (result.action == "submitted")
            
            if let messageId = currentMessageId,
            let messageIndex = messages.firstIndex(where: { $0.id == messageId }) {
                
                debugLogger.log("📋 Filtering create_report blocks from message")
                
                let originalCount = messages[messageIndex].blocks.count
                messages[messageIndex].blocks = messages[messageIndex].blocks.filter { block in
                    if let toolName = block.toolName, toolName == "create_report" {
                        debugLogger.log("📋 Removing block: \(block.id) - \(toolName)")
                        return false
                    }
                    return true
                }
                let newCount = messages[messageIndex].blocks.count
                debugLogger.log("📋 Filtered blocks: \(originalCount) -> \(newCount)")
                
                messages[messageIndex].isStreaming = false
                
                currentBlocks = currentBlocks.filter { key, block in
                    if let toolName = block.toolName, toolName == "create_report" {
                        return false
                    }
                    return true
                }
            }
            
            if shouldCloseThread {
                debugLogger.log("🔒 CLOSING THREAD - action: \(result.action)")
                isThreadClosed = true
                closureMessage = result.message
                
                showClosedNotification = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    showClosedNotification = false
                }
            } else {
                debugLogger.log("🔒 NOT CLOSING THREAD - with result action: \(result.action)")
            }
            
            reportSubmissionResult = result
            showReportSubmittedAlert = true
            
        } catch {
            debugLogger.log("❌ ============ PARSING ERROR ============")
            debugLogger.log("❌ Error: \(error)")
            debugLogger.log("❌ Error localized: \(error.localizedDescription)")
            
            if let decodingError = error as? DecodingError {
                switch decodingError {
                case .keyNotFound(let key, let context):
                    debugLogger.log("❌ Key '\(key.stringValue)' not found: \(context.debugDescription)")
                case .typeMismatch(let type, let context):
                    debugLogger.log("❌ Type '\(type)' mismatch: \(context.debugDescription)")
                case .valueNotFound(let type, let context):
                    debugLogger.log("❌ Value of type '\(type)' not found: \(context.debugDescription)")
                case .dataCorrupted(let context):
                    debugLogger.log("❌ Data corrupted: \(context.debugDescription)")
                @unknown default:
                    debugLogger.log("❌ Unknown decoding error")
                }
            }
            
            updateCurrentMessage()
        }
    }
    
    @MainActor
    func handleFileSelection(_ result: Result<[URL], Error>) {
        guard let threadId = currentThreadId, let service = attachmentService else { return }
        
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            
            if !canUploadAttachment {
                errorMessage = "Maksimal \(AppConfig.maxAttachmentsPerThread) lampiran telah tercapai"
                return
            }
            
            Task {
                do {
                    _ = try await service.uploadAttachment(threadId: threadId, fileURL: url)
                } catch {
                    errorMessage = "Gagal mengunggah file: \(error.localizedDescription)"
                }
            }
        case .failure(let error):
            errorMessage = "Gagal memilih file: \(error.localizedDescription)"
        }
    }

    @MainActor
    func loadChatHistories() {
        guard let apiService = apiService else { return }
        
        isLoadingHistory = true
        
        Task {
            do {
                let threads = try await apiService.getThreads()
                chatHistories = threads
                isLoadingHistory = false
            } catch {
                errorMessage = "Failed to load chat history: \(error.localizedDescription)"
                isLoadingHistory = false
            }
        }
    }    

    @MainActor
    func loadThread(_ thread: Thread) {
        guard let apiService = apiService else { return }
        
        loadTask?.cancel()
        sseService.cancel()
        
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            showingSidebar = false
        }
        
        messages = []
        isThinking = true
        currentThreadId = thread.id
        
        loadTask = Task {
            do {
                let (_, loadedMessages) = try await apiService.loadThread(id: thread.id)
                
                try Task.checkCancellation()
                
                messages = loadedMessages
                isThinking = false
                currentMessageId = nil
                currentBlocks = [:]
                
                if let service = attachmentService {
                    try await service.fetchAttachments(threadId: thread.id)
                    try await service.fetchAttachmentCount(threadId: thread.id)
                }
            } catch is CancellationError {
            } catch {
                errorMessage = "Failed to load thread: \(error.localizedDescription)"
                isThinking = false
            }
        }
    }

    @MainActor
    func sendMessage() {
        if isThreadClosed {
            debugLogger.log("⚠️ Cannot send - thread is closed")
            return
        }
        
        let trimmedText = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }
        
        let prompt = trimmedText
        
        DispatchQueue.main.async {
            self.inputText = ""
        }
        
        Task {
            do {
                isThinking = true
                errorMessage = nil
                
                let token = try await auth.getAccessToken()
                guard !token.isEmpty else {
                    errorMessage = "Not authenticated"
                    return
                }
                
                let userMessageId = UUID().uuidString
                let userMessage = ChatMessage(id: userMessageId, content: prompt, isUser: true)
                messages.append(userMessage)
                
                if currentThreadId == nil {
                    currentThreadId = UUID().uuidString
                }
                
                sseService.sendMessage(
                    content: prompt,
                    threadId: currentThreadId,
                    userMessageId: userMessageId,
                    authToken: token,
                    baseURL: baseURL
                )
            } catch {
                errorMessage = "Connection error: \(error.localizedDescription)"
                isThinking = false
            }
        }
    }

    @MainActor
    func startNewChat() {
        sseService.cancel()
        
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            messages = []
            currentThreadId = nil
            currentMessageId = nil
            currentBlocks = [:]
            inputText = ""
            isThinking = false
            showingSidebar = false
            errorMessage = nil
            isThreadClosed = false
            closureMessage = nil
            
            attachmentService?.attachments = []
            attachmentService?.attachmentCount = nil
        }
    }
}