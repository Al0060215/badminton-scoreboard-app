import Foundation
import SwiftUI
import UIKit

private let defaultViewerCode = "2-4"
private let legacyViewerCode = "2-1"
private let maximumBackupFileSize = 2 * 1024 * 1024
private let maximumImportedHistoryCount = 600
private let maximumReportMatchCount = 300

enum AbsenceOption: String, Codable, CaseIterable, Identifiable {
    case none
    case teamA
    case teamB

    var id: String { rawValue }
}

enum MatchWinner: String, Codable {
    case a = "A"
    case b = "B"
}

enum EvaluationStatus {
    case pending
    case error
    case final
}

enum StatusKind {
    case info
    case success
    case error
}

struct SetInput: Codable, Hashable {
    var a: String = ""
    var b: String = ""

    init(a: String = "", b: String = "") {
        self.a = sanitizeSetInput(a)
        self.b = sanitizeSetInput(b)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        a = sanitizeSetInput(try container.decodeIfPresent(String.self, forKey: .a) ?? "")
        b = sanitizeSetInput(try container.decodeIfPresent(String.self, forKey: .b) ?? "")
    }

    enum CodingKeys: String, CodingKey {
        case a
        case b
    }
}

struct PlayerSnapshot: Codable, Hashable {
    var name: String = ""
    var studentId: String = ""
    var code: String = ""
}

struct CurrentMatchInput: Codable {
    var viewerName: String = ""
    var viewerStudentId: String = ""
    var viewerCode: String = defaultViewerCode
    var opponentCode: String = ""
    var pointTarget: Int = 21
    var absence: AbsenceOption = .none
    var sets: [SetInput] = Array(repeating: SetInput(), count: 3)

    init() {
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedViewerName = try container.decodeIfPresent(String.self, forKey: .viewerName)
        let decodedMemberAName = try container.decodeIfPresent(String.self, forKey: .memberAName)
        viewerName = sanitizeProfileText(decodedViewerName ?? decodedMemberAName ?? "")

        let decodedViewerStudentId = try container.decodeIfPresent(String.self, forKey: .viewerStudentId)
        let decodedMemberAStudentId = try container.decodeIfPresent(String.self, forKey: .memberAStudentId)
        viewerStudentId = sanitizeProfileText(decodedViewerStudentId ?? decodedMemberAStudentId ?? "")

        let decodedViewerCode = try container.decodeIfPresent(String.self, forKey: .viewerCode)
        let decodedTeamA = try container.decodeIfPresent(String.self, forKey: .teamA)
        let decodedMemberACode = try container.decodeIfPresent(String.self, forKey: .memberACode)
        viewerCode = sanitizeTeamCode(
            migrateViewerCode(decodedViewerCode ?? decodedTeamA ?? decodedMemberACode ?? defaultViewerCode),
            fallback: defaultViewerCode
        )

        let decodedTeamB = try container.decodeIfPresent(String.self, forKey: .teamB)
        let decodedMemberBCode = try container.decodeIfPresent(String.self, forKey: .memberBCode)
        opponentCode = sanitizeTeamCode(
            decodedTeamB ?? decodedMemberBCode ?? "",
            fallback: ""
        )
        pointTarget = sanitizePointTarget(try container.decodeIfPresent(Int.self, forKey: .pointTarget) ?? 21)
        absence = AbsenceOption(rawValue: try container.decodeIfPresent(String.self, forKey: .absence) ?? "") ?? .none

        let decodedSets = try container.decodeIfPresent([SetInput].self, forKey: .sets) ?? []
        sets = normalizedSetInputs(decodedSets)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sanitizeProfileText(viewerName), forKey: .viewerName)
        try container.encode(sanitizeProfileText(viewerStudentId), forKey: .viewerStudentId)
        try container.encode(sanitizedViewerCode, forKey: .viewerCode)
        try container.encode(sanitizedViewerCode, forKey: .teamA)
        try container.encode(sanitizedOpponentCode, forKey: .teamB)
        try container.encode(sanitizePointTarget(pointTarget), forKey: .pointTarget)
        try container.encode(absence.rawValue, forKey: .absence)
        try container.encode(normalizedSetInputs(sets), forKey: .sets)
    }

    var sanitizedViewerCode: String {
        sanitizeTeamCode(viewerCode, fallback: defaultViewerCode)
    }

    var sanitizedOpponentCode: String {
        sanitizeTeamCode(opponentCode, fallback: "")
    }

    var displayOpponentCode: String {
        sanitizedOpponentCode.isEmpty ? "?" : sanitizedOpponentCode
    }

    enum CodingKeys: String, CodingKey {
        case viewerName
        case viewerStudentId
        case viewerCode
        case teamA
        case teamB
        case memberAName
        case memberAStudentId
        case memberACode
        case memberBCode
        case pointTarget
        case absence
        case sets
    }
}

struct MatchRecord: Identifiable, Codable, Hashable {
    var id: String
    var timestamp: Date
    var teamA: String
    var teamB: String
    var memberA: PlayerSnapshot
    var memberB: PlayerSnapshot
    var absence: AbsenceOption
    var pointTarget: Int
    var sets: [RecordedSet]
    var winsA: Int
    var winsB: Int
    var winner: MatchWinner
    var pointsA: Int
    var pointsB: Int

