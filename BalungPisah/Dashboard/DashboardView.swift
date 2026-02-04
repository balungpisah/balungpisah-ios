import SwiftUI

struct DashboardView: View {
    @Environment(AuthState.self) var auth
    @Environment(\.colorScheme) var colorScheme
    @State var summary: DashboardSummary?
    @State var recentReports: [Report] = []
    @State var categoryStats: [CategoryStat] = []
    @State var tagStats: [TagStat] = []
    @State var selectedFilter: FilterType = .all
    @State var selectedCategory: String?
    @State var selectedStatus: ReportStatus?
    @State var isLoading = false
    @State var showFilters = false
    @State var isRefreshing = false
    
    enum FilterType: String, CaseIterable {
        case all = "Semua"
        case week = "Minggu Ini"
        case month = "Bulan Ini"
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    PullToRefreshView(isRefreshing: $isRefreshing) {
                        await loadDashboardData()
                    }
                    
                    VStack(spacing: 20) {
                        if isLoading {
                            ProgressView()
                                .padding()
                        } else {
                            summaryCardsSection
                            tagTypeBarChartSection
                            chartSection
                            categoryBreakdownSection
                            recentReportsSection
                        }
                    }
                    .padding()
                }
            }
            .background(colorScheme == .dark ? Color.black : Color(red: 0.95, green: 0.95, blue: 0.97))
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showFilters.toggle() }) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        Task {
                            await loadDashboardData()
                        }
                    }) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading || isRefreshing)
                }
            }
            .sheet(isPresented: $showFilters) {
                FilterSheet(
                    selectedFilter: $selectedFilter,
                    selectedCategory: $selectedCategory,
                    selectedStatus: $selectedStatus,
                    categories: categoryStats
                )
            }
            .task {
                await loadDashboardData()
            }
        }
    }
    
    var summaryCardsSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                SummaryCard(
                    title: "Total Laporan",
                    value: "\(summary?.totalReports ?? 0)",
                    icon: "doc.text.fill",
                    color: .blue,
                    colorScheme: colorScheme
                )
                SummaryCard(
                    title: "Selesai",
                    value: "\(summary?.resolvedCount ?? 0)",
                    icon: "checkmark.circle.fill",
                    color: .green,
                    colorScheme: colorScheme
                )
            }
            HStack(spacing: 12) {
                SummaryCard(
                    title: "Pending",
                    value: "\(summary?.pendingCount ?? 0)",
                    icon: "clock.fill",
                    color: .orange,
                    colorScheme: colorScheme
                )
                SummaryCard(
                    title: filterPeriodText,
                    value: "\(filterPeriodValue)",
                    icon: "calendar",
                    color: .purple,
                    colorScheme: colorScheme
                )
            }
        }
    }
    
    var tagTypeBarChartSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Laporan per Tipe")
                .font(.headline)
                .padding(.horizontal, 4)
            
            if tagStats.isEmpty {
                EmptyStateView(message: "Memuat data tipe laporan...", icon: "chart.bar.fill")
                    .transition(.opacity)
            } else {
                let maxCount = tagStats.map { $0.count }.max() ?? 1
                
                VStack(spacing: 16) { // Increased spacing for a cleaner look
                    ForEach(tagStats) { stat in
                        HStack(spacing: 12) {
                            // Label Section
                            HStack(spacing: 8) {
                                ZStack {
                                    Circle()
                                        .fill(stat.color.opacity(0.15))
                                        .frame(width: 28, height: 28)
                                    Image(systemName: stat.icon)
                                        .foregroundColor(stat.color)
                                        .font(.system(size: 12, weight: .bold))
                                }
                                
                                Text(stat.label)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                                    .frame(width: 90, alignment: .leading)
                            }
                            
                            // Bar Section
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    // Background track
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(Color.secondary.opacity(0.1))
                                    
                                    // Data Bar
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(
                                            LinearGradient(
                                                colors: [stat.color, stat.color.opacity(0.8)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: maxCount > 0 ? (CGFloat(stat.count) / CGFloat(maxCount)) * geometry.size.width : 0)
                                        // Smooth animation when data appears
                                        .animation(.spring(response: 0.6, dampingFraction: 0.7), value: stat.count)
                                }
                            }
                            .frame(height: 12) // Thinner, more modern bars
                            
                            // Count Section
                            Text("\(stat.count)")
                                .font(.system(.subheadline, design: .rounded))
                                .fontWeight(.bold)
                                .foregroundColor(.primary)
                                .frame(width: 35, alignment: .trailing)
                        }
                    }
                }
                .padding(.vertical, 20)
                .padding(.horizontal, 16)
                .background(colorScheme == .dark ? Color(white: 0.15) : Color.white)
                .cornerRadius(16)
                .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 5)
            }
        }
        .padding(.horizontal)
    }
    
    var chartSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Statistik Status")
                .font(.headline)
                .padding(.horizontal, 4)
            
            if let summary = summary, summary.totalReports > 0 {
                VStack(spacing: 16) {
                    DonutChart(
                        segments: [
                            DonutSegment(value: Double(summary.resolvedCount), color: .green, label: "Selesai"),
                            DonutSegment(value: Double(summary.pendingCount), color: .orange, label: "Pending"),
                            DonutSegment(value: Double(max(0, summary.totalReports - summary.resolvedCount - summary.pendingCount)), color: .gray, label: "Belum Terverifikasi")
                        ],
                        total: Double(summary.totalReports)
                    )
                    .frame(height: 200)
                    
                    HStack(spacing: 20) {
                        ChartLegendItem(color: .green, label: "Selesai", value: summary.resolvedCount)
                        ChartLegendItem(color: .orange, label: "Pending", value: summary.pendingCount)
                        ChartLegendItem(color: .gray, label: "Belum Terverifikasi", value: max(0, summary.totalReports - summary.resolvedCount - summary.pendingCount))
                    }
                    .font(.caption)
                }
                .padding()
                .background(colorScheme == .dark ? Color(white: 0.1) : .white)
                .cornerRadius(12)
            } else {
                EmptyStateView(message: "Belum ada data statistik", icon: "chart.pie.fill")
            }
        }
    }
    
    var categoryBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Laporan per Kategori")
                .font(.headline)
                .padding(.horizontal, 4)
            
            if categoryStats.isEmpty {
                EmptyStateView(message: "Memuat kategori...", icon: "square.grid.2x2.fill")
            } else {
                let categoriesWithReports = categoryStats.filter { $0.count > 0 }
                
                if categoriesWithReports.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "tray")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary.opacity(0.5))
                        Text("Belum ada laporan di kategori manapun")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .background(colorScheme == .dark ? Color(white: 0.1) : .white)
                    .cornerRadius(12)
                } else {
                    VStack(spacing: 8) {
                        ForEach(categoriesWithReports.prefix(5)) { stat in
                            CategoryStatRow(stat: stat, colorScheme: colorScheme)
                        }
                    }
                    .padding()
                    .background(colorScheme == .dark ? Color(white: 0.1) : .white)
                    .cornerRadius(12)
                }
            }
        }
    }
    
    var recentReportsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Laporan Terbaru")
                    .font(.headline)
                Spacer()
                if !recentReports.isEmpty {
                    NavigationLink(destination: ReportsListView()) {
                        Text("Lihat Semua")
                            .font(.subheadline)
                            .foregroundColor(.blue)
                    }
                }
            }
            .padding(.horizontal, 4)
            
            if recentReports.isEmpty {
                EmptyStateView(message: "Belum ada laporan", icon: "doc.text.fill")
            } else {
                VStack(spacing: 8) {
                    ForEach(recentReports.prefix(5)) { report in
                        ReportRowCompact(report: report, colorScheme: colorScheme)
                    }
                }
            }
        }
    }
    
    var filterPeriodText: String {
        switch selectedFilter {
        case .all: return "Total"
        case .week: return "Minggu Ini"
        case .month: return "Bulan Ini"
        }
    }
    
    var filterPeriodValue: Int {
        switch selectedFilter {
        case .all: return summary?.totalReports ?? 0
        case .week: return summary?.reportsThisWeek ?? 0
        case .month: return summary?.reportsThisMonth ?? 0
        }
    }
    
    func loadDashboardData() async {
        if !isRefreshing {
            isLoading = true
        }
        defer {
            isLoading = false
            isRefreshing = false
        }
        
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await loadSummary() }
            group.addTask { await loadRecentReports() }
            group.addTask { await loadCategoryStats() }
            group.addTask { await loadTagStats() }
        }
    }
    
    func loadSummary() async {
        do {
            let token = try await auth.getAccessToken()
            guard !token.isEmpty else {
                print("Token is empty")
                return
            }
            
            guard let url = URL(string: "\(AppConfig.apiBaseURL)/api/dashboard/summary") else { return }
            
            var request = URLRequest(url: url)
            request.setValue("application/json", forHTTPHeaderField: "accept")
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            
            let (data, _) = try await URLSession.shared.data(for: request)
            let response = try JSONDecoder().decode(DashboardSummaryResponse.self, from: data)
            await MainActor.run {
                self.summary = response.data
            }
        } catch {
            print("Error loading summary: \(error)")
        }
    }
    
    func loadRecentReports() async {
        do {
            let token = try await auth.getAccessToken()
            guard !token.isEmpty else { return }
            guard let url = URL(string: "\(AppConfig.apiBaseURL)/api/dashboard/recent") else { return }
            
            var request = URLRequest(url: url)
            request.setValue("application/json", forHTTPHeaderField: "accept")
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            
            let (data, _) = try await URLSession.shared.data(for: request)

            let decoder = JSONDecoder()
            
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .iso8601)
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSZ"
            
            decoder.dateDecodingStrategy = .formatted(formatter)
            
            let response = try decoder.decode(RecentReportsResponse.self, from: data)
            
            await MainActor.run {
                self.recentReports = response.data.reports
            }
        } catch {
            print("Decoding Error: \(error)")
        }
    }
    
    func loadCategoryStats() async {
        do {
            let token = try await auth.getAccessToken()
            guard !token.isEmpty else {
                print("Token is empty")
                return
            }
            
            guard let statsUrl = URL(string: "\(AppConfig.apiBaseURL)/api/dashboard/by-category") else { return }
            
            var statsRequest = URLRequest(url: statsUrl)
            statsRequest.setValue("application/json", forHTTPHeaderField: "accept")
            statsRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            
            let (statsData, _) = try await URLSession.shared.data(for: statsRequest)
            
            if let jsonString = String(data: statsData, encoding: .utf8) {
                print("Category stats response: \(jsonString)")
            }
            
            let statsResponse = try JSONDecoder().decode(CategoryStatsResponse.self, from: statsData)
            
            var stats: [CategoryStat] = []
            for category in statsResponse.data.categories {
                stats.append(CategoryStat(
                    id: category.id,
                    name: category.name,
                    slug: category.slug,
                    count: category.reportCount,
                    color: Color(hex: category.color) ?? .gray,
                    icon: category.icon
                ))
            }
            
            print("Loaded \(stats.count) categories")
            for stat in stats {
                print("Category: \(stat.name), Count: \(stat.count)")
            }
            
            await MainActor.run {
                self.categoryStats = stats.sorted { $0.count > $1.count }
            }
        } catch {
            print("Error loading categories: \(error)")
        }
    }
    
    func loadTagStats() async {
        var allTypes = [
            TagStat(tagType: "report", label: "Laporan", count: 0),
            TagStat(tagType: "request", label: "Permintaan", count: 0),
            TagStat(tagType: "suggestion", label: "Saran", count: 0),
            TagStat(tagType: "inquiry", label: "Pertanyaan", count: 0)
        ]

        do {
            let token = try await auth.getAccessToken()
            guard let url = URL(string: "\(AppConfig.apiBaseURL)/api/dashboard/by-tag") else { return }
            
            var request = URLRequest(url: url)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            
            let (data, _) = try await URLSession.shared.data(for: request)
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            
            let response = try decoder.decode(TagStatsResponse.self, from: data)
            
            for apiTag in response.data.tags {
                if let index = allTypes.firstIndex(where: { $0.tagType.lowercased() == apiTag.tagType.lowercased() }) {
                    allTypes[index].count = apiTag.reportCount
                }
            }
            
            await MainActor.run {
                self.tagStats = allTypes
            }
        } catch {
            print("Chart data error: \(error)")
            await MainActor.run { self.tagStats = allTypes }
        }
    }
}

