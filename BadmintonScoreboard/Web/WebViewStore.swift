import Foundation
import SwiftUI
import UIKit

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
    var viewerCode: String = "2-1"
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
            decodedViewerCode ?? decodedTeamA ?? decodedMemberACode ?? "2-1",
            fallback: "2-1"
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
        sanitizeTeamCode(viewerCode, fallback: "2-1")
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
        self.teamA = sanitizeTeamCode(teamA, fallback: "2-1")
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
            decodedTeamA ?? decodedMemberACode ?? "2-1",
            fallback: "2-1"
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
    var matches: [MatchRecord]
    var totalPoints: Int
    var matchesCount: Int
    var opponentsCount: Int

    func matchesBetween(_ left: String, _ right: String) -> [MatchRecord] {
        matches
            .filter {
                ($0.teamA == left && $0.teamB == right) || ($0.teamA == right && $0.teamB == left)
            }
            .sorted { lhs, rhs in
                if lhs.timestamp == rhs.timestamp {
                    return lhs.id < rhs.id
                }
                return lhs.timestamp < rhs.timestamp
            }
    }

    func matrixCellText(rowCode: String, colCode: String) -> String {
        let pair = matchesBetween(rowCode, colCode)
        if pair.isEmpty {
            return ""
        }

        let withDate = pair.count > 1
        return pair
            .map { formatMatch($0, rowCode: rowCode, withDate: withDate) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private func formatMatch(_ match: MatchRecord, rowCode: String, withDate: Bool) -> String {
        let rowIsA = rowCode == match.teamA
        let rowIsB = rowCode == match.teamB
        if !(rowIsA || rowIsB) {
            return ""
        }

        let prefix = withDate ? "[\(shortDate(match.timestamp))] " : ""
        if match.absence != .none {
            let winnerCode = match.winner == .a ? match.teamA : match.teamB
            return "\(prefix)缺席判定｜\(winnerCode)胜"
        }

        let rowWins = rowIsA ? match.winsA : match.winsB
        let colWins = rowIsA ? match.winsB : match.winsA
        let setText = match.sets
            .map { rowIsA ? "\($0.a):\($0.b)" : "\($0.b):\($0.a)" }
            .joined(separator: ",")
        return "\(prefix)\(rowWins):\(colWins)｜\(setText)"
    }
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
        didSet { schedulePersistIfNeeded() }
    }
    @Published var history: [MatchRecord] = [] {
        didSet { schedulePersistIfNeeded() }
    }
    @Published var notice: Notice?
    @Published var shareSheetItem: ShareSheetItem?
    @Published var isImportingBackup = false
    @Published var isShowingClearHistoryConfirmation = false
    @Published var statusMessage = StatusMessage()

    private let storageKey = "badminton-integrated-scoreboard-v1"
    private let persistDebounceInterval: TimeInterval = 0.28
    private var isRestoring = false
    private var pendingPersistWorkItem: DispatchWorkItem?
    private var pendingStatusClearWorkItem: DispatchWorkItem?

    init() {
        restore()
    }

    var evaluation: MatchEvaluation {
        ScoreboardEngine.evaluate(current)
    }

    var leaderboard: [LeaderboardEntry] {
        ScoreboardEngine.leaderboard(from: history)
    }

    var recordedMatchesCount: Int {
        history.count
    }

    var uniqueOpponentsCount: Int {
        Set(history.flatMap { [$0.teamA, $0.teamB] }.filter { $0 != current.sanitizedViewerCode }).count
    }

    var totalPoints: Int {
        history.reduce(0) { partialResult, record in
            if record.teamA == current.sanitizedViewerCode {
                return partialResult + record.pointsA
            }
            if record.teamB == current.sanitizedViewerCode {
                return partialResult + record.pointsB
            }
            return partialResult
        }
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
                let fileName = "循环赛总表-\(sanitizeFileName(report.viewer.code, fallback: "report"))-\(fileTimestamp(Date())).pdf"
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
        ScoreboardEngine.makeReport(current: current, history: history)
    }

    private func importBackup(from url: URL) {
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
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
        isRestoring = true
        current = state.current
        history = state.history
        isRestoring = false
        persistImmediatelyIfNeeded()
    }

    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return
        }

        if let state = try? JSONDecoder.compatible.decode(PersistedState.self, from: data) {
            apply(state: state)
        }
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

        var opponentCodes: [String] = []
        var seen = Set<String>()
        var totalPoints = 0
        for match in involved {
            let opponent = match.teamA == selfCode ? match.teamB : match.teamA
            if !seen.contains(opponent) {
                seen.insert(opponent)
                opponentCodes.append(opponent)
            }
            totalPoints += match.teamA == selfCode ? match.pointsA : match.pointsB
        }

        let viewer = resolveViewerProfile(current: current, selfCode: selfCode, matches: involved)
        return .success(
            ReportData(
                title: "2024级羽毛球团体循环赛表格",
                viewer: viewer,
                codes: [selfCode] + opponentCodes,
                matches: involved,
                totalPoints: totalPoints,
                matchesCount: involved.count,
                opponentsCount: opponentCodes.count
            )
        )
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
        let headerCodes = report.codes.map { "<th class='code-head'>\(escapeHTML($0))</th>" }.joined()
        let totalColumns = 1 + report.codes.count + 4
        let spans = splitIntoThree(totalColumns)

        let rows = report.codes.enumerated().map { index, rowCode in
            let cells = report.codes.map { colCode -> String in
                if rowCode == colCode {
                    return "<td class='matrix-cell center'>—</td>"
                }
                return "<td class='matrix-cell'>\(escapeHTML(report.matrixCellText(rowCode: rowCode, colCode: colCode)).replacingOccurrences(of: "\n", with: "<br>"))</td>"
            }.joined()

            if index == 0 {
                return """
                <tr>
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
            <tr>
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
            * { box-sizing: border-box; }
            body {
              margin: 0;
              padding: 12px;
              font-family: "Segoe UI", "Microsoft YaHei", "PingFang SC", "Helvetica Neue", Arial, sans-serif;
              background: #ffffff;
              color: #1d1d1d;
            }
            .report-shell {
              width: 100%;
              min-width: 980px;
              overflow: auto;
              background: #ffffff;
            }
            .report-table {
              width: 100%;
              border-collapse: collapse;
              table-layout: fixed;
              background: #ffffff;
            }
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
              padding: 6px 8px;
              text-align: left;
              vertical-align: middle;
              font-size: 14px;
              overflow: hidden;
            }
            .report-table th {
              background: #f7fbf5;
              font-weight: 700;
            }
            .report-table .title-row th {
              text-align: center;
              font-size: 22px;
              background: #ffffff;
            }
            .report-table .meta-row th {
              background: #ffffff;
              font-size: 16px;
            }
            .report-table .code-head {
              text-align: center;
            }
            .report-table .row-code {
              font-weight: 700;
              text-align: center;
              background: #f7fbf5;
            }
            .report-table .matrix-cell {
              min-height: 44px;
              white-space: pre-line;
              font-size: 13px;
              line-height: 1.35;
              word-break: break-word;
              overflow-wrap: anywhere;
              line-break: anywhere;
            }
            .report-table .total-cell {
              font-weight: 700;
              text-align: center;
            }
            .report-table .editable {
              min-height: 32px;
              background: #ffffff;
            }
            .report-table .slash {
              background-image: linear-gradient(to top right, transparent 49%, #1e1e1e 50%, transparent 51%);
            }
            .report-table .center { text-align: center; }
            @page { size: A4 landscape; margin: 8mm; }
          </style>
        </head>
        <body>
          <div class="report-shell">
            <table class="report-table">
              <tbody>
                <tr class="title-row"><th colspan="\(totalColumns)">\(escapeHTML(report.title))</th></tr>
                <tr class="meta-row">
                  <th colspan="\(spans.0)">姓名：\(escapeHTML(report.viewer.name))</th>
                  <th colspan="\(spans.1)">学号：\(escapeHTML(report.viewer.studentId))</th>
                  <th colspan="\(spans.2)">代码：\(escapeHTML(report.viewer.code))</th>
                </tr>
                <tr>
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

    static func makePDFData(from html: String) throws -> Data {
        let formatter = UIMarkupTextPrintFormatter(markupText: html)
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(formatter, startingAtPageAt: 0)

        let pageRect = CGRect(x: 0, y: 0, width: 841.8, height: 595.2)
        let printableRect = pageRect.insetBy(dx: 20, dy: 20)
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