    init(
        id: String,
        timestamp: Date,
        teamA: String,
        teamB: String,
        memberA: PlayerSnapshot,
        memberB: PlayerSnapshot,
        absence: AbsenceOption,
        pointTarget: Int,
        sets: [RecordedSet],
        winsA: Int,
        winsB: Int,
        winner: MatchWinner,
        pointsA: Int,
        pointsB: Int
    ) {
        self.id = id
        self.timestamp = timestamp
        self.teamA = sanitizeTeamCode(migrateViewerCode(teamA), fallback: defaultViewerCode)
        self.teamB = sanitizeTeamCode(teamB, fallback: "9-6")
        self.memberA = memberA
        self.memberB = memberB
        self.absence = absence
        self.pointTarget = sanitizePointTarget(pointTarget)
        self.sets = Array(sets.prefix(3))
        self.winsA = winsA
        self.winsB = winsB
        self.winner = winner
        self.pointsA = pointsA
        self.pointsB = pointsB
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        let timestampString = try container.decodeIfPresent(String.self, forKey: .timestamp) ?? ""
        timestamp = decodeDate(timestampString) ?? Date()

        let decodedTeamA = try container.decodeIfPresent(String.self, forKey: .teamA)
        let decodedMemberACode = try container.decodeIfPresent(String.self, forKey: .memberACode)
        teamA = sanitizeTeamCode(
            migrateViewerCode(decodedTeamA ?? decodedMemberACode ?? defaultViewerCode),
            fallback: defaultViewerCode
        )

        let decodedTeamB = try container.decodeIfPresent(String.self, forKey: .teamB)
        let decodedMemberBCode = try container.decodeIfPresent(String.self, forKey: .memberBCode)
        teamB = sanitizeTeamCode(
            decodedTeamB ?? decodedMemberBCode ?? "9-6",
            fallback: "9-6"
        )

        memberA = try container.decodeIfPresent(PlayerSnapshot.self, forKey: .memberA)
            ?? PlayerSnapshot(
                name: sanitizeProfileText(try container.decodeIfPresent(String.self, forKey: .memberAName) ?? ""),
                studentId: sanitizeProfileText(try container.decodeIfPresent(String.self, forKey: .memberAStudentId) ?? ""),
                code: teamA
            )
        memberB = try container.decodeIfPresent(PlayerSnapshot.self, forKey: .memberB)
            ?? PlayerSnapshot(
                name: sanitizeProfileText(try container.decodeIfPresent(String.self, forKey: .memberBName) ?? ""),
                studentId: sanitizeProfileText(try container.decodeIfPresent(String.self, forKey: .memberBStudentId) ?? ""),
                code: teamB
            )

        absence = AbsenceOption(rawValue: try container.decodeIfPresent(String.self, forKey: .absence) ?? "") ?? .none
        pointTarget = sanitizePointTarget(try container.decodeIfPresent(Int.self, forKey: .pointTarget) ?? 21)
        sets = (try container.decodeIfPresent([RecordedSet].self, forKey: .sets) ?? []).prefix(3).map { $0 }
        winsA = max(0, try container.decodeIfPresent(Int.self, forKey: .winsA) ?? inferredWins(from: sets).0)
        winsB = max(0, try container.decodeIfPresent(Int.self, forKey: .winsB) ?? inferredWins(from: sets).1)
        pointsA = try container.decodeIfPresent(Int.self, forKey: .pointsA) ?? 0
        pointsB = try container.decodeIfPresent(Int.self, forKey: .pointsB) ?? 0
        let decodedWinner = try container.decodeIfPresent(String.self, forKey: .winner)
        winner = MatchWinner(rawValue: decodedWinner ?? "") ?? (pointsA >= pointsB ? .a : .b)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(iso8601Formatter.string(from: timestamp), forKey: .timestamp)
        try container.encode(teamA, forKey: .teamA)
        try container.encode(teamB, forKey: .teamB)
        try container.encode(memberA, forKey: .memberA)
        try container.encode(memberB, forKey: .memberB)
        try container.encode(absence.rawValue, forKey: .absence)
        try container.encode(pointTarget, forKey: .pointTarget)
        try container.encode(sets, forKey: .sets)
        try container.encode(winsA, forKey: .winsA)
        try container.encode(winsB, forKey: .winsB)
        try container.encode(winner.rawValue, forKey: .winner)
        try container.encode(pointsA, forKey: .pointsA)
        try container.encode(pointsB, forKey: .pointsB)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case timestamp
        case teamA
        case teamB
        case memberA
        case memberB
        case memberAName
        case memberAStudentId
        case memberACode
        case memberBName
        case memberBStudentId
        case memberBCode
        case absence
        case pointTarget
        case sets
        case winsA
        case winsB
        case winner
        case pointsA
        case pointsB
    }
}

struct RecordedSet: Codable, Hashable {
    var a: Int
    var b: Int
}

struct LeaderboardEntry: Identifiable, Hashable {
    var id: String { team }
    var team: String
    var points: Int
    var matches: Int
}

struct EvaluatedSet: Hashable {
    var a: Int
    var b: Int
    var winner: MatchWinner
}

struct MatchEvaluation {
    var status: EvaluationStatus
    var hasAnyInput: Bool
    var message: String = ""
    var absence: AbsenceOption = .none
    var winner: MatchWinner = .a
    var pointsA: Int = 0
    var pointsB: Int = 0
    var winsA: Int = 0
    var winsB: Int = 0
    var sets: [EvaluatedSet] = []
}

struct ReportData {
    var title: String
    var viewer: PlayerSnapshot
    var codes: [String]
    var columns: [ReportColumn]
    var matches: [MatchRecord]
    var totalPoints: Int
    var matchesCount: Int
    var opponentsCount: Int
    private var matchesByPair: [String: [MatchRecord]]

    init(
        title: String,
        viewer: PlayerSnapshot,
        codes: [String],
        columns: [ReportColumn],
        matches: [MatchRecord],
        totalPoints: Int,
        matchesCount: Int,
        opponentsCount: Int
    ) {
        self.title = title
        self.viewer = viewer
        self.codes = codes
        self.columns = columns
        self.matches = matches
        self.totalPoints = totalPoints
        self.matchesCount = matchesCount
        self.opponentsCount = opponentsCount
        self.matchesByPair = Dictionary(grouping: matches) { match in
            ReportData.pairKey(match.teamA, match.teamB)
        }.mapValues { pairMatches in
            pairMatches.sorted { lhs, rhs in
                if lhs.timestamp == rhs.timestamp {
                    return lhs.id < rhs.id
                }
                return lhs.timestamp < rhs.timestamp
            }
        }
    }

    func cellText(rowCode: String, match: MatchRecord) -> String {
        let rowIsA = rowCode == match.teamA
        let rowWins = rowIsA ? match.winsA : match.winsB
        let colWins = rowIsA ? match.winsB : match.winsA
        let setLines = match.sets.map { rowIsA ? "\($0.a):\($0.b)" : "\($0.b):\($0.a)" }
        let resultLine = match.absence != .none
            ? "缺席判定"
            : "\(rowWins):\(colWins)"
        let detailLines: [String]
        if match.absence != .none {
            let winnerCode = match.winner == .a ? match.teamA : match.teamB
            detailLines = ["\(winnerCode)胜"]
        } else {
            detailLines = setLines
        }
        return ([resultLine] + detailLines).joined(separator: "\n")
    }

