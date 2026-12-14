import SwiftUI

// MARK: - Entry

@main
struct RecompileApp: App {
    @StateObject private var progress = RecompileProgress()

    var body: some Scene {
        WindowGroup {
            CompileRoot()
                .environmentObject(progress)
                .preferredColorScheme(.dark)
                .tint(Ink.accent)
        }
    }
}

// MARK: - Root

struct CompileRoot: View {
    private var route: String? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
    }

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()
            if let route {
                PreviewRoute(name: route)
            } else {
                HomeView()
            }
        }
    }
}

struct PreviewRoute: View {
    let name: String

    var body: some View {
        switch name {
        case "bench":
            DeskView(game: RecompileGame.previewBench()) {}
        case "page":
            DeskView(game: RecompileGame.previewPage(), initialSelection: 12) {}
        case "chapter":
            DeskView(game: RecompileGame.previewChapter(), initialSelection: 12) {}
        case "report":
            DeskView(game: RecompileGame.previewReport()) {}
        case "scattered":
            DeskView(game: RecompileGame.previewScattered()) {}
        default:
            HomeView()
        }
    }
}

// MARK: - Home

struct HomeView: View {
    @EnvironmentObject private var progress: RecompileProgress
    @State private var session: Session?

    struct Session: Identifiable {
        let id = UUID()
        let game: RecompileGame
    }

    private var dayKey: String { RecompileGame.todayKey() }

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 13) {
                    masthead
                    dailyCard
                    runCard
                    weightLegend
                    rules
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .frame(maxWidth: 660, alignment: .leading)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height, alignment: .center)
            }
            .background(Ink.ground)
        }
        .fullScreenCover(item: $session) { item in
            DeskView(game: item.game) {
                finish(item.game)
                session = nil
            }
        }
    }

    private func finish(_ game: RecompileGame) {
        guard game.runEnded else { return }
        progress.record(score: game.score, recompiled: game.verdict == .recompiled)
    }

    // MARK: Masthead

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 6) {
            Caption(text: "COMPILE ERRORS")
            Text("RECOMPILE")
                .font(Face.mono(34, weight: .bold))
                .foregroundStyle(Ink.body)
            Text("Ten pages were torn from the archive and cut into shards. Knit them back, page by page, and read what the manuscript hides.")
                .font(Face.mono(11))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            SheetRule().padding(.top, 4)
        }
    }

    // MARK: Daily

    private var dailyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Caption(text: "DAILY SHEET")
                Spacer()
                Text(dayKey)
                    .font(Face.label(10))
                    .tracking(1.2)
                    .foregroundStyle(Ink.accent)
            }
            Text("THE SAME CRATES FOR EVERYONE")
                .font(Face.mono(17, weight: .semibold))
                .foregroundStyle(Ink.body)
            Text("One seed per date: the same fourteen crates, in the same order, for every reader of the archive.")
                .font(Face.mono(10))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)

            InstrumentButton(title: "OPEN TODAY'S SHEET") {
                Tap.settle()
                session = Session(game: RecompileGame(seedKey: dayKey, isDaily: true))
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(Ink.panel)
        .overlay(Rectangle().stroke(Ink.accent.opacity(0.35), lineWidth: 1))
    }

    // MARK: Free run

    private var runCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Caption(text: "BENCH RUN")
                Spacer()
                Text("BEST \(progress.bestScore)")
                    .font(Face.label(10))
                    .tracking(1.2)
                    .foregroundStyle(Ink.dim)
            }
            Text("Fourteen crates, fresh bench, no one counting the pages.")
                .font(Face.mono(11))
                .foregroundStyle(Ink.dim)
            InstrumentButton(title: "OPEN A FRESH BENCH") {
                Tap.settle()
                session = Session(game: RecompileGame(seedKey: "BENCH-\(Int.random(in: 1000...9999))"))
            }
            HStack(spacing: 14) {
                Text("RUNS \(progress.runs)")
                Text("RECOMPILED \(progress.recompiled)")
                Spacer()
            }
            .font(Face.label(9))
            .tracking(1.1)
            .foregroundStyle(Ink.dim)
        }
        .padding(14)
        .background(Ink.panel)
    }

    // MARK: Weights

    private var weightLegend: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "THE FOUR WEIGHTS")
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading),
                                GridItem(.flexible(), alignment: .leading)],
                      spacing: 10) {
                legendRow(piece: .shard1, note: "Torn corner · 1 → 2")
                legendRow(piece: .shard2, note: "A pair · 2 → 3")
                legendRow(piece: .shard3, note: "A leaf · 3 → page")
                legendRow(piece: .page, note: "Filed or burned")
            }
        }
        .padding(14)
        .background(Ink.panel)
    }

    private func legendRow(piece: Piece, note: String) -> some View {
        HStack(spacing: 10) {
            Text(piece.glyph)
                .font(Face.mono(16, weight: .semibold))
                .foregroundStyle(piece == .page ? Ink.latent : (piece == .shard3 ? Ink.accent : Ink.body))
                .frame(width: 26, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(piece.name)
                    .font(Face.mono(12, weight: .medium))
                    .foregroundStyle(Ink.body)
                Text(note)
                    .font(Face.mono(10))
                    .foregroundStyle(Ink.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Rules

    private var rules: some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(text: "HOW A BENCH WORKS")
            ruleLine("1", "Only equal weights knit, and only side by side. Tap a shard, then its neighbour.")
            ruleLine("2", "A crate holds four sheets. Sheets that no longer fit are lost, and pollute the stack.")
            ruleLine("3", "Every page is filed into the manuscript or burned for ink. Filing opens chapters.")
            ruleLine("4", "Ten pages, five chapters, fourteen crates. File them all and the manuscript reads end to end.")
        }
        .padding(14)
        .background(Ink.panel)
    }

    private func ruleLine(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(Face.mono(11, weight: .semibold))
                .foregroundStyle(Ink.accent)
                .frame(width: 14, alignment: .leading)
            Text(text)
                .font(Face.mono(10))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            SheetRule()
            Text("OFFLINE · NO ACCOUNT · NO ADS · NO PURCHASES")
                .font(Face.label(9))
                .tracking(1.3)
                .foregroundStyle(Ink.dim)
            Text("A Compile Errors manuscript game")
                .font(Face.label(9))
                .tracking(1.1)
                .foregroundStyle(Ink.dim.opacity(0.7))
        }
        .padding(.top, 4)
    }
}
