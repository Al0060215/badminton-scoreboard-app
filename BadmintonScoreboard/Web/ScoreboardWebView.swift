import SwiftUI
import UIKit

private enum NativeTab: String, CaseIterable, Identifiable {
    case home
    case score
    case history
    case report

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home:
            return "首页"
        case .score:
            return "记分"
        case .history:
            return "历史"
        case .report:
            return "总表"
        }
    }

    var icon: String {
        switch self {
        case .home:
            return "house.fill"
        case .score:
            return "sportscourt.fill"
        case .history:
            return "clock.arrow.circlepath"
        case .report:
            return "square.grid.3x3.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .home:
            return "总览"
        case .score:
            return "录入"
        case .history:
            return "战绩"
        case .report:
            return "矩阵"
        }
    }
}

struct NativeScoreboardRootView: View {
    @ObservedObject var store: ScoreboardStore
    @State private var selectedTab: NativeTab = .home
    @State private var isTabBarVisible = true
    @State private var pendingTabBarReveal: DispatchWorkItem?
    private let tabBarInsetHeight: CGFloat = 86

    var body: some View {
        ZStack {
            PixelCanvas()
            VStack(spacing: 12) {
                PixelTopBanner(store: store, selectedTab: selectedTab)

                if !store.statusMessage.text.isEmpty {
                    PixelStatusBanner(message: store.statusMessage)
                        .padding(.horizontal, 16)
                }

                Group {
                    switch selectedTab {
                    case .home:
                        HomeDashboardView(store: store, selectedTab: $selectedTab, onScrollActivity: handleScrollActivity)
                    case .score:
                        ScoreEntryView(store: store, onScrollActivity: handleScrollActivity)
                    case .history:
                        HistoryBoardView(store: store, onScrollActivity: handleScrollActivity)
                    case .report:
                        ReportBoardView(store: store, onScrollActivity: handleScrollActivity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .safeAreaInset(edge: .bottom) {
            PixelTabBar(selectedTab: $selectedTab)
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 10)
                .background(Color.clear)
                .opacity(isTabBarVisible ? 1 : 0)
                .offset(y: isTabBarVisible ? 0 : tabBarInsetHeight)
                .allowsHitTesting(isTabBarVisible)
        }
        .animation(.easeOut(duration: 0.18), value: isTabBarVisible)
    }

    private func handleScrollActivity(_ isScrolling: Bool) {
        pendingTabBarReveal?.cancel()

        if isScrolling {
            isTabBarVisible = false
            return
        }

        let workItem = DispatchWorkItem {
            isTabBarVisible = true
        }
        pendingTabBarReveal = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: workItem)
    }
}

private struct HomeDashboardView: View {
    @ObservedObject var store: ScoreboardStore
    @Binding var selectedTab: NativeTab
    let onScrollActivity: (Bool) -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                PixelPanel(title: "今日概览", accent: PixelPalette.blue) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        PixelStatCard(
                            title: "已记录",
                            value: "\(store.recordedMatchesCount)",
                            caption: "比赛场次",
                            tint: PixelPalette.blue
                        )
                        PixelStatCard(
                            title: "总积分",
                            value: "\(store.totalPoints)",
                            caption: "当前代码",
                            tint: PixelPalette.mint
                        )
                        PixelStatCard(
                            title: "对手数",
                            value: "\(store.uniqueOpponentsCount)",
                            caption: "已交手",
                            tint: PixelPalette.pink
                        )
                    }
                }

                PixelPanel(title: "快速操作", accent: PixelPalette.yellow) {
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            PixelActionButton(title: "进入记分", subtitle: "录入局分", icon: "plus.square.fill", tint: PixelPalette.blue) {
                                selectedTab = .score
                            }
                            PixelActionButton(title: "导出备份", subtitle: "JSON", icon: "square.and.arrow.up.fill", tint: PixelPalette.mint) {
                                store.exportBackup()
                            }
                        }

                        HStack(spacing: 12) {
                            PixelActionButton(title: "导入备份", subtitle: "恢复本地", icon: "square.and.arrow.down.fill", tint: PixelPalette.yellow) {
                                store.isImportingBackup = true
                            }
                            PixelActionButton(title: "导出总表", subtitle: "PDF", icon: "doc.richtext.fill", tint: PixelPalette.pink) {
                                store.exportReportPDF()
                            }
                        }
                    }
                }

                PixelPanel(title: "当前对阵", accent: PixelPalette.purple) {
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            PixelCodeBadge(code: store.current.sanitizedViewerCode, label: "我方")
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 16, weight: .black))
                                .foregroundStyle(PixelPalette.ink)
                            PixelCodeBadge(code: store.current.displayOpponentCode, label: "对手", isPlaceholder: store.current.sanitizedOpponentCode.isEmpty)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)

                        PixelSummaryRow(label: "录入状态", value: summaryText(for: store.evaluation))
                        PixelSummaryRow(
                            label: "局分概览",
                            value: store.evaluation.sets.isEmpty
                                ? "尚未录入"
                                : store.evaluation.sets.map { "\($0.a):\($0.b)" }.joined(separator: "  |  ")
                        )

                        PixelButton(title: "继续编辑本场", icon: "pencil.and.outline") {
                            selectedTab = .score
                        }
                    }
                }

                PixelPanel(title: "积分榜预览", accent: PixelPalette.mint) {
                    if store.leaderboard.isEmpty {
                        PixelEmptyState(
                            title: "还没有积分榜",
                            message: "先去“记分”页录入并结算一场比赛。"
                        )
                    } else {
                        VStack(spacing: 10) {
                            ForEach(Array(store.leaderboard.prefix(5).enumerated()), id: \.element.id) { index, entry in
                                HStack(spacing: 12) {
                                    PixelRankBadge(rank: index + 1)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.team)
                                            .font(PixelFont.body)
                                            .foregroundStyle(PixelPalette.ink)
                                        Text("场次 \(entry.matches)")
                                            .font(PixelFont.caption)
                                            .foregroundStyle(PixelPalette.subInk)
                                    }
                                    Spacer()
                                    Text("\(entry.points) 分")
                                        .font(PixelFont.body)
                                        .foregroundStyle(PixelPalette.ink)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .simultaneousGesture(scrollAwareDragGesture)
    }

    private func summaryText(for evaluation: MatchEvaluation) -> String {
        switch evaluation.status {
        case .pending:
            return evaluation.message.isEmpty ? "等待录入" : evaluation.message
        case .error:
            return evaluation.message
        case .final:
            if evaluation.absence != .none {
                return evaluation.winner == .a ? "对手缺席，我方 2 分" : "我方缺席，对手 2 分"
            }
            return "已可结算 \(evaluation.winsA):\(evaluation.winsB)"
        }
    }

    private var scrollAwareDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { _ in onScrollActivity(true) }
            .onEnded { _ in onScrollActivity(false) }
    }
}