    func cellHTML(rowCode: String, match: MatchRecord) -> String {
        let text = cellText(rowCode: rowCode, match: match)
        guard !text.isEmpty else { return "" }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let first = lines.first else { return "" }

        let scoreLine = escapeHTML(first)
        let rest = lines.dropFirst().map { "<div class='sub-score'>\(escapeHTML($0))</div>" }.joined()

        return """
        <div class='match-block'>
          <div class='main-score'>\(scoreLine)</div>
          \(rest)
        </div>
        """
    }

    func matchForCell(rowCode: String, column: ReportColumn) -> MatchRecord? {
        let selfCode = viewer.code
        guard rowCode != column.code else {
            return nil
        }

        let isViewerRow = rowCode == selfCode
        let isViewerColumn = column.code == selfCode
        guard isViewerRow || isViewerColumn else { return nil }

        let opponent = isViewerRow ? column.code : rowCode
        let pair = matchesBetween(selfCode, opponent)
        let index = column.round - 1
        return pair.indices.contains(index) ? pair[index] : nil
    }

    private func matchesBetween(_ left: String, _ right: String) -> [MatchRecord] {
        matchesByPair[Self.pairKey(left, right)] ?? []
    }

    private static func pairKey(_ left: String, _ right: String) -> String {
        [left, right].sorted().joined(separator: "\u{1F}")
    }
}

struct ReportColumn: Hashable {
    var id: String
    var code: String
    var round: Int
    var label: String
}

struct Notice: Identifiable {
    let id = UUID()
    var title: String
    var message: String
}

struct ShareSheetItem: Identifiable {
    let id = UUID()
    var url: URL
}

struct StatusMessage {
    var text: String = ""
    var kind: StatusKind = .info
}

struct ScoreboardSummary {
    var leaderboard: [LeaderboardEntry] = []
    var uniqueOpponentsCount: Int = 0
    var totalPoints: Int = 0
}

struct ReportGenerationError: LocalizedError {
    let message: String

    var errorDescription: String? {
        message
    }
}

private struct PersistedState: Codable {
    var current: CurrentMatchInput
    var history: [MatchRecord]
}

private struct BackupEnvelope: Codable {
    var version: Int
    var exportedAt: String
    var data: PersistedState
}

@MainActor
final class ScoreboardStore: ObservableObject {
    @Published var current = CurrentMatchInput() {
        didSet {
            rebuildSummary()
            schedulePersistIfNeeded()
        }
    }
    @Published var history: [MatchRecord] = [] {
        didSet {
            rebuildSummary()
            schedulePersistIfNeeded()
        }
    }
    @Published var notice: Notice?
    @Published var shareSheetItem: ShareSheetItem?
    @Published var isImportingBackup = false
    @Published var isShowingClearHistoryConfirmation = false
    @Published var statusMessage = StatusMessage()
    @Published private var summary = ScoreboardSummary()

    private let storageKey = "badminton-integrated-scoreboard-v1"
    private let persistDebounceInterval: TimeInterval = 0.28
    private var isRestoring = false
    private var pendingPersistWorkItem: DispatchWorkItem?
    private var pendingStatusClearWorkItem: DispatchWorkItem?

    init() {
        Task { await restore() }
    }

    var evaluation: MatchEvaluation {
        ScoreboardEngine.evaluate(current)
    }

    var leaderboard: [LeaderboardEntry] {
        summary.leaderboard
    }

    var recordedMatchesCount: Int {
        history.count
    }

    var uniqueOpponentsCount: Int {
        summary.uniqueOpponentsCount
    }

    var totalPoints: Int {
        summary.totalPoints
    }

    func settleCurrent() {
        guard !current.sanitizedOpponentCode.isEmpty else {
            setStatus("请先填写对手代码。", kind: .error)
            return
        }

        let result = evaluation
        guard result.status == .final else {
            let message = result.status == .error ? result.message : "当前比赛信息未完整，无法结算。"
            setStatus(message, kind: .error)
            return
        }

        let record = MatchRecord(
            id: UUID().uuidString,
            timestamp: Date(),
            teamA: current.sanitizedViewerCode,
            teamB: current.sanitizedOpponentCode,
            memberA: PlayerSnapshot(
                name: sanitizeProfileText(current.viewerName),
                studentId: sanitizeProfileText(current.viewerStudentId),
                code: current.sanitizedViewerCode
            ),
            memberB: PlayerSnapshot(
                name: "",
                studentId: "",
                code: current.sanitizedOpponentCode
            ),
            absence: current.absence,
            pointTarget: current.pointTarget,
            sets: result.sets.map { RecordedSet(a: $0.a, b: $0.b) },
            winsA: result.winsA,
            winsB: result.winsB,
            winner: result.winner,
            pointsA: result.pointsA,
            pointsB: result.pointsB
        )

        history.insert(record, at: 0)
        current.absence = .none
        current.opponentCode = ""
        current.pointTarget = 21
        current.sets = Array(repeating: SetInput(), count: 3)
        setStatus("已结算并写入历史记录。", kind: .success)
    }

    func clearCurrent() {
        current.absence = .none
        current.opponentCode = ""
        current.pointTarget = 21
        current.sets = Array(repeating: SetInput(), count: 3)
        setStatus("当前输入已清空。", kind: .success)
    }

    func deleteRecord(_ record: MatchRecord) {
        history.removeAll { $0.id == record.id }
        setStatus("已删除1条历史记录。", kind: .success)
    }

    func clearHistory() {
        history = []
        setStatus("历史记录已清空。", kind: .success)
    }

    func exportBackup() {
        let envelope = BackupEnvelope(
            version: 1,
            exportedAt: iso8601Formatter.string(from: Date()),
            data: PersistedState(current: current, history: history)
        )

        do {
            let data = try JSONEncoder.prettyPrinted.encode(envelope)
            let fileName = "badminton-scoreboard-\(fileTimestamp(Date())).json"
            shareSheetItem = try ShareFileFactory.writeTemporaryFile(data: data, fileName: fileName)
            setStatus("已生成 JSON 备份文件。", kind: .success, autoDismissAfter: 3)
        } catch {
            notice = Notice(title: "导出失败", message: error.localizedDescription)
        }
    }

