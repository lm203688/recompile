import Foundation

@MainActor
final class RecompileGame: ObservableObject {

    // MARK: State

    @Published private(set) var board: [Piece?]
    @Published private(set) var cratesLeft: Int
    @Published private(set) var ink: Int
    @Published private(set) var pollution: Int
    @Published private(set) var archivedPages: Int
    @Published private(set) var lostSheets: Int
    @Published private(set) var phase: RunPhase
    @Published private(set) var logLine: String
    @Published private(set) var lastChapter: Int?

    let seedKey: String
    let isDaily: Bool
    private var rng: RecompileRandom

    // MARK: Init

    init(seedKey: String, isDaily: Bool = false) {
        self.seedKey = seedKey
        self.isDaily = isDaily
        self.rng = RecompileRandom(seed: RecompileGame.seed(from: seedKey))
        self.board = Array(repeating: nil, count: RecompileRules.cells)
        self.cratesLeft = RecompileRules.crates
        self.ink = 0
        self.pollution = 0
        self.archivedPages = 0
        self.lostSheets = 0
        self.phase = .bench
        self.logLine = "BENCH OPEN · \(RecompileRules.crates) CRATES SEALED"
        self.lastChapter = nil
    }

    init(fixtureKey: String, board: [Piece?], crates: Int, ink: Int,
                 pollution: Int, archived: Int, lost: Int, phase: RunPhase,
                 logLine: String, chapter: Int?) {
        self.seedKey = fixtureKey
        self.isDaily = false
        self.rng = RecompileRandom(seed: RecompileGame.seed(from: fixtureKey))
        self.board = board
        self.cratesLeft = crates
        self.ink = ink
        self.pollution = pollution
        self.archivedPages = archived
        self.lostSheets = lost
        self.phase = phase
        self.logLine = logLine
        self.lastChapter = chapter
    }

    static func seed(from key: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }

    static func todayKey() -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    // MARK: Derived

    var chaptersRead: Int {
        min(RecompileRules.chapters, archivedPages / RecompileRules.pagesPerChapter)
    }

    var chapterTarget: Int { RecompileRules.chapters * RecompileRules.pagesPerChapter }

    var emptyCells: Int { board.filter { $0 == nil }.count }

    var pageCount: Int { board.filter { $0?.isPage == true }.count }

    var shardCount: Int { board.filter { ($0?.isPage ?? false) == false && $0 != nil }.count }

    var runEnded: Bool { phase == .report }

    var score: Int {
        archivedPages * RecompileRules.archiveScore
            + chaptersRead * RecompileRules.chapterScore
            + ink * RecompileRules.inkScore
            - pollution * RecompileRules.pollutionPenalty
    }

    var verdict: Verdict {
        if archivedPages >= chapterTarget { return .recompiled }
        if archivedPages * 2 >= chapterTarget { return .partial }
        return .scattered
    }

    var canDrop: Bool { cratesLeft > 0 && phase == .bench }

    var anyKnitAvailable: Bool {
        for a in 0..<RecompileRules.cells {
            guard let pa = board[a], !pa.isPage else { continue }
            for b in neighbours(of: a) where board[b] == pa {
                return true
            }
        }
        return false
    }

    func neighbours(of index: Int) -> [Int] {
        let r = Board.row(index)
        let c = Board.col(index)
        var out: [Int] = []
        if r > 0 { out.append(index - RecompileRules.columns) }
        if r < RecompileRules.rows - 1 { out.append(index + RecompileRules.columns) }
        if c > 0 { out.append(index - 1) }
        if c < RecompileRules.columns - 1 { out.append(index + 1) }
        return out
    }

    // MARK: Knit

    func canKnit(_ a: Int, _ b: Int) -> Bool {
        guard phase == .bench,
              Board.areNeighbours(a, b),
              let pa = board[a], let pb = board[b] else { return false }
        return pa == pb && !pa.isPage
    }

    /// Knits `a` into `b`. The receiving cell keeps its position.
    @discardableResult
    func knit(_ a: Int, _ b: Int) -> Bool {
        guard canKnit(a, b), let piece = board[a], let next = piece.next else { return false }
        board[a] = nil
        board[b] = next
        ink += next.knitInk
        if next.isPage {
            logLine = "A WHOLE PAGE · FILING OR BURNING IS A CHOICE"
        } else {
            logLine = "\(piece.name) + \(piece.name) → \(next.name) · INK +\(next.knitInk)"
        }
        settleIfNeeded()
        return true
    }

    // MARK: Ink

    func clearCost(at index: Int) -> Int? {
        guard phase == .bench, let piece = board[index] else { return nil }
        return piece.isPage ? RecompileRules.clearPageCost : RecompileRules.clearCost
    }

    @discardableResult
    func clear(at index: Int) -> Bool {
        guard let cost = clearCost(at: index), ink >= cost else { return false }
        let piece = board[index] ?? .shard1
        board[index] = nil
        ink -= cost
        pollution += piece.isPage ? 4 : 1
        logLine = "\(piece.name) WIPED · INK −\(cost) · POLLUTION +\(piece.isPage ? 4 : 1)"
        settleIfNeeded()
        return true
    }

    // MARK: Pages

    @discardableResult
    func archive(at index: Int) -> Bool {
        guard phase == .bench, let piece = board[index], piece.isPage else { return false }
        board[index] = nil
        let before = chaptersRead
        archivedPages += 1
        let after = min(RecompileRules.chapters, archivedPages / RecompileRules.pagesPerChapter)
        if after > before {
            lastChapter = after
            logLine = "CHAPTER \(after) OPEN · \(Chapter.titles[after - 1])"
        } else {
            logLine = "PAGE FILED · \(archivedPages)/\(chapterTarget) IN THE MANUSCRIPT"
        }
        settleIfNeeded()
        return true
    }

