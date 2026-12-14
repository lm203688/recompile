import Foundation

// MARK: - Rules
//
// A page is torn into shards. Two shards of the same weight, side by side,
// knit back into one shard of the next weight. Three levels of knitting give a
// whole page. A page can be filed into the manuscript or burned for ink.

enum RecompileRules {
    static let columns = 5
    static let rows = 5
    static let cells = columns * rows
    static let crates = 14
    static let piecesPerCrate = 4
    static let pagesPerChapter = 2
    static let chapters = 5
    static let clearCost = 1
    static let clearPageCost = 2
    static let burnInk = 4
    static let burnPollution = 5
    static let lostPollution = 3
    static let archiveScore = 12
    static let chapterScore = 10
    static let inkScore = 2
    static let pollutionPenalty = 2
}

// MARK: - Piece

enum Piece: Int, Equatable, Comparable, CaseIterable {
    case shard1 = 1
    case shard2 = 2
    case shard3 = 3
    case page = 4

    static func < (a: Piece, b: Piece) -> Bool { a.rawValue < b.rawValue }

    var isPage: Bool { self == .page }

    var glyph: String {
        switch self {
        case .shard1: return "▙"
        case .shard2: return "▚"
        case .shard3: return "▛"
        case .page: return "▤"
        }
    }

    var name: String {
        switch self {
        case .shard1: return "SHARD I"
        case .shard2: return "SHARD II"
        case .shard3: return "SHARD III"
        case .page: return "WHOLE PAGE"
        }
    }

    /// Ink earned by knitting this level together.
    var knitInk: Int { rawValue - 1 }

    /// A page is worth the whole stack of shards that went into it.
    var shardCost: Int { 1 << (rawValue - 1) }

    var next: Piece? {
        switch self {
        case .shard1: return .shard2
        case .shard2: return .shard3
        case .shard3: return .page
        case .page: return nil
        }
    }
}

// MARK: - Phase & verdict

enum RunPhase: Equatable {
    case bench
    case report
}

enum Verdict: String, Equatable {
    case recompiled
    case partial
    case scattered

    var title: String {
        switch self {
        case .recompiled: return "MANUSCRIPT RECOMPILED"
        case .partial: return "PARTIAL RECOVERY"
        case .scattered: return "SCATTERED SHEETS"
        }
    }

    var line: String {
        switch self {
        case .recompiled: return "Five chapters read end to end. The line someone erased is back where it was."
        case .partial: return "Enough pages to know what happened. Not enough to prove it to anyone."
        case .scattered: return "Loose sheets, no spine. The archive keeps what you could not finish."
        }
    }
}

// MARK: - Chapters
//
// Each two filed pages open one chapter. The story is told by the manuscript,
// not by a narrator: you only read what the pages themselves say.

enum Chapter {
    static let titles: [String] = [
        "THE FIRST TEAR",
        "SOMEONE USED A RULER",
        "THE LINE THAT MOVED",
        "HANDWRITING ON THE BACK",
        "WHAT WAS LEFT OUT",
    ]

    static let bodies: [String] = [
        "Page one and page two do not meet. The paper was cut, not torn — the edge is straight, and no one tearing a page by hand gets a straight edge.",
        "A second hand corrected the measurements in the margin. Same ink, different pressure. Whoever did it had access to the instrument and knew how to hold a pen.",
        "The erased line was not an error. It was the only line that matched the room as it actually was. Everything left standing in its place is consistent, and wrong.",
        "On the reverse: a list of dates in a hand nobody has claimed. The last date is tomorrow's. The last line is your own name, already written before you arrived.",
        "The archive is not missing pages. It has the pages, and it has had them all along. They were compiled into a manuscript that says the room was never measured at all.",
    ]
}

// MARK: - Deterministic random

struct RecompileRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E3779B97F4A7C15
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func int(_ upper: Int) -> Int {
        guard upper > 0 else { return 0 }
        return Int(next() % UInt64(upper))
    }

    /// Crate mix: mostly single shards, some already paired, a few triples.
    mutating func cratePiece() -> Piece {
        let roll = int(100)
        if roll < 60 { return .shard1 }
        if roll < 90 { return .shard2 }
        return .shard3
    }

    mutating func pick(_ indexes: [Int]) -> Int? {
        guard !indexes.isEmpty else { return nil }
        return indexes[int(indexes.count)]
    }
}

// MARK: - Geometry

enum Board {
    static func row(_ i: Int) -> Int { i / RecompileRules.columns }
    static func col(_ i: Int) -> Int { i % RecompileRules.columns }

    static func areNeighbours(_ a: Int, _ b: Int) -> Bool {
        guard a != b, a >= 0, b >= 0,
              a < RecompileRules.cells, b < RecompileRules.cells else { return false }
        let dr = abs(row(a) - row(b))
        let dc = abs(col(a) - col(b))
        return dr + dc == 1
    }
}