    func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            importBackup(from: url)
        case .failure(let error):
            if (error as NSError).code != NSUserCancelledError {
                notice = Notice(title: "导入失败", message: error.localizedDescription)
            }
        }
    }

    func exportReportPDF() {
        switch makeReport() {
        case .success(let report):
            do {
                let html = ScoreboardReportExporter.buildHTML(report: report)
                let data = try ScoreboardReportExporter.makePDFData(from: html)
                let fileName = "2024级羽毛球团体循环赛表格.pdf"
                shareSheetItem = try ShareFileFactory.writeTemporaryFile(data: data, fileName: fileName)
                setStatus("已生成总表 PDF。", kind: .success, autoDismissAfter: 3)
            } catch {
                notice = Notice(title: "导出失败", message: error.localizedDescription)
            }
        case .failure(let error):
            setStatus(error.message, kind: .error)
        }
    }

    func makeReport() -> Result<ReportData, ReportGenerationError> {
        guard history.count <= maximumReportMatchCount else {
            return .failure(ReportGenerationError(message: "历史记录超过 \(maximumReportMatchCount) 场，请先精简记录后再导出 PDF。"))
        }

        return ScoreboardEngine.makeReport(current: current, history: history)
    }

    private func importBackup(from url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let fileSize = try backupFileSize(for: url)
            guard fileSize <= maximumBackupFileSize else {
                notice = Notice(title: "导入失败", message: "备份文件不能超过 \(formatByteCount(maximumBackupFileSize))。")
                return
            }

            let data = try Data(contentsOf: url)
            if let envelope = try? JSONDecoder.compatible.decode(BackupEnvelope.self, from: data) {
                apply(state: envelope.data)
                setStatus("导入完成。", kind: .success)
                return
            }

            let rawState = try JSONDecoder.compatible.decode(PersistedState.self, from: data)
            apply(state: rawState)
            setStatus("导入完成。", kind: .success)
        } catch {
            notice = Notice(title: "导入失败", message: "文件格式不是有效的记分备份。")
        }
    }

    private func apply(state: PersistedState) {
        guard state.history.count <= maximumImportedHistoryCount else {
            notice = Notice(title: "导入失败", message: "备份中最多支持 \(maximumImportedHistoryCount) 条历史记录。")
            return
        }

        isRestoring = true
        current = migrateCurrentInput(state.current)
        history = state.history.map(migrateRecord)
        isRestoring = false
        persistImmediatelyIfNeeded()
    }

    private func rebuildSummary() {
        summary = ScoreboardEngine.summary(from: history, viewerCode: current.sanitizedViewerCode)
    }

    private func restore() async {
        let storageKey = storageKey
        let state = await Task.detached(priority: .userInitiated) {
            guard let data = UserDefaults.standard.data(forKey: storageKey) else {
                return Optional<PersistedState>.none
            }

            return try? JSONDecoder.compatible.decode(PersistedState.self, from: data)
        }.value

        guard let state else {
            return
        }

        apply(state: state)
    }

    private func schedulePersistIfNeeded() {
        guard !isRestoring else { return }
        pendingPersistWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.persistImmediatelyIfNeeded()
        }
        pendingPersistWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + persistDebounceInterval, execute: workItem)
    }

    private func persistImmediatelyIfNeeded() {
        guard !isRestoring else { return }
        do {
            let data = try JSONEncoder().encode(PersistedState(current: current, history: history))
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            notice = Notice(title: "保存失败", message: "本地保存失败：\(error.localizedDescription)")
        }
    }

    private func setStatus(_ text: String, kind: StatusKind, autoDismissAfter delay: TimeInterval? = nil) {
        pendingStatusClearWorkItem?.cancel()
        statusMessage = StatusMessage(text: text, kind: kind)

        guard let delay, delay > 0 else { return }

        let currentText = text
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.statusMessage.text == currentText {
                self.statusMessage = StatusMessage()
            }
        }
        pendingStatusClearWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }
}

private func migrateViewerCode(_ code: String) -> String {
    code == legacyViewerCode ? defaultViewerCode : code
}

private func migrateCurrentInput(_ current: CurrentMatchInput) -> CurrentMatchInput {
    var migrated = current
    migrated.viewerCode = migrateViewerCode(migrated.viewerCode)
    return migrated
}

private func migrateRecord(_ record: MatchRecord) -> MatchRecord {
    MatchRecord(
        id: record.id,
        timestamp: record.timestamp,
        teamA: migrateViewerCode(record.teamA),
        teamB: record.teamB,
        memberA: PlayerSnapshot(
            name: record.memberA.name,
            studentId: record.memberA.studentId,
            code: migrateViewerCode(record.memberA.code)
        ),
        memberB: record.memberB,
        absence: record.absence,
        pointTarget: record.pointTarget,
        sets: record.sets,
        winsA: record.winsA,
        winsB: record.winsB,
        winner: record.winner,
        pointsA: record.pointsA,
        pointsB: record.pointsB
    )
}