    @discardableResult
    func burn(at index: Int) -> Bool {
        guard phase == .bench, let piece = board[index], piece.isPage else { return false }
        board[index] = nil
        ink += RecompileRules.burnInk
        pollution += RecompileRules.burnPollution
        logLine = "PAGE BURNED · INK +\(RecompileRules.burnInk) · POLLUTION +\(RecompileRules.burnPollution)"
        settleIfNeeded()
        return true
    }

    // MARK: Crates

    @discardableResult
    func dropCrate() -> Bool {
        guard canDrop else { return false }
        var fresh: [Piece] = []
        for _ in 0..<RecompileRules.piecesPerCrate { fresh.append(rng.cratePiece()) }

        var dropped = 0
        for piece in fresh {
            let empties = board.indices.filter { board[$0] == nil }
            guard let slot = rng.pick(empties) else { break }
            board[slot] = piece
            dropped += 1
        }
        cratesLeft -= 1
        let lost = fresh.count - dropped
        if lost > 0 {
            lostSheets += lost
            pollution += lost * RecompileRules.lostPollution
            logLine = "CRATE \(RecompileRules.crates - cratesLeft)/\(RecompileRules.crates) · \(dropped) DOWN · \(lost) LOST OUTSIDE"
        } else {
            logLine = "CRATE \(RecompileRules.crates - cratesLeft)/\(RecompileRules.crates) DOWN · \(dropped) SHEETS ON THE BENCH"
        }
        settleIfNeeded()
        return true
    }

    // MARK: End of run

    func endRun() {
        guard phase == .bench else { return }
        phase = .report
        logLine = "BENCH CLOSED · \(archivedPages)/\(chapterTarget) PAGES IN · SCORE \(score)"
    }

    func dismissReport() {
        guard phase == .report else { return }
        phase = .bench
    }

    private func settleIfNeeded() {
        guard phase == .bench else { return }
        if archivedPages >= chapterTarget {
            phase = .report
            logLine = "MANUSCRIPT COMPLETE · \(chapterTarget)/\(chapterTarget) PAGES IN"
        } else if cratesLeft == 0 && !anyKnitAvailable {
            phase = .report
            logLine = "NO CRATES, NO PAIRS LEFT · BENCH CLOSED"
        }
    }

    // MARK: Fixtures (screenshots)

    static func previewBench() -> RecompileGame {
        var b: [Piece?] = [
            .shard1, .shard1, .shard2, nil, .shard3,
            .shard2, nil, .shard1, .shard1, nil,
            .shard1, .shard2, nil, .shard2, .shard1,
            .shard3, nil, .shard1, nil, .shard2,
            .shard2, .shard1, .shard1, .shard2, nil,
        ]
        b[7] = .shard1
        return RecompileGame(fixtureKey: "PREVIEW-BENCH-0912", board: b, crates: 9,
                             ink: 6, pollution: 4, archived: 3, lost: 1, phase: .bench,
                             logLine: "SHARD II + SHARD II → SHARD III · INK +2", chapter: 1)
    }

    static func previewPage() -> RecompileGame {
        var b: [Piece?] = [
            .page, .shard2, .shard1, nil, .shard3,
            .shard1, .shard3, .shard3, nil, .shard1,
            .shard2, nil, .page, .shard1, .shard2,
            .shard1, .shard2, .shard1, .shard2, nil,
            nil, .shard1, .shard2, .page, .shard1,
        ]
        b[4] = nil
        return RecompileGame(fixtureKey: "PREVIEW-PAGE-0913", board: b, crates: 6,
                             ink: 9, pollution: 11, archived: 5, lost: 0, phase: .bench,
                             logLine: "A WHOLE PAGE · FILING OR BURNING IS A CHOICE", chapter: 2)
    }

    static func previewChapter() -> RecompileGame {
        var b: [Piece?] = Array(repeating: nil, count: RecompileRules.cells)
        b[0] = .shard1; b[1] = .shard1; b[5] = .shard2; b[6] = .shard2
        b[12] = .shard3; b[13] = .shard3; b[20] = .shard1; b[21] = .page
        return RecompileGame(fixtureKey: "PREVIEW-CHAPTER-0914", board: b, crates: 3,
                             ink: 12, pollution: 6, archived: 6, lost: 2, phase: .bench,
                             logLine: "CHAPTER 4 OPEN · HANDWRITING ON THE BACK", chapter: 4)
    }

    static func previewReport() -> RecompileGame {
        var b: [Piece?] = Array(repeating: nil, count: RecompileRules.cells)
        b[6] = .shard2; b[7] = .shard2; b[11] = .shard1; b[18] = .shard1
        return RecompileGame(fixtureKey: "PREVIEW-REPORT-0915", board: b, crates: 0,
                             ink: 14, pollution: 9, archived: 10, lost: 3, phase: .report,
                             logLine: "MANUSCRIPT COMPLETE · 10/10 PAGES IN", chapter: 5)
    }

    static func previewScattered() -> RecompileGame {
        var b: [Piece?] = Array(repeating: nil, count: RecompileRules.cells)
        b[2] = .shard1; b[8] = .shard2; b[13] = .shard3; b[19] = .page
        b[16] = .shard1; b[17] = .shard2; b[22] = .shard2
        return RecompileGame(fixtureKey: "PREVIEW-SCATTER-0916", board: b, crates: 0,
                             ink: 3, pollution: 34, archived: 3, lost: 7, phase: .report,
                             logLine: "NO CRATES, NO PAIRS LEFT · BENCH CLOSED", chapter: 1)
    }
}