private struct ScoreEntryView: View {
    @ObservedObject var store: ScoreboardStore
    let onScrollActivity: (Bool) -> Void
    @State private var pointTargetDraft: String

    init(store: ScoreboardStore, onScrollActivity: @escaping (Bool) -> Void) {
        self.store = store
        self.onScrollActivity = onScrollActivity
        _pointTargetDraft = State(initialValue: "\(store.current.pointTarget)")
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                PixelPanel(title: "参赛信息", accent: PixelPalette.blue) {
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            PixelTextField(title: "姓名", text: binding(\.viewerName), placeholder: "例如 张三")
                            PixelTextField(title: "学号", text: binding(\.viewerStudentId), placeholder: "例如 20240001")
                        }

                        HStack(spacing: 12) {
                            PixelTextField(title: "我方代码", text: binding(\.viewerCode), placeholder: "2-4")
                            PixelTextField(title: "对手代码", text: binding(\.opponentCode), placeholder: "9-6")
                        }
                    }
                }

                PixelPanel(title: "本场记分制度", accent: PixelPalette.mint) {
                    VStack(alignment: .leading, spacing: 10) {
                        PixelTextField(title: "当前分制", text: pointTargetBinding, placeholder: "默认 21", keyboardType: .numberPad)
                        Text("默认 21 分制，三局两胜不变。")
                            .font(PixelFont.caption)
                            .foregroundStyle(PixelPalette.subInk)
                    }
                }

                PixelPanel(title: "判定模式", accent: PixelPalette.yellow) {
                    HStack(spacing: 10) {
                        ForEach(AbsenceOption.allCases) { option in
                            PixelToggleChip(
                                title: title(for: option),
                                isSelected: store.current.absence == option
                            ) {
                                updateCurrent { current in
                                    current.absence = option
                                }
                            }
                        }
                    }
                }

                PixelPanel(title: "三局比分", accent: PixelPalette.pink) {
                    VStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { index in
                            PixelSetInputRow(
                                title: "第\(index + 1)局",
                                aText: setBinding(index: index, side: .a),
                                bText: setBinding(index: index, side: .b)
                            )
                        }
                    }
                }

                PixelPanel(title: "当前判定", accent: PixelPalette.mint) {
                    EvaluationPanel(evaluation: store.evaluation, current: store.current)
                }

                PixelPanel(title: "操作区", accent: PixelPalette.purple) {
                    VStack(spacing: 12) {
                        PixelButton(title: "确认结算", icon: "checkmark.circle.fill", tint: PixelPalette.blue) {
                            store.settleCurrent()
                        }
                        PixelButton(title: "清空当前", icon: "trash.fill", tint: PixelPalette.rose) {
                            store.clearCurrent()
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .simultaneousGesture(scrollAwareDragGesture)
        .onChange(of: store.current.pointTarget) { newValue in
            let normalized = "\(newValue)"
            if pointTargetDraft != normalized {
                pointTargetDraft = normalized
            }
        }
    }

    private func title(for option: AbsenceOption) -> String {
        switch option {
        case .none:
            return "正常比赛"
        case .teamA:
            return "我方缺席"
        case .teamB:
            return "对手缺席"
        }
    }

    private func binding(_ keyPath: WritableKeyPath<CurrentMatchInput, String>) -> Binding<String> {
        Binding(
            get: { store.current[keyPath: keyPath] },
            set: { newValue in
                updateCurrent { current in
                    current[keyPath: keyPath] = newValue
                }
            }
        )
    }

    private var pointTargetBinding: Binding<String> {
        Binding(
            get: { pointTargetDraft },
            set: { newValue in
                let filtered = sanitizePointTargetDraft(newValue)
                pointTargetDraft = filtered
                updateCurrent { current in
                    if let target = validatedPointTarget(from: filtered) {
                        current.pointTarget = target
                    }
                }
            }
        )
    }

    private func setBinding(index: Int, side: SetSide) -> Binding<String> {
        Binding(
            get: {
                guard store.current.sets.indices.contains(index) else { return "" }
                return side == .a ? store.current.sets[index].a : store.current.sets[index].b
            },
            set: { newValue in
                updateCurrent { current in
                    guard current.sets.indices.contains(index) else { return }
                    if side == .a {
                        current.sets[index].a = sanitizeScoreInput(newValue)
                    } else {
                        current.sets[index].b = sanitizeScoreInput(newValue)
                    }
                }
            }
        )
    }

    private func updateCurrent(_ mutate: (inout CurrentMatchInput) -> Void) {
        var updated = store.current
        mutate(&updated)
        store.current = updated
    }

    private func sanitizeScoreInput(_ value: String) -> String {
        let filtered = value.filter(\.isNumber)
        return String(filtered.prefix(2))
    }

    private func sanitizePointTargetDraft(_ value: String) -> String {
        String(value.filter(\.isNumber).prefix(2))
    }

    private func validatedPointTarget(from value: String) -> Int? {
        guard let number = Int(value), number > 0 else {
            return nil
        }
        return min(number, 99)
    }

    private enum SetSide {
        case a
        case b
    }

    private var scrollAwareDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { _ in onScrollActivity(true) }
            .onEnded { _ in onScrollActivity(false) }
    }
}

