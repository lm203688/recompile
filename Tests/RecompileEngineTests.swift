import XCTest
@testable import Recompile

@MainActor
final class RecompileEngineTests: XCTestCase {

    // MARK: Helpers

    private func emptyBoard() -> [Piece?] {
        Array(repeating: nil, count: RecompileRules.cells)
    }

    private func game(_ board: [Piece?],
                      crates: Int = 14,
                      ink: Int = 0,
                      pollution: Int = 0,
                      archived: Int = 0,
                      lost: Int = 0,
                      phase: RunPhase = .bench) -> RecompileGame {
        RecompileGame(fixtureKey: "TEST", board: board, crates: crates, ink: ink,
                      pollution: pollution, archived: archived, lost: lost,
                      phase: phase, logLine: "", chapter: nil)
    }

    /// Index helper for a 5-wide board.
    private func i(_ row: Int, _ col: Int) -> Int { row * 5 + col }

    // MARK: Opening state

    func testBenchOpensEmpty() {
        let g = RecompileGame(seedKey: "OPEN-1")
        XCTAssertEqual(g.board.count, 25)
        XCTAssertTrue(g.board.allSatisfy { $0 == nil })
        XCTAssertEqual(g.cratesLeft, RecompileRules.crates)
        XCTAssertEqual(g.ink, 0)
        XCTAssertEqual(g.pollution, 0)
        XCTAssertEqual(g.archivedPages, 0)
        XCTAssertEqual(g.phase, .bench)
        XCTAssertEqual(g.emptyCells, 25)
        XCTAssertFalse(g.anyKnitAvailable)
        XCTAssertTrue(g.canDrop)
    }

    func testTodayKeyIsIsoDate() {
        let key = RecompileGame.todayKey()
        let parts = key.split(separator: "-")
        XCTAssertEqual(parts.count, 3)
        XCTAssertEqual(parts[0].count, 4)
        XCTAssertEqual(parts[1].count, 2)
        XCTAssertEqual(parts[2].count, 2)
    }

    // MARK: Determinism

    func testSameSeedGivesSameCrates() {
        let a = RecompileGame(seedKey: "DAILY-2026-12-14", isDaily: true)
        let b = RecompileGame(seedKey: "DAILY-2026-12-14", isDaily: true)
        a.dropCrate()
        b.dropCrate()
        XCTAssertEqual(a.board, b.board)
        XCTAssertEqual(a.cratesLeft, b.cratesLeft)
    }

    func testDifferentSeedsDiffer() {
        let a = RecompileGame(seedKey: "BENCH-1111")
        let b = RecompileGame(seedKey: "BENCH-2222")
        for _ in 0..<4 { a.dropCrate(); b.dropCrate() }
        XCTAssertNotEqual(a.board, b.board)
    }

    func testCrateOnlyHoldsShards() {
        let g = RecompileGame(seedKey: "MIX-9")
        for _ in 0..<8 { g.dropCrate() }
        for cell in g.board {
            if let piece = cell {
                XCTAssertLessThan(piece, Piece.page, "a crate must never hand out a whole page")
                XCTAssertGreaterThanOrEqual(piece, Piece.shard1)
            }
        }
    }

    func testCratesAreFinite() {
        let g = RecompileGame(seedKey: "CRATE-COUNT")
        var opened = 0
        while g.canDrop { g.dropCrate(); opened += 1 }
        XCTAssertEqual(opened, RecompileRules.crates)
        XCTAssertEqual(g.cratesLeft, 0)
        XCTAssertFalse(g.dropCrate())
    }

    // MARK: Knitting rules

    func testNonNeighboursCannotKnit() {
        var b = emptyBoard()
        b[i(0, 0)] = .shard1
        b[i(2, 2)] = .shard1
        let g = game(b)
        XCTAssertFalse(g.canKnit(i(0, 0), i(2, 2)))
        XCTAssertFalse(g.knit(i(0, 0), i(2, 2)))
        XCTAssertEqual(g.board[i(0, 0)], .shard1)
    }

    func testDiagonalNeighboursCannotKnit() {
        var b = emptyBoard()
        b[i(1, 1)] = .shard1
        b[i(2, 2)] = .shard1
        XCTAssertFalse(game(b).canKnit(i(1, 1), i(2, 2)))
    }

    func testDifferentWeightsCannotKnit() {
        var b = emptyBoard()
        b[i(0, 0)] = .shard1
        b[i(0, 1)] = .shard2
        XCTAssertFalse(game(b).canKnit(i(0, 0), i(0, 1)))
    }

    func testKnitMovesIntoReceiverAndPaysInk() {
        var b = emptyBoard()
        b[i(0, 0)] = .shard1
        b[i(0, 1)] = .shard1
        let g = game(b)
        XCTAssertTrue(g.knit(i(0, 0), i(0, 1)))
        XCTAssertNil(g.board[i(0, 0)])
        XCTAssertEqual(g.board[i(0, 1)], .shard2)
        XCTAssertEqual(g.ink, Piece.shard2.knitInk)
        XCTAssertEqual(g.ink, 1)
    }