enum ScoreboardEngine {
    static func evaluate(_ current: CurrentMatchInput) -> MatchEvaluation {
        let absence = current.absence
        let pointTarget = sanitizePointTarget(current.pointTarget)
        let sanitizedSets = normalizedSetInputs(current.sets)
        let hasAnyInput = absence != .none || sanitizedSets.contains { !$0.a.isEmpty || !$0.b.isEmpty }

        if absence == .teamA {
            return MatchEvaluation(status: .final, hasAnyInput: hasAnyInput, absence: absence, winner: .b, pointsA: -1, pointsB: 2)
        }

        if absence == .teamB {
            return MatchEvaluation(status: .final, hasAnyInput: hasAnyInput, absence: absence, winner: .a, pointsA: 2, pointsB: -1)
        }

        var blankSeen = false
        var evaluatedSets: [EvaluatedSet] = []
        for (index, set) in sanitizedSets.enumerated() {
            let rawA = set.a.trimmingCharacters(in: .whitespacesAndNewlines)
            let rawB = set.b.trimmingCharacters(in: .whitespacesAndNewlines)

            if rawA.isEmpty && rawB.isEmpty {
                blankSeen = true
                continue
            }

            if rawA.isEmpty || rawB.isEmpty {
                return MatchEvaluation(status: .error, hasAnyInput: hasAnyInput, message: "第\(index + 1)局比分不完整，请同时填写双方分数。")
            }

            if blankSeen {
                return MatchEvaluation(status: .error, hasAnyInput: hasAnyInput, message: "比分需按顺序填写，不能跳过中间局。")
            }

            guard let a = Int(rawA), let b = Int(rawB) else {
                return MatchEvaluation(status: .error, hasAnyInput: hasAnyInput, message: "第\(index + 1)局必须填写整数分数。")
            }

            if let error = validateSetScore(a: a, b: b, pointTarget: pointTarget) {
                return MatchEvaluation(status: .error, hasAnyInput: hasAnyInput, message: "第\(index + 1)局无效：\(error)")
            }

            evaluatedSets.append(EvaluatedSet(a: a, b: b, winner: a > b ? .a : .b))
        }

        if evaluatedSets.isEmpty {
            return MatchEvaluation(status: .pending, hasAnyInput: hasAnyInput, message: "尚未录入局分。")
        }

        if evaluatedSets.count < 2 {
            return MatchEvaluation(status: .pending, hasAnyInput: hasAnyInput, message: "至少需要两局有效比分才能结算。")
        }

        let winsA = evaluatedSets.filter { $0.winner == .a }.count
        let winsB = evaluatedSets.filter { $0.winner == .b }.count
        if winsA < 2 && winsB < 2 {
            return MatchEvaluation(status: .pending, hasAnyInput: hasAnyInput, message: "尚未产生两局胜者，请继续录入比分。")
        }

        let winner: MatchWinner = winsA > winsB ? .a : .b
        return MatchEvaluation(
            status: .final,
            hasAnyInput: hasAnyInput,
            absence: .none,
            winner: winner,
            pointsA: winner == .a ? 2 : 1,
            pointsB: winner == .b ? 2 : 1,
            winsA: winsA,
            winsB: winsB,
            sets: evaluatedSets
        )
    }

    static func leaderboard(from history: [MatchRecord]) -> [LeaderboardEntry] {
        var map: [String: LeaderboardEntry] = [:]
        for record in history {
            appendLeaderboard(map: &map, team: record.teamA, points: record.pointsA)
            appendLeaderboard(map: &map, team: record.teamB, points: record.pointsB)
        }

        return map.values
            .sorted {
                if $0.points != $1.points { return $0.points > $1.points }
                if $0.matches != $1.matches { return $0.matches > $1.matches }
                return $0.team.localizedCompare($1.team) == .orderedAscending
            }
    }

    static func summary(from history: [MatchRecord], viewerCode: String) -> ScoreboardSummary {
        let sanitizedViewerCode = sanitizeTeamCode(viewerCode, fallback: defaultViewerCode)
        var totalPoints = 0
        var opponents = Set<String>()

        for record in history {
            if record.teamA == sanitizedViewerCode {
                totalPoints += record.pointsA
                opponents.insert(record.teamB)
            } else if record.teamB == sanitizedViewerCode {
                totalPoints += record.pointsB
                opponents.insert(record.teamA)
            } else {
                opponents.insert(record.teamA)
                opponents.insert(record.teamB)
            }
        }

        opponents.remove(sanitizedViewerCode)

        return ScoreboardSummary(
            leaderboard: leaderboard(from: history),
            uniqueOpponentsCount: opponents.count,
            totalPoints: totalPoints
        )
    }

    static func makeReport(current: CurrentMatchInput, history: [MatchRecord]) -> Result<ReportData, ReportGenerationError> {
        let selfCode = current.sanitizedViewerCode
        if selfCode.isEmpty {
            return .failure(ReportGenerationError(message: "请先填写代码。"))
        }

        let involved = history.filter { $0.teamA == selfCode || $0.teamB == selfCode }
            .sorted {
                if $0.timestamp == $1.timestamp {
                    return $0.id < $1.id
                }
                return $0.timestamp < $1.timestamp
            }

        if involved.isEmpty {
            return .failure(ReportGenerationError(message: "代码 \(selfCode) 暂无比赛记录。"))
        }

        let viewer = resolveViewerProfile(current: current, selfCode: selfCode, matches: involved)
        let orderedCodes = buildOrderedCodes(selfCode: selfCode, matches: involved)
        let columns = buildColumns(for: involved, selfCode: selfCode)
        let totalPoints = involved.reduce(0) { partial, match in
            partial + (match.teamA == selfCode ? match.pointsA : match.pointsB)
        }
        return .success(
            ReportData(
                title: "2024级羽毛球团体循环赛表格",
                viewer: viewer,
                codes: orderedCodes,
                columns: columns,
                matches: involved,
                totalPoints: totalPoints,
                matchesCount: involved.count,
                opponentsCount: max(0, orderedCodes.count - 1)
            )
        )
    }

    private static func buildOrderedCodes(selfCode: String, matches: [MatchRecord]) -> [String] {
        var orderedCodes = [selfCode]
        var seen = Set<String>([selfCode])

        let orderedMatches = matches.sorted {
            if $0.timestamp == $1.timestamp { return $0.id < $1.id }
            return $0.timestamp < $1.timestamp
        }

        for match in orderedMatches {
            let opponent = match.teamA == selfCode ? match.teamB : match.teamA
            if !seen.contains(opponent) {
                seen.insert(opponent)
                orderedCodes.append(opponent)
            }
        }

        return orderedCodes
    }