private struct HistoryBoardView: View {
    @ObservedObject var store: ScoreboardStore
    let onScrollActivity: (Bool) -> Void

    var body: some View {
        if store.history.isEmpty {
            ScrollView(showsIndicators: false) {
                PixelPanel(title: "历史记录", accent: PixelPalette.purple) {
                    PixelEmptyState(
                        title: "暂无历史",
                        message: "结算后会在这里生成原生战绩卡片。"
                    )
                }
                .padding(16)
            }
            .simultaneousGesture(scrollAwareDragGesture)
        } else {
            List {
                Section {
                    ForEach(store.history) { record in
                        HistoryRecordCard(record: record) {
                            store.deleteRecord(record)
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .padding(.horizontal, 16)
            .simultaneousGesture(scrollAwareDragGesture)
        }
    }

    private var scrollAwareDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { _ in onScrollActivity(true) }
            .onEnded { _ in onScrollActivity(false) }
    }
}

private struct ReportBoardView: View {
    @ObservedObject var store: ScoreboardStore
    let onScrollActivity: (Bool) -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                switch store.makeReport() {
                case .failure(let error):
                    PixelPanel(title: "循环赛总表", accent: PixelPalette.yellow) {
                        PixelEmptyState(
                            title: "还不能生成总表",
                            message: error.message
                        )
                    }
                case .success(let report):
                    PixelPanel(title: "总表摘要", accent: PixelPalette.blue) {
                        VStack(spacing: 12) {
                            HStack(spacing: 12) {
                                PixelStatCard(title: "我的代码", value: report.viewer.code, caption: "主视角", tint: PixelPalette.blue)
                                PixelStatCard(title: "已赛", value: "\(report.matchesCount)", caption: "场次", tint: PixelPalette.mint)
                                PixelStatCard(title: "积分", value: "\(report.totalPoints)", caption: "累计", tint: PixelPalette.pink)
                            }

                            PixelSummaryRow(label: "姓名", value: report.viewer.name.isEmpty ? "未填写" : report.viewer.name)
                            PixelSummaryRow(label: "学号", value: report.viewer.studentId.isEmpty ? "未填写" : report.viewer.studentId)
                            PixelSummaryRow(label: "对手数", value: "\(report.opponentsCount)")
                        }
                    }

                    PixelPanel(title: "导出", accent: PixelPalette.mint) {
                        PixelButton(title: "导出总表 PDF", icon: "arrow.up.doc.fill", tint: PixelPalette.blue) {
                            store.exportReportPDF()
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .simultaneousGesture(scrollAwareDragGesture)
    }

    private var scrollAwareDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { _ in onScrollActivity(true) }
            .onEnded { _ in onScrollActivity(false) }
    }
}

private struct PixelTopBanner: View {
    @ObservedObject var store: ScoreboardStore
    let selectedTab: NativeTab

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("羽毛球比赛记分器")
                        .font(PixelFont.title)
                        .foregroundStyle(PixelPalette.ink)
                    Text(selectedTab.title + " / " + selectedTab.subtitle)
                        .font(PixelFont.caption)
                        .foregroundStyle(PixelPalette.subInk)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    PixelMiniBadge(title: "我方", value: store.current.sanitizedViewerCode)
                    PixelMiniBadge(title: "对手", value: store.current.displayOpponentCode, isPlaceholder: store.current.sanitizedOpponentCode.isEmpty)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
}

private struct PixelPanel<Content: View>: View {
    let title: String
    let accent: Color
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Rectangle()
                    .fill(accent)
                    .frame(width: 12, height: 12)
                    .overlay(
                        Rectangle()
                            .stroke(PixelPalette.ink, lineWidth: 2)
                    )
                Text(title)
                    .font(PixelFont.section)
                    .foregroundStyle(PixelPalette.ink)
                Spacer()
            }
            content
        }
        .padding(16)
        .background(PixelPalette.panel)
        .overlay(
            Rectangle()
                .stroke(PixelPalette.ink, lineWidth: 3)
        )
    }
}

private struct PixelStatCard: View {
    let title: String
    let value: String
    let caption: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(PixelFont.mini)
                .foregroundStyle(PixelPalette.subInk)
            Text(value)
                .font(PixelFont.metric)
                .foregroundStyle(PixelPalette.ink)
                .minimumScaleFactor(0.65)
                .lineLimit(1)
            Text(caption)
                .font(PixelFont.caption)
                .foregroundStyle(PixelPalette.subInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(tint.opacity(0.28))
        .overlay(
            Rectangle()
                .stroke(PixelPalette.ink, lineWidth: 3)
        )
    }
}

private struct PixelActionButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(PixelPalette.ink)
                Text(title)
                    .font(PixelFont.body)
                    .foregroundStyle(PixelPalette.ink)
                Text(subtitle)
                    .font(PixelFont.caption)
                    .foregroundStyle(PixelPalette.subInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: 90)
            .padding(12)
            .background(tint.opacity(0.4))
            .overlay(
                Rectangle()
                    .stroke(PixelPalette.ink, lineWidth: 3)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct PixelCodeBadge: View {
    let code: String
    let label: String
    var isPlaceholder: Bool = false

    private let side: CGFloat = 112

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.system(size: 14, weight: .black, design: .monospaced))
                .foregroundStyle(PixelPalette.subInk)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 8)