struct PullToRefreshView: View {
    @Binding var isRefreshing: Bool
    let onRefresh: () async -> Void
    
    @State var offset: CGFloat = 0
    @State var rotation: Double = 0
    
    var body: some View {
        GeometryReader { geometry in
            VStack {
                if isRefreshing || offset > 50 {
                    HStack(spacing: 8) {
                        if isRefreshing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle())
                        } else {
                            Image(systemName: "arrow.down")
                                .rotationEffect(.degrees(rotation))
                        }
                        Text(isRefreshing ? "Memuat..." : "Tarik untuk menyegarkan")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(height: 40)
                    .frame(maxWidth: .infinity)
                }
            }
            .offset(y: isRefreshing ? 0 : min(0, offset - 50))
        }
        .frame(height: isRefreshing ? 40 : 0)
        .gesture(
            DragGesture()
                .onChanged { value in
                    if !isRefreshing {
                        offset = value.translation.height
                        rotation = min(180, offset)
                    }
                }
                .onEnded { value in
                    if !isRefreshing && offset > 100 {
                        isRefreshing = true
                        Task {
                            await onRefresh()
                        }
                    }
                    offset = 0
                    rotation = 0
                }
        )
    }
}

struct DonutSegment {
    let value: Double
    let color: Color
    let label: String
}