    private static func buildColumns(for matches: [MatchRecord], selfCode: String) -> [ReportColumn] {
        let orderedMatches = matches.sorted {
            if $0.timestamp == $1.timestamp { return $0.id < $1.id }
            return $0.timestamp < $1.timestamp
        }

        var orderedCodes = [selfCode]
        var seen = Set<String>([selfCode])
        var pairTotalsByOpponent: [String: Int] = [:]

        for match in orderedMatches {
            let opponent = match.teamA == selfCode ? match.teamB : match.teamA
            pairTotalsByOpponent[opponent, default: 0] += 1
            if !seen.contains(opponent) {
                seen.insert(opponent)
                orderedCodes.append(opponent)
            }
        }

        let maxRoundCount = max(1, pairTotalsByOpponent.values.max() ?? 1)

        return orderedCodes.flatMap { code -> [ReportColumn] in
            let roundCount: Int
            if code == selfCode {
                roundCount = maxRoundCount
            } else {
                roundCount = max(1, pairTotalsByOpponent[code] ?? 1)
            }

            return (1...roundCount).map { round in
                let needsRoundLabel = roundCount > 1
                return ReportColumn(
                    id: "\(code)-R\(round)",
                    code: code,
                    round: round,
                    label: needsRoundLabel ? "\(code) (R\(round))" : code
                )
            }
        }
    }

    private static func appendLeaderboard(map: inout [String: LeaderboardEntry], team: String, points: Int) {
        let key = sanitizeTeamCode(team, fallback: team)
        if var existing = map[key] {
            existing.points += points
            existing.matches += 1
            map[key] = existing
        } else {
            map[key] = LeaderboardEntry(team: key, points: points, matches: 1)
        }
    }

    private static func resolveViewerProfile(current: CurrentMatchInput, selfCode: String, matches: [MatchRecord]) -> PlayerSnapshot {
        var name = sanitizeProfileText(current.viewerName)
        var studentId = sanitizeProfileText(current.viewerStudentId)

        if name.isEmpty || studentId.isEmpty {
            for match in matches {
                if match.teamA == selfCode {
                    if name.isEmpty { name = sanitizeProfileText(match.memberA.name) }
                    if studentId.isEmpty { studentId = sanitizeProfileText(match.memberA.studentId) }
                } else if match.teamB == selfCode {
                    if name.isEmpty { name = sanitizeProfileText(match.memberB.name) }
                    if studentId.isEmpty { studentId = sanitizeProfileText(match.memberB.studentId) }
                }
                if !name.isEmpty && !studentId.isEmpty {
                    break
                }
            }
        }

        return PlayerSnapshot(name: name, studentId: studentId, code: selfCode)
    }
}

enum ScoreboardReportExporter {
    static func buildHTML(report: ReportData) -> String {
        let orderedCodes = report.codes
        let layout = layoutMetrics(columnCount: report.columns.count, rowCount: orderedCodes.count)
        let columnGroup = """
              <colgroup>
                <col class="row-code-col">
                \(String(repeating: "<col class=\"match-col\">\n                ", count: report.columns.count))\(String(repeating: "<col class=\"summary-col\">\n                ", count: 4))
              </colgroup>
        """
        let headerCodes = report.columns.map { "<th class='code-head'>\(escapeHTML($0.label))</th>" }.joined()
        let totalColumns = 1 + report.columns.count + 4
        let spans = splitIntoThree(totalColumns)
        let rows = orderedCodes.enumerated().map { index, rowCode in
            let cells = report.columns.map { column -> String in
                if rowCode == column.code {
                    return "<td class='matrix-cell center'>—</td>"
                }
                guard let match = report.matchForCell(rowCode: rowCode, column: column) else {
                    return "<td class='matrix-cell'></td>"
                }
                return "<td class='matrix-cell'>\(report.cellHTML(rowCode: rowCode, match: match))</td>"
            }.joined()

            if index == 0 {
                return """
                <tr class="data-row">
                  <td class='row-code'>\(escapeHTML(rowCode))</td>
                  \(cells)
                  <td class='total-cell center'>\(report.totalPoints)</td>
                  <td class='editable'></td>
                  <td class='editable'></td>
                  <td class='editable'></td>
                </tr>
                """
            }

            return """
            <tr class="data-row">
              <td class='row-code'>\(escapeHTML(rowCode))</td>
              \(cells)
              <td class='slash'></td>
              <td class='slash'></td>
              <td class='slash'></td>
              <td class='slash'></td>
            </tr>
            """
        }.joined()

        return """
        <!DOCTYPE html>
        <html lang="zh-CN">
        <head>
          <meta charset="UTF-8">
          <meta name="viewport" content="width=device-width, initial-scale=1.0">
          <title>\(escapeHTML(report.title))</title>
          <style>
            :root {
              --row-code-width: \(cssNumber(layout.rowCodeWidthMM))mm;
              --cell-width: \(cssNumber(layout.cellWidthMM))mm;
              --title-height: \(cssNumber(layout.titleHeightMM))mm;
              --meta-height: \(cssNumber(layout.metaHeightMM))mm;
              --header-height: \(cssNumber(layout.headerHeightMM))mm;
              --body-row-height: \(cssNumber(layout.bodyRowHeightMM))mm;
              --base-font-size: \(cssNumber(layout.baseFontPX))px;
              --title-font-size: \(cssNumber(layout.titleFontPX))px;
              --meta-font-size: \(cssNumber(layout.metaFontPX))px;
              --header-font-size: \(cssNumber(layout.headerFontPX))px;
              --main-score-size: \(cssNumber(layout.mainScoreFontPX))px;
              --sub-score-size: \(cssNumber(layout.subScoreFontPX))px;
              --cell-padding-y: \(cssNumber(layout.cellPaddingYPX))px;
              --cell-padding-x: \(cssNumber(layout.cellPaddingXPX))px;
              --match-gap: \(cssNumber(layout.matchGapPX))px;
            }
            * { box-sizing: border-box; }
            html {
              width: 297mm;
              height: 210mm;
              margin: 0;
              overflow: hidden;
            }
            body {
              width: 297mm;
              height: 210mm;
              margin: 0;
              padding: 3mm;
              font-family: "Segoe UI", "Microsoft YaHei", "PingFang SC", "Helvetica Neue", Arial, sans-serif;
              background: #ffffff;
              color: #1d1d1d;
              overflow: hidden;
            }
            body, .report-shell {
              width: 100%;
              height: 100%;
            }
            .report-shell {
              overflow: hidden;
              background: #ffffff;
            }
            .report-table {
              width: 100%;
              height: 100%;
              border-collapse: collapse;
              table-layout: fixed;
              background: #ffffff;
              page-break-inside: avoid;
            }
            .row-code-col { width: var(--row-code-width); }
            .match-col,
            .summary-col { width: var(--cell-width); }
            .report-table,
            .report-table caption,
            .report-table thead,
            .report-table tbody,
            .report-table tr,
            .report-table th,
            .report-table td {
              font-family: "Segoe UI", "Microsoft YaHei", "PingFang SC", "Helvetica Neue", Arial, sans-serif !important;
            }
            .report-table th,
            .report-table td {
              border: 1px solid #111;
              padding: var(--cell-padding-y) var(--cell-padding-x);
              text-align: center;
              vertical-align: middle;
              font-size: var(--base-font-size);
              line-height: 1.3;
              overflow: hidden;
            }
            .report-table th {
              background: #f7fbf5;
              font-weight: 700;
            }
            .report-table .title-row th {
              text-align: center;
              height: var(--title-height);
              font-size: var(--title-font-size);
              background: #ffffff;
            }
            .report-table .meta-row th {
              height: var(--meta-height);
              background: #ffffff;
              font-size: var(--meta-font-size);
              padding: var(--cell-padding-y) var(--cell-padding-x);
              text-align: left;
            }
            .report-table .header-row th {
              height: var(--header-height);
              font-size: var(--header-font-size);
            }
            .report-table .code-head {
              text-align: center;
              white-space: normal;
            }
            .report-table .row-code {
              font-weight: 700;
              text-align: center;
              background: #f7fbf5;
            }
            .report-table .data-row {
              height: var(--body-row-height);
            }
            .report-table .matrix-cell {
              height: var(--body-row-height);
              white-space: normal;
              font-size: var(--sub-score-size);
              line-height: 1.3;
              word-break: break-word;
              overflow-wrap: anywhere;
              line-break: anywhere;
              text-align: center;
              vertical-align: middle;
              padding: var(--cell-padding-y) var(--cell-padding-x);
            }
            .report-table .match-block {
              display: flex;
              height: 100%;
              flex-direction: column;
              align-items: center;
              justify-content: center;
              gap: var(--match-gap);
            }
            .report-table .match-block .main-score {
              font-size: var(--main-score-size);
              font-weight: 800;
              line-height: 1.15;
            }
            .report-table .match-block .sub-score {
              font-size: var(--sub-score-size);
              line-height: 1.2;
            }
            .report-table .total-cell {
              font-weight: 700;
              text-align: center;
            }
            .report-table .editable {
              height: var(--body-row-height);
              background: #ffffff;
            }
            .report-table .slash {
              height: var(--body-row-height);
              background-image: linear-gradient(to top right, transparent 48.8%, #9b9b9b 49.4%, #9b9b9b 50.6%, transparent 51.2%);
            }
            .report-table .center { text-align: center; }
            @page { size: A4 landscape; margin: 0; }
          </style>
        </head>
        <body>
          <div class="report-shell">
            <table class="report-table">
              \(columnGroup)
              <tbody>
                <tr class="title-row"><th colspan="\(totalColumns)">\(escapeHTML(report.title))</th></tr>
                <tr class="meta-row">
                  <th colspan="\(spans.0)">姓名：\(escapeHTML(report.viewer.name))</th>
                  <th colspan="\(spans.1)">学号：\(escapeHTML(report.viewer.studentId))</th>
                  <th colspan="\(spans.2)">代码：\(escapeHTML(report.viewer.code))</th>
                </tr>
                <tr class="header-row">
                  <th class="center"></th>
                  \(headerCodes)
                  <th class="center">总分</th>
                  <th class="center">名次</th>
                  <th class="center">成绩</th>
                  <th class="center">备注</th>
                </tr>
                \(rows)
              </tbody>
            </table>
          </div>
        </body>
        </html>
        """
    }