            ZStack {
                if isPlaceholder {
                    PixelQuestionMark()
                } else {
                    Text(code)
                        .font(.system(size: 22, weight: .black, design: .monospaced))
                        .foregroundStyle(PixelPalette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: side, height: side, alignment: .topLeading)
        .background(Color.white)
        .overlay(
            Rectangle()
                .stroke(PixelPalette.ink, lineWidth: 3)
        )
    }
}

private struct PixelQuestionMark: View {
    private let pattern: [[Int]] = [
        [0, 1, 1, 1, 0],
        [1, 0, 0, 0, 1],
        [0, 0, 0, 1, 0],
        [0, 0, 1, 0, 0],
        [0, 0, 1, 0, 0],
        [0, 0, 0, 0, 0],
        [0, 0, 1, 0, 0]
    ]

    var body: some View {
        VStack(spacing: 2) {
            ForEach(Array(pattern.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 2) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, pixel in
                        Rectangle()
                            .fill(pixel == 1 ? PixelPalette.ink : Color.clear)
                            .frame(width: 7, height: 7)
                    }
                }
            }
        }
        .frame(width: 44, height: 60, alignment: .center)
        .accessibilityLabel("等待填写对手代码")
    }
}

private struct PixelSummaryRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(label)
                .font(PixelFont.caption)
                .foregroundStyle(PixelPalette.subInk)
                .frame(width: 62, alignment: .leading)
            Text(value)
                .font(PixelFont.body)
                .foregroundStyle(PixelPalette.ink)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
    }
}