struct DonutChart: View {
    let segments: [DonutSegment]
    let total: Double
    
    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let radius = size / 2
            let innerRadius = radius * 0.618
            
            ZStack {
                ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                    let startAngle = calculateStartAngle(upTo: index)
                    let endAngle = startAngle + (segment.value / total) * 360
                    
                    DonutSlice(
                        startAngle: startAngle,
                        endAngle: endAngle,
                        radius: radius,
                        innerRadius: innerRadius
                    )
                    .fill(segment.color)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }
    
    func calculateStartAngle(upTo index: Int) -> Double {
        var angle: Double = -90
        for i in 0..<index {
            angle += (segments[i].value / total) * 360
        }
        return angle
    }
}

struct DonutSlice: Shape {
    let startAngle: Double
    let endAngle: Double
    let radius: CGFloat
    let innerRadius: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        
        path.addArc(
            center: center,
            radius: radius,
            startAngle: Angle(degrees: startAngle),
            endAngle: Angle(degrees: endAngle),
            clockwise: false
        )
        
        path.addLine(to: CGPoint(
            x: center.x + innerRadius * cos(Angle(degrees: endAngle).radians),
            y: center.y + innerRadius * sin(Angle(degrees: endAngle).radians)
        ))
        
        path.addArc(
            center: center,
            radius: innerRadius,
            startAngle: Angle(degrees: endAngle),
            endAngle: Angle(degrees: startAngle),
            clockwise: true
        )
        