    private struct ReportLayoutMetrics {
        var rowCodeWidthMM: CGFloat
        var cellWidthMM: CGFloat
        var titleHeightMM: CGFloat
        var metaHeightMM: CGFloat
        var headerHeightMM: CGFloat
        var bodyRowHeightMM: CGFloat
        var baseFontPX: CGFloat
        var titleFontPX: CGFloat
        var metaFontPX: CGFloat
        var headerFontPX: CGFloat
        var mainScoreFontPX: CGFloat
        var subScoreFontPX: CGFloat
        var cellPaddingYPX: CGFloat
        var cellPaddingXPX: CGFloat
        var matchGapPX: CGFloat
    }

    private static func layoutMetrics(columnCount: Int, rowCount: Int) -> ReportLayoutMetrics {
        let safeColumnCount = max(1, columnCount)
        let safeRowCount = max(1, rowCount)
        let availableWidthMM: CGFloat = 297 - 6
        let availableHeightMM: CGFloat = 210 - 6
        let flexibleColumnCount = CGFloat(safeColumnCount + 4)

        let horizontalPressure = max(0, (CGFloat(safeColumnCount + 4) - 11) / 14)
        let verticalPressure = max(0, (CGFloat(safeRowCount) - 5) / 10)
        let compactness = min(1, max(horizontalPressure, verticalPressure))

        let rowCodeWidthMM = clamp(availableWidthMM * 0.08, min: 14, max: 24)
        let cellWidthMM = max(3.5, (availableWidthMM - rowCodeWidthMM) / flexibleColumnCount)
        let titleHeightMM = interpolate(from: 13, to: 8.5, progress: compactness)
        let metaHeightMM = interpolate(from: 12, to: 7.5, progress: compactness)
        let headerHeightMM = interpolate(from: 11, to: 7, progress: compactness)
        let bodyRowHeightMM = max(2.5, (availableHeightMM - titleHeightMM - metaHeightMM - headerHeightMM) / CGFloat(safeRowCount))

        let widthFactor = cellWidthMM / 24
        let heightFactor = bodyRowHeightMM / 33.5
        let fontFactor = clamp(min(widthFactor, heightFactor), min: 0.32, max: 1)
        let relaxedFactor = clamp(fontFactor, min: 0.68, max: 1)

        return ReportLayoutMetrics(
            rowCodeWidthMM: rowCodeWidthMM,
            cellWidthMM: cellWidthMM,
            titleHeightMM: titleHeightMM,
            metaHeightMM: metaHeightMM,
            headerHeightMM: headerHeightMM,
            bodyRowHeightMM: bodyRowHeightMM,
            baseFontPX: 13 * fontFactor,
            titleFontPX: 18 * relaxedFactor,
            metaFontPX: 13 * relaxedFactor,
            headerFontPX: 13 * fontFactor,
            mainScoreFontPX: 22 * fontFactor,
            subScoreFontPX: 11 * fontFactor,
            cellPaddingYPX: 4 * fontFactor,
            cellPaddingXPX: 6 * fontFactor,
            matchGapPX: 4 * fontFactor
        )
    }