private struct PixelButton: View {
    let title: String
    let icon: String
    var tint: Color = PixelPalette.blue
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .black))
                Text(title)
                    .font(PixelFont.body)
                Spacer()
            }
            .foregroundStyle(PixelPalette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(tint)
            .overlay(
                Rectangle()
                    .stroke(PixelPalette.ink, lineWidth: 3)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct PixelTextField: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    var keyboardType: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(PixelFont.caption)
                .foregroundStyle(PixelPalette.subInk)
            TextField(placeholder, text: $text)
                .font(PixelFont.body)
                .keyboardType(keyboardType)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(Color.white)
                .overlay(
                    Rectangle()
                        .stroke(PixelPalette.ink, lineWidth: 3)
                )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PixelToggleChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(PixelFont.caption)
                .foregroundStyle(PixelPalette.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(isSelected ? PixelPalette.yellow : Color.white)
                .overlay(
                    Rectangle()
                        .stroke(PixelPalette.ink, lineWidth: 3)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct PixelSetInputRow: View {
    let title: String
    @Binding var aText: String
    @Binding var bText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(PixelFont.caption)
                .foregroundStyle(PixelPalette.subInk)

            HStack(spacing: 12) {
                PixelNumberField(text: $aText, placeholder: "我方")
                Text(":")
                    .font(PixelFont.section)
                    .foregroundStyle(PixelPalette.ink)
                PixelNumberField(text: $bText, placeholder: "对手")
            }
        }
    }
}

private struct PixelNumberField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        TextField(placeholder, text: $text)
            .font(PixelFont.body)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.center)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .overlay(
                Rectangle()
                    .stroke(PixelPalette.ink, lineWidth: 3)
            )
    }
}