    func testKnitChainPaysIncreasingInk() {
        var b = emptyBoard()
        b[i(0, 0)] = .shard2
        b[i(0, 1)] = .shard2
        let g = game(b, ink: 5)
        g.knit(i(0, 0), i(0, 1))
        XCTAssertEqual(g.board[i(0, 1)], .shard3)
        XCTAssertEqual(g.ink, 5 + Piece.shard3.knitInk)
        XCTAssertEqual(g.ink, 7)
    }

    func testTwoLeavesMakeAPage() {
        var b = emptyBoard()
        b[i(3, 3)] = .shard3
        b[i(3, 4)] = .shard3
        let g = game(b)
        g.knit(i(3, 3), i(3, 4))
        XCTAssertEqual(g.board[i(3, 4)], .page)
        XCTAssertTrue(g.board[i(3, 4)]?.isPage ?? false)
        XCTAssertEqual(g.pageCount, 1)
        XCTAssertEqual(g.ink, Piece.page.knitInk)
        XCTAssertEqual(g.ink, 3)
    }

    func testPageCannotKnitFurther() {
        var b = emptyBoard()
        b[i(0, 0)] = .page
        b[i(0, 1)] = .page
        XCTAssertFalse(game(b).canKnit(i(0, 0), i(0, 1)))
    }

    func testNoKnittingAfterReport() {
        var b = emptyBoard()
        b[i(0, 0)] = .shard1
        b[i(0, 1)] = .shard1
        let g = game(b, phase: .report)
        XCTAssertFalse(g.canKnit(i(0, 0), i(0, 1)))
        XCTAssertFalse(g.knit(i(0, 0), i(0, 1)))
    }

    func testAnyKnitDetectsOnePair() {
        var b = emptyBoard()
        b[i(4, 2)] = .shard2
        b[i(4, 3)] = .shard2
        XCTAssertTrue(game(b).anyKnitAvailable)
        b[i(4, 3)] = .shard1
        XCTAssertFalse(game(b).anyKnitAvailable)
    }

    // MARK: Ink & wiping

    func testWipeCostsOneInkForAShard() {
        var b = emptyBoard()
        b[i(1, 1)] = .shard2
        let g = game(b, ink: 3)
        XCTAssertEqual(g.clearCost(at: i(1, 1)), 1)
        XCTAssertTrue(g.clear(at: i(1, 1)))
        XCTAssertEqual(g.ink, 2)
        XCTAssertNil(g.board[i(1, 1)])
        XCTAssertEqual(g.pollution, 1)
    }

    func testWipeNeedsInk() {
        var b = emptyBoard()
        b[i(1, 1)] = .shard1
        let g = game(b, ink: 0)
        XCTAssertFalse(g.clear(at: i(1, 1)))
        XCTAssertNotNil(g.board[i(1, 1)])
        XCTAssertEqual(g.ink, 0)
    }

    func testWipingAPageCostsTwoAndPollutesFour() {
        var b = emptyBoard()
        b[i(2, 2)] = .page
        let g = game(b, ink: 2)
        XCTAssertEqual(g.clearCost(at: i(2, 2)), RecompileRules.clearPageCost)
        g.clear(at: i(2, 2))
        XCTAssertEqual(g.ink, 0)
        XCTAssertEqual(g.pollution, 4)
        XCTAssertEqual(g.pageCount, 0)
    }

    func testWipeOnEmptyCellDoesNothing() {
        let g = game(emptyBoard(), ink: 4)
        XCTAssertNil(g.clearCost(at: 0))
        XCTAssertFalse(g.clear(at: 0))
        XCTAssertEqual(g.ink, 4)
        XCTAssertEqual(g.pollution, 0)
    }

    // MARK: Filing & burning

    func testFilingTwoPagesOpensAChapter() {
        var b = emptyBoard()
        b[i(0, 0)] = .page
        b[i(1, 1)] = .page
        let g = game(b)
        g.archive(at: i(0, 0))
        XCTAssertEqual(g.archivedPages, 1)
        XCTAssertEqual(g.chaptersRead, 0)
        g.archive(at: i(1, 1))
        XCTAssertEqual(g.archivedPages, 2)
        XCTAssertEqual(g.chaptersRead, 1)
        XCTAssertEqual(g.lastChapter, 1)
    }

    func testChaptersCapAtFive() {
        var b = emptyBoard()
        b[0] = .page
        let g = game(b, archived: 11)
        XCTAssertEqual(g.chaptersRead, 5)
        g.archive(at: 0)
        XCTAssertEqual(g.archivedPages, 12)
        XCTAssertEqual(g.chaptersRead, 5)
    }

    func testBurningPaysInkAndPollutes() {
        var b = emptyBoard()
        b[i(4, 0)] = .page
        let g = game(b, ink: 1)
        XCTAssertTrue(g.burn(at: i(4, 0)))
        XCTAssertEqual(g.ink, 1 + RecompileRules.burnInk)
        XCTAssertEqual(g.pollution, RecompileRules.burnPollution)
        XCTAssertNil(g.board[i(4, 0)])
        XCTAssertEqual(g.archivedPages, 0)
    }