        path.closeSubpath()
        
        return path
    }
}

struct ChartLegendItem: View {
    let color: Color
    let label: String
    let value: Int
    
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
            Text("\(label): \(value)")
                .foregroundColor(.secondary)
        }
    }
}

struct SummaryCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    let colorScheme: ColorScheme
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.title3)
                Spacer()
            }
            Text(value)
                .font(.title)
                .fontWeight(.bold)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colorScheme == .dark ? Color(white: 0.1) : .white)
        .cornerRadius(12)
    }
}

struct CategoryStatRow: View {
    let stat: CategoryStat
    let colorScheme: ColorScheme
    
    var body: some View {
        HStack {
            Circle()
                .fill(stat.color)
                .frame(width: 12, height: 12)
            Text(stat.name)
                .font(.subheadline)
            Spacer()
            Text("\(stat.count)")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct ReportRowCompact: View {
    let report: Report
    let colorScheme: ColorScheme
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(report.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(2)
                
                if let firstCategory = report.categories.first {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color(hex: firstCategory.color) ?? .gray)
                            .frame(width: 8, height: 8)
                        Text(firstCategory.name)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                StatusBadge(status: report.status)
                Text(report.createdAt.timeAgo())
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(colorScheme == .dark ? Color(white: 0.1) : .white)
        .cornerRadius(12)
    }
}

struct StatusBadge: View {
    let status: ReportStatus
    
    var body: some View {
        Text(status.displayName)
            .font(.caption2)
            .fontWeight(.medium)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(status.color.opacity(0.2))
            .foregroundColor(status.color)
            .cornerRadius(8)
    }
}

struct EmptyStateView: View {
    let message: String
    let icon: String
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 48))
                .foregroundColor(.secondary.opacity(0.5))
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

struct FilterSheet: View {
    @Environment(\.dismiss) var dismiss
    @Binding var selectedFilter: DashboardView.FilterType
    @Binding var selectedCategory: String?
    @Binding var selectedStatus: ReportStatus?
    let categories: [CategoryStat]
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Periode") {
                    ForEach(DashboardView.FilterType.allCases, id: \.self) { filter in
                        Button(action: {
                            selectedFilter = filter
                        }) {
                            HStack {
                                Text(filter.rawValue)
                                    .foregroundColor(.primary)
                                Spacer()
                                if selectedFilter == filter {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                Section("Kategori") {
                    Button(action: {
                        selectedCategory = nil
                    }) {
                        HStack {
                            Text("Semua Kategori")
                                .foregroundColor(.primary)
                            Spacer()
                            if selectedCategory == nil {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                    
                    ForEach(categories) { category in
                        Button(action: {
                            selectedCategory = category.slug
                        }) {
                            HStack {
                                Circle()
                                    .fill(category.color)
                                    .frame(width: 12, height: 12)
                                Text(category.name)
                                    .foregroundColor(.primary)
                                Spacer()
                                if selectedCategory == category.slug {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                Section("Status") {
                    Button(action: {
                        selectedStatus = nil
                    }) {
                        HStack {
                            Text("Semua Status")
                                .foregroundColor(.primary)
                            Spacer()
                            if selectedStatus == nil {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                    
                    ForEach([ReportStatus.pending, .verified, .inProgress, .resolved, .rejected], id: \.self) { status in
                        Button(action: {
                            selectedStatus = status
                        }) {
                            HStack {
                                Text(status.displayName)
                                    .foregroundColor(.primary)
                                Spacer()
                                if selectedStatus == status {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Filter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Tutup") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Data Models

struct DashboardSummary: Codable {
    let totalReports: Int
    let pendingCount: Int
    let resolvedCount: Int
    let reportsThisWeek: Int
    let reportsThisMonth: Int
    
    enum CodingKeys: String, CodingKey {
        case totalReports = "total_reports"
        case pendingCount = "pending_count"
        case resolvedCount = "resolved_count"
        case reportsThisWeek = "reports_this_week"
        case reportsThisMonth = "reports_this_month"
    }
}

struct DashboardSummaryResponse: Codable {
    let success: Bool
    let data: DashboardSummary
}

struct RecentReportsData: Codable {
    let reports: [Report]
    let totalCount: Int
    let days: Int
    
    enum CodingKeys: String, CodingKey {
        case reports
        case totalCount = "total_count"
        case days
    }
}

struct RecentReportsResponse: Codable {
    let success: Bool
    let data: RecentReportsData
}

struct CategoryStat: Identifiable {
    let id: String
    let name: String
    let slug: String
    let count: Int
    let color: Color
    let icon: String
}

struct CategoryWithCount: Codable, Identifiable {
    let id: String
    let name: String
    let slug: String
    let description: String
    let color: String
    let icon: String
    let reportCount: Int
    
    enum CodingKeys: String, CodingKey {
        case id, name, slug, description, color, icon
        case reportCount = "report_count"
    }
}

struct CategoryStatsData: Codable {
    let categories: [CategoryWithCount]
    let reports: [Report]?
    let pagination: Pagination?
}

struct CategoryStatsResponse: Codable {
    let success: Bool
    let data: CategoryStatsData
}

struct TagStatsResponse: Codable {
    let success: Bool
    let data: TagStatsData
}

struct TagStatsData: Codable {
    let tags: [TagItem]
}

struct TagItem: Codable {
    let tagType: String
    let label: String
    let reportCount: Int
}

struct TagStat: Identifiable {
    let id = UUID()
    let tagType: String
    let label: String
    var count: Int // Changed to var so we can update it
    
    var color: Color {
        switch tagType.lowercased() {
        case "report": return .red
        case "request": return .blue
        case "suggestion": return .green
        case "inquiry": return .orange
        default: return .purple
        }
    }
    
    var icon: String {
        switch tagType.lowercased() {
        case "report": return "exclamationmark.bubble.fill"
        case "request": return "plus.bubble.fill"
        case "suggestion": return "lightbulb.fill"
        case "inquiry": return "questionmark.bubble.fill"
        default: return "tag.fill"
        }
    }
}

struct Category: Codable, Identifiable {
    let id: String
    let name: String
    let slug: String
    let description: String
    let color: String
    let icon: String
    let displayOrder: Int
    let children: [Category]
    
    enum CodingKeys: String, CodingKey {
        case id, name, slug, description, color, icon, children
        case displayOrder = "display_order"
    }
}

struct CategoriesResponse: Codable {
    let success: Bool
    let data: [Category]
}

struct Pagination: Codable {
    let page: Int
    let pageSize: Int
    let totalItems: Int
    let totalPages: Int
    
    enum CodingKeys: String, CodingKey {
        case page
        case pageSize = "page_size"
        case totalItems = "total_items"
        case totalPages = "total_pages"
    }
}

struct Report: Codable, Identifiable {
    let id: String
    let title: String
    let description: String
    let status: ReportStatus
    let categories: [ReportCategory]
    let createdAt: Date
    let impact: String?
    let timeline: String?
    let location: ReportLocation?
    let tagType: String?
    
    enum CodingKeys: String, CodingKey {
        case id, title, description, status, categories, impact, timeline, location
        case createdAt = "created_at"
        case tagType = "tag_type"
    }
}

struct ReportCategory: Codable {
    let categoryId: String
    let name: String
    let slug: String
    let color: String
    let icon: String
    let severity: String
    
    enum CodingKeys: String, CodingKey {
        case name, slug, color, icon, severity
        case categoryId = "category_id"
    }
}

enum ReportStatus: String, Codable {
    case draft
    case pending
    case verified
    case inProgress = "in_progress"
    case resolved
    case rejected
    
    var displayName: String {
        switch self {
        case .draft: return "Draft"
        case .pending: return "Pending"
        case .verified: return "Terverifikasi"
        case .inProgress: return "Proses"
        case .resolved: return "Selesai"
        case .rejected: return "Ditolak"
        }
    }
    
    var color: Color {
        switch self {
        case .draft: return .gray
        case .pending: return .orange
        case .verified: return .blue
        case .inProgress: return .purple
        case .resolved: return .green
        case .rejected: return .red
        }
    }
}

struct ReportLocation: Codable {
    let displayName: String?
    let city: String?
    let regency: String?
    let province: String?
    let lat: Double?
    let lon: Double?
    let provinceId: String?
    let regencyId: String?

    enum CodingKeys: String, CodingKey {
        case city, lat, lon
        case displayName = "display_name"
        case regency = "regency_name"
        case province = "province_name"
        case provinceId = "province_id"
        case regencyId = "regency_id"
    }
}

// MARK: - Extensions

extension Color {
    init?(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            return nil
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

extension Date {
    func timeAgo() -> String {
        let calendar = Calendar.current
        let now = Date()
        let components = calendar.dateComponents([.second, .minute, .hour, .day, .weekOfYear, .month, .year], from: self, to: now)
        
        if let year = components.year, year >= 1 {
            return year == 1 ? "1 tahun lalu" : "\(year) tahun lalu"
        }
        if let month = components.month, month >= 1 {
            return month == 1 ? "1 bulan lalu" : "\(month) bulan lalu"
        }
        if let week = components.weekOfYear, week >= 1 {
            return week == 1 ? "1 minggu lalu" : "\(week) minggu lalu"
        }
        if let day = components.day, day >= 1 {
            return day == 1 ? "1 hari lalu" : "\(day) hari lalu"
        }
        if let hour = components.hour, hour >= 1 {
            return hour == 1 ? "1 jam lalu" : "\(hour) jam lalu"
        }
        if let minute = components.minute, minute >= 1 {
            return minute == 1 ? "1 menit lalu" : "\(minute) menit lalu"
        }
        return "Baru saja"
    }
}

struct ReportsListView: View {
    var body: some View {
        Text("Daftar Semua Laporan")
            .navigationTitle("Semua Laporan")
    }
}