private struct EvaluationPanel: View {
    let evaluation: MatchEvaluation
    let current: CurrentMatchInput

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PixelSummaryRow(label: "分制", value: "\(current.pointTarget)分制")
            PixelSummaryRow(label: "状态", value: titleText)
            PixelSummaryRow(label: "提示", value: messageText)
            PixelSummaryRow(label: "积分", value: "\(evaluation.pointsA):\(evaluation.pointsB)")

            if !evaluation.sets.isEmpty {
                PixelSummaryRow(
                    label: "局分",
                    value: evaluation.sets.map { "\($0.a):\($0.b)" }.joined(separator: "  |  ")
                )
            }

            HStack(spacing: 12) {
                PixelCodeBadge(code: current.sanitizedViewerCode, label: "我方")
                Text("\(evaluation.winsA):\(evaluation.winsB)")
                    .font(.system(size: 24, weight: .black, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(PixelPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(minWidth: 44)
                    .fixedSize(horizontal: true, vertical: false)
                PixelCodeBadge(code: current.displayOpponentCode, label: "对手", isPlaceholder: current.sanitizedOpponentCode.isEmpty)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private var titleText: String {
        switch evaluation.status {
        case .pending:
            return "等待完成"
        case .error:
            return "录入有误"
        case .final:
            return "可以结算"
        }
    }

    private var messageText: String {
        if evaluation.absence == .teamA {
            return "我方缺席，对手直接获胜。"
        }
        if evaluation.absence == .teamB {
            return "对手缺席，我方直接获胜。"
        }
        if evaluation.message.isEmpty {
            return evaluation.status == .final ? "本场已满足结算条件。" : "请继续录入局分。"
        }
        return evaluation.message
    }
}

private struct HistoryRecordCard: View {
    let record: MatchRecord
    let onDelete: () -> Void

    var body: some View {
        PixelPanel(title: "\(record.teamA) VS \(record.teamB)", accent: record.winner == .a ? PixelPalette.blue : PixelPalette.pink) {
            VStack(spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(formatDate(record.timestamp))
                            .font(PixelFont.caption)
                            .foregroundStyle(PixelPalette.subInk)
                        Text(record.absence == .none ? "\(record.winsA):\(record.winsB)" : "缺席判定")
                            .font(PixelFont.metric)
                            .foregroundStyle(PixelPalette.ink)
                    }
                    Spacer()
                    Button(role: .destructive, action: onDelete) {
                        Label("删除", systemImage: "trash.fill")
                            .font(PixelFont.caption)
                            .foregroundStyle(PixelPalette.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(PixelPalette.rose)
                            .overlay(
                                Rectangle()
                                    .stroke(PixelPalette.ink, lineWidth: 2)
                            )
                    }
                    .buttonStyle(.plain)
                }

                PixelSummaryRow(label: "分制", value: "\(record.pointTarget)分制")
                PixelSummaryRow(
                    label: "局分",
                    value: record.absence == .none
                        ? record.sets.map { "\($0.a):\($0.b)" }.joined(separator: "  |  ")
                        : "按照缺席规则判定"
                )
                PixelSummaryRow(label: "积分", value: "\(record.pointsA):\(record.pointsB)")
                PixelSummaryRow(label: "获胜方", value: record.winner == .a ? record.teamA : record.teamB)
            }
        }
    }
}

private struct ReportMatrixView: View {
    let report: ReportData
    private let rowHeaderWidth: CGFloat = 84
    private let cellWidth: CGFloat = 140

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    matrixHeaderCell("代码", width: rowHeaderWidth)
                    ForEach(report.columns, id: \.id) { column in
                        matrixHeaderCell(column.label, width: cellWidth)
                    }
                }

                ForEach(report.codes, id: \.self) { rowCode in
                    HStack(spacing: 0) {
                        matrixRowHeader(rowCode)
                        ForEach(report.columns, id: \.id) { column in
                            let match = report.matchForCell(rowCode: rowCode, column: column)
                            matrixBodyCell(
                                match.map { report.cellText(rowCode: rowCode, match: $0) } ?? "",
                                isDiagonal: column.code == rowCode
                            )
                        }
                    }
                }
            }
            .overlay(
                Rectangle()
                    .stroke(PixelPalette.ink, lineWidth: 3)
            )
        }
    }

    private func matrixHeaderCell(_ title: String, width: CGFloat) -> some View {
        Text(title)
            .font(PixelFont.caption)
            .foregroundStyle(PixelPalette.ink)
            .frame(width: width, height: 50)
            .background(PixelPalette.yellow)
            .overlay(
                Rectangle()
                    .stroke(PixelPalette.ink, lineWidth: 2)
            )
    }

    private func matrixRowHeader(_ title: String) -> some View {
        Text(title)
            .font(PixelFont.body)
            .foregroundStyle(PixelPalette.ink)
            .frame(width: rowHeaderWidth)
            .frame(minHeight: 84)
            .background(PixelPalette.blue.opacity(0.35))
            .overlay(
                Rectangle()
                    .stroke(PixelPalette.ink, lineWidth: 2)
            )
    }

    private func matrixBodyCell(_ title: String, isDiagonal: Bool) -> some View {
        let lines = title.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        return VStack(spacing: 6) {
            if isDiagonal {
                Text("-")
                    .font(PixelFont.body)
                    .fontWeight(.bold)
            } else if let first = lines.first, !first.isEmpty {
                Text(first)
                    .font(PixelFont.body)
                    .fontWeight(.bold)
                ForEach(Array(lines.dropFirst().enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(PixelFont.caption)
                }
            } else {
                Text(" ")
                    .font(PixelFont.body)
            }
        }
            .foregroundStyle(PixelPalette.ink)
            .frame(width: cellWidth)
            .frame(minHeight: 104)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(isDiagonal ? PixelPalette.panel : Color.white)
            .multilineTextAlignment(.center)
            .overlay(
                Rectangle()
                    .stroke(PixelPalette.ink, lineWidth: 2)
            )
    }
}