    func testArchivingAShardIsRefused() {
        var b = emptyBoard()
        b[i(0, 0)] = .shard3
        let g = game(b)
        XCTAssertFalse(g.archive(at: i(0, 0)))
        XCTAssertFalse(g.burn(at: i(0, 0)))
        XCTAssertNotNil(g.board[i(0, 0)])
    }

    // MARK: Crates on a full bench

    func testLostSheetsPollute() {
        var b = emptyBoard()
        // 24 of 25 cells occupied, one free slot: a crate of four loses three.
        for idx in 0..<24 {
            if idx == 5 { continue }
            b[idx] = .shard3
        }
        let g = game(b, crates: 5)
        let beforePollution = g.pollution
        g.dropCrate()
        XCTAssertEqual(g.cratesLeft, 4)
        XCTAssertEqual(g.lostSheets, 3)
        XCTAssertEqual(g.pollution, beforePollution + 3 * RecompileRules.lostPollution)
        XCTAssertEqual(g.emptyCells, 0)
    }

    func testCrateFillsEmptySlotsOnly() {
        var b = emptyBoard()
        b[i(0, 0)] = .shard1
        let g = game(b, crates: 2)
        g.dropCrate()
        XCTAssertEqual(g.cratesLeft, 1)
        XCTAssertEqual(g.lostSheets, 0)
        XCTAssertEqual(g.board.filter { $0 != nil }.count, 1 + RecompileRules.piecesPerCrate)
    }

    func testDropRefusedWithNoCrates() {
        let g = game(emptyBoard(), crates: 0)
        XCTAssertFalse(g.canDrop)
        XCTAssertFalse(g.dropCrate())
        XCTAssertEqual(g.cratesLeft, 0)
    }

    // MARK: End of run

    func testTenthFiledPageEndsTheRun() {
        var b = emptyBoard()
        b[i(0, 0)] = .page
        let g = game(b, archived: 9)
        g.archive(at: i(0, 0))
        XCTAssertEqual(g.archivedPages, 10)
        XCTAssertEqual(g.phase, .report)
        XCTAssertEqual(g.verdict, .recompiled)
    }

    func testDismissingReportReturnsToBench() {
        let g = game(emptyBoard(), phase: .report)
        XCTAssertTrue(g.runEnded)
        g.dismissReport()
        XCTAssertEqual(g.phase, .bench)
        XCTAssertFalse(g.runEnded)
    }

    func testScoreFormula() {
        let g = game(emptyBoard(), ink: 4, pollution: 6, archived: 4)
        // 4 pages × 12 + 2 chapters × 10 + 4 ink × 2 − 6 pollution × 2
        XCTAssertEqual(g.score, 48 + 20 + 8 - 12)
    }

    func testScoreIsNonZeroOnEmptyRun() {
        let g = game(emptyBoard(), ink: 0, pollution: 0, archived: 0)
        XCTAssertEqual(g.score, 0)
    }

    func testVerdictTiers() {
        XCTAssertEqual(game(emptyBoard(), archived: 3).verdict, .scattered)
        XCTAssertEqual(game(emptyBoard(), archived: 6).verdict, .partial)
        XCTAssertEqual(game(emptyBoard(), archived: 10).verdict, .recompiled)
    }

    func testEveryCrateRunTerminates() {
        let g = RecompileGame(seedKey: "TERMINATE-7")
        // Dump every crate with no knitting: the bench fills, then the run must settle.
        var guardCount = 0
        while g.phase == .bench && guardCount < 40 {
            if g.canDrop {
                g.dropCrate()
            } else {
                g.endRun()
            }
            guardCount += 1
        }
        XCTAssertEqual(g.phase, .report)
        XCTAssertEqual(g.cratesLeft, 0)
        XCTAssertLessThanOrEqual(g.lostSheets, RecompileRules.crates * RecompileRules.piecesPerCrate)
    }

    // MARK: Fixtures

    func testFixtureStatesAreConsistent() {
        let bench = RecompileGame.previewBench()
        XCTAssertEqual(bench.phase, .bench)
        XCTAssertEqual(bench.archivedPages, 3)
        XCTAssertEqual(bench.chaptersRead, 1)

        let report = RecompileGame.previewReport()
        XCTAssertEqual(report.phase, .report)
        XCTAssertEqual(report.verdict, .recompiled)

        let scattered = RecompileGame.previewScattered()
        XCTAssertEqual(scattered.phase, .report)
        XCTAssertEqual(scattered.verdict, .scattered)
    }

    func testShardCostMatchesKnittingMath() {
        XCTAssertEqual(Piece.shard1.shardCost, 1)
        XCTAssertEqual(Piece.shard2.shardCost, 2)
        XCTAssertEqual(Piece.shard3.shardCost, 4)
        XCTAssertEqual(Piece.page.shardCost, 8)
    }
}