    private static func interpolate(from start: CGFloat, to end: CGFloat, progress: CGFloat) -> CGFloat {
        start + (end - start) * clamp(progress, min: 0, max: 1)
    }

    private static func clamp(_ value: CGFloat, min lower: CGFloat, max upper: CGFloat) -> CGFloat {
        Swift.max(lower, Swift.min(value, upper))
    }

    private static func cssNumber(_ value: CGFloat) -> String {
        String(format: "%.3f", value)
    }

    static func makePDFData(from html: String) throws -> Data {
        let formatter = UIMarkupTextPrintFormatter(markupText: html)
        formatter.perPageContentInsets = .zero
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(formatter, startingAtPageAt: 0)

        let pageRect = CGRect(x: 0, y: 0, width: 841.89, height: 595.28)
        let printableRect = pageRect
        renderer.setValue(pageRect, forKey: "paperRect")
        renderer.setValue(printableRect, forKey: "printableRect")

        let data = NSMutableData()
        UIGraphicsBeginPDFContextToData(data, pageRect, nil)
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: renderer.numberOfPages))

        for pageIndex in 0..<renderer.numberOfPages {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: pageIndex, in: UIGraphicsGetPDFContextBounds())
        }

        UIGraphicsEndPDFContext()
        return data as Data
    }
}

enum ShareFileFactory {
    static func writeTemporaryFile(data: Data, fileName: String) throws -> ShareSheetItem {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("BadmintonPixelExports", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("\(UUID().uuidString)-\(fileName)")
        try data.write(to: url, options: .atomic)
        return ShareSheetItem(url: url)
    }
}

private extension JSONDecoder {
    static var compatible: JSONDecoder {
        let decoder = JSONDecoder()
        return decoder
    }
}

private extension JSONEncoder {
    static var prettyPrinted: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }
}

private let iso8601Formatter: ISO8601DateFormatter = {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter
}()

private func decodeDate(_ value: String) -> Date? {
    if let date = iso8601Formatter.date(from: value) {
        return date
    }

    let fallback = ISO8601DateFormatter()
    fallback.formatOptions = [.withInternetDateTime]
    return fallback.date(from: value)
}

private func inferredWins(from sets: [RecordedSet]) -> (Int, Int) {
    var a = 0
    var b = 0
    for set in sets {
        if set.a > set.b {
            a += 1
        } else if set.b > set.a {
            b += 1
        }
    }
    return (a, b)
}

private func validateSetScore(a: Int, b: Int, pointTarget: Int) -> String? {
    let safeTarget = sanitizePointTarget(pointTarget)
    let upperBound = safeTarget == 21 ? 30 : max(30, safeTarget + 20)

    if a < 0 || b < 0 || a > upperBound || b > upperBound {
        return "分数必须在 0-\(upperBound) 之间。"
    }
    if a == b {
        return "双方分数不能相同。"
    }

    let winner = max(a, b)
    let loser = min(a, b)
    let diff = winner - loser

    if winner < safeTarget {
        return "胜方得分至少为 \(safeTarget) 分。"
    }
    if safeTarget == 21 && winner == 30 {
        if loser != 29 {
            return "当一方得 30 分时，另一方必须是 29 分。"
        }
        return nil
    }
    if diff < 2 {
        return "胜方需至少领先 2 分。"
    }
    return nil
}

private func normalizedSetInputs(_ sets: [SetInput]) -> [SetInput] {
    Array((0..<3).map { index in
        if index < sets.count {
            return SetInput(a: sets[index].a, b: sets[index].b)
        }
        return SetInput()
    })
}

private func sanitizeSetInput(_ value: String) -> String {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty {
        return ""
    }
    guard let number = Int(trimmed) else {
        return ""
    }
    return String(max(0, min(99, number)))
}

private func sanitizePointTarget(_ value: Int) -> Int {
    min(max(value, 1), 99)
}

private func sanitizeProfileText(_ value: String) -> String {
    value
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        .prefix(30)
        .description
}

private func sanitizeTeamCode(_ value: String, fallback: String) -> String {
    let trimmed = value
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    let candidate = trimmed.isEmpty ? fallback : trimmed
    return String(candidate.prefix(30))
}

private func sanitizeFileName(_ value: String, fallback: String) -> String {
    let raw = value.isEmpty ? fallback : value
    let invalid = CharacterSet(charactersIn: "\\/:*?\"<>|")
    let cleaned = raw.components(separatedBy: invalid).joined(separator: "_")
    return String(cleaned.prefix(40))
}

private func backupFileSize(for url: URL) throws -> Int {
    let values = try url.resourceValues(forKeys: [.fileSizeKey])
    if let fileSize = values.fileSize {
        return fileSize
    }

    let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
    return Int(attributes[.size] as? UInt64 ?? 0)
}

private func formatByteCount(_ bytes: Int) -> String {
    ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
}

private func fileTimestamp(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyyMMdd-HHmmss"
    return formatter.string(from: date)
}

private func shortDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "MM-dd"
    return formatter.string(from: date)
}

private func displayDate(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter.string(from: date)
}

private func formatSigned(_ value: Int) -> String {
    value > 0 ? "+\(value)" : "\(value)"
}

private func escapeHTML(_ value: String) -> String {
    value
        .replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
        .replacingOccurrences(of: "'", with: "&#039;")
}

private func splitIntoThree(_ total: Int) -> (Int, Int, Int) {
    let a = total / 3
    let b = total / 3
    let c = total - a - b
    return (a, b, c)
}