private struct PixelStatusBanner: View {
    let message: StatusMessage

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color(for: message.kind))
                .frame(width: 12, height: 12)
                .overlay(
                    Circle()
                        .stroke(PixelPalette.ink, lineWidth: 2)
                )
            Text(message.text)
                .font(PixelFont.caption)
                .foregroundStyle(PixelPalette.ink)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.92))
        .overlay(
            Rectangle()
                .stroke(PixelPalette.ink, lineWidth: 3)
        )
    }

    private func color(for kind: StatusKind) -> Color {
        switch kind {
        case .info:
            return PixelPalette.yellow
        case .success:
            return PixelPalette.mint
        case .error:
            return PixelPalette.rose
        }
    }
}

private struct PixelEmptyState: View {
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(PixelFont.body)
                .foregroundStyle(PixelPalette.ink)
            Text(message)
                .font(PixelFont.caption)
                .foregroundStyle(PixelPalette.subInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white)
        .overlay(
            Rectangle()
                .stroke(PixelPalette.ink, lineWidth: 3)
        )
    }
}

private struct PixelMiniBadge: View {
    let title: String
    let value: String
    var isPlaceholder: Bool = false

    private let badgeWidth: CGFloat = 96

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(PixelFont.mini)
                .foregroundStyle(PixelPalette.subInk)
                .lineLimit(1)
            Text(value)
                .font(PixelFont.caption)
                .foregroundStyle(isPlaceholder ? PixelPalette.subInk : PixelPalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(width: badgeWidth, alignment: .leading)
        .background(Color.white.opacity(0.95))
        .overlay(
            Rectangle()
                .stroke(PixelPalette.ink, lineWidth: 2)
        )
    }
}

private struct PixelRankBadge: View {
    let rank: Int

    var body: some View {
        Text("\(rank)")
            .font(PixelFont.body)
            .foregroundStyle(PixelPalette.ink)
            .frame(width: 34, height: 34)
            .background(PixelPalette.yellow)
            .overlay(
                Rectangle()
                    .stroke(PixelPalette.ink, lineWidth: 3)
            )
    }
}

private struct PixelTabBar: View {
    @Binding var selectedTab: NativeTab

    var body: some View {
        HStack(spacing: 8) {
            ForEach(NativeTab.allCases) { tab in
                Button {
                    selectedTab = tab
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: .black))
                        Text(tab.title)
                            .font(PixelFont.mini)
                    }
                    .foregroundStyle(PixelPalette.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(selectedTab == tab ? PixelPalette.blue : Color.white)
                    .overlay(
                        Rectangle()
                            .stroke(PixelPalette.ink, lineWidth: 3)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(PixelPalette.panel)
        .overlay(
            Rectangle()
                .stroke(PixelPalette.ink, lineWidth: 3)
        )
    }
}

private struct PixelCanvas: View {
    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.98, green: 0.97, blue: 0.92), Color(red: 0.93, green: 0.95, blue: 1.0)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
    }
}

private enum PixelPalette {
    static let ink = Color(red: 0.12, green: 0.11, blue: 0.17)
    static let subInk = Color(red: 0.35, green: 0.34, blue: 0.41)
    static let panel = Color(red: 0.98, green: 0.97, blue: 0.99)
    static let blue = Color(red: 0.45, green: 0.73, blue: 1.00)
    static let mint = Color(red: 0.62, green: 0.91, blue: 0.73)
    static let pink = Color(red: 1.00, green: 0.77, blue: 0.83)
    static let purple = Color(red: 0.79, green: 0.74, blue: 1.00)
    static let yellow = Color(red: 1.00, green: 0.91, blue: 0.57)
    static let rose = Color(red: 1.00, green: 0.70, blue: 0.74)
}

private enum PixelFont {
    static let title = Font.system(size: 24, weight: .black, design: .monospaced)
    static let section = Font.system(size: 18, weight: .heavy, design: .monospaced)
    static let body = Font.system(size: 16, weight: .bold, design: .monospaced)
    static let caption = Font.system(size: 12, weight: .bold, design: .monospaced)
    static let mini = Font.system(size: 10, weight: .bold, design: .monospaced)
    static let metric = Font.system(size: 28, weight: .black, design: .monospaced)
}

private func formatDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateFormat = "MM-dd HH:mm"
    return formatter.string(from: date)
}
