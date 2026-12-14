import SwiftUI
import UIKit

// MARK: - Bench

struct DeskView: View {
    @ObservedObject var game: RecompileGame
    var onDone: () -> Void = {}

    @State private var selected: Int?

    init(game: RecompileGame, initialSelection: Int? = nil, onDone: @escaping () -> Void = {}) {
        self._game = ObservedObject(wrappedValue: game)
        self.onDone = onDone
        self._selected = State(initialValue: initialSelection)
    }

    private var seedTag: String {
        game.isDaily ? "DAILY · \(game.seedKey)" : game.seedKey
    }

    var body: some View {
        GeometryReader { geo in
            let cell = min((min(geo.size.width - 28, 760) - 24) / 5, (geo.size.height * 0.52) / 5)
            ZStack {
                Ink.ground.ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    stats.padding(.horizontal, 20).padding(.top, 14)
                    Spacer(minLength: 10)
                    board(cell: cell)
                    Spacer(minLength: 10)
                    actionBar.padding(.horizontal, 20)
                    logLine.padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 8)
                }
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)

                if game.phase == .report {
                    EndOverlay(game: game, onDone: onDone)
                }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Caption(text: "COMPILE ERRORS")
                Spacer()
                Text(seedTag)
                    .font(Face.label(9))
                    .tracking(1.1)
                    .foregroundStyle(Ink.dim)
            }
            Text("RECOMPILE")
                .font(Face.mono(30, weight: .bold))
                .foregroundStyle(Ink.body)
            SheetRule()
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }

    // MARK: Stats

    private var stats: some View {
        HStack(spacing: 0) {
            stat("CRATES", "\(game.cratesLeft)/\(RecompileRules.crates)", Ink.accent)
            divider
            stat("PAGES", "\(game.archivedPages)/\(game.chapterTarget)", Ink.latent)
            divider
            stat("INK", "\(game.ink)", Ink.body)
            divider
            stat("POLLUTED", "\(game.pollution)", game.pollution > 20 ? Ink.alarm : Ink.dim)
        }
        .padding(.vertical, 10)
        .background(Ink.panel)
        .overlay(Rectangle().stroke(Ink.rule, lineWidth: 1))
    }

    private func stat(_ caption: String, _ value: String, _ tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(caption)
                .font(Face.label(8))
                .tracking(1.2)
                .foregroundStyle(Ink.dim)
            Text(value)
                .font(Face.mono(15, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity)
    }

    private var divider: some View {
        Rectangle().fill(Ink.rule).frame(width: 1, height: 26)
    }

    // MARK: Board

    private func board(cell: CGFloat) -> some View {
        VStack(spacing: 6) {
            ForEach(0..<RecompileRules.rows, id: \.self) { r in
                HStack(spacing: 6) {
                    ForEach(0..<RecompileRules.columns, id: \.self) { c in
                        cellView(index: r * RecompileRules.columns + c, cell: cell)
                    }
                }
            }
        }
        .padding(8)
        .background(Ink.panel.opacity(0.6))
        .overlay(Rectangle().stroke(Ink.rule, lineWidth: 1))
    }

    private func cellView(index: Int, cell: CGFloat) -> some View {
        let piece = game.board[index]
        let isSelected = selected == index
        let knitsWithSelection = selected.map { game.canKnit(index, $0) } ?? false

        return Button {
            tap(index)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 3)
                    .fill(fill(piece))
                if let piece {
                    VStack(spacing: 2) {
                        Text(piece.glyph)
                            .font(.system(size: cell * 0.28, weight: .semibold, design: .monospaced))
                            .foregroundStyle(tint(piece))
                        Text(piece.isPage ? "PAGE" : "L\(piece.rawValue)")
                            .font(Face.label(8))
                            .tracking(0.8)
                            .foregroundStyle(tint(piece).opacity(0.75))
                    }
                }
                RoundedRectangle(cornerRadius: 3)
                    .stroke(border(piece, isSelected: isSelected, knits: knitsWithSelection),
                            lineWidth: isSelected || knitsWithSelection ? 1.6 : 0.8)
            }
            .frame(width: cell, height: cell)
        }
        .buttonStyle(.plain)
        .disabled(game.phase != .bench)
    }

    private func fill(_ piece: Piece?) -> Color {
        guard let piece else { return Ink.ground.opacity(0.5) }
        switch piece {
        case .shard1: return Ink.panelLift
        case .shard2: return Ink.panelLift.opacity(1.0).mix(with: Ink.body, by: 0.08)
        case .shard3: return Ink.accent.opacity(0.16)
        case .page: return Ink.latent.opacity(0.18)
        }
    }

    private func tint(_ piece: Piece) -> Color {
        switch piece {
        case .shard1: return Ink.dim
        case .shard2: return Ink.body
        case .shard3: return Ink.accent
        case .page: return Ink.latent
        }
    }

    private func border(_ piece: Piece?, isSelected: Bool, knits: Bool) -> Color {
        if isSelected { return Ink.body }
        if knits { return Ink.ok.opacity(0.8) }
        guard let piece else { return Ink.rule.opacity(0.5) }
        return tint(piece).opacity(0.35)
    }

    // MARK: Actions

    private var actionBar: some View {
        VStack(spacing: 8) {
            if let sel = selected, let piece = game.board[sel] {
                if piece.isPage {
                    HStack(spacing: 10) {
                        primary("FILE INTO MANUSCRIPT", tint: Ink.latent) {
                            game.archive(at: sel)
                            selected = nil
                            Tap.settle()
                        }
                        primary("BURN THE PAGE", tint: Ink.alarm) {
                            game.burn(at: sel)
                            selected = nil
                            Tap.missed()
                        }
                    }
                    Text("FILING WRITES A CHAPTER · BURNING PAYS \(RecompileRules.burnInk) INK AND POLLUTES THE STACK")
                        .font(Face.label(8))
                        .tracking(1.0)
                        .foregroundStyle(Ink.dim)
                        .multilineTextAlignment(.center)
                } else {
                    HStack(spacing: 10) {
                        Text(piece.name)
                            .font(Face.label(10))
                            .tracking(1.2)
                            .foregroundStyle(tint(piece))
                        Spacer()
                        Button {
                            if game.clear(at: sel) { selected = nil; Tap.missed() }
                        } label: {
                            Text("WIPE · \(game.clearCost(at: sel) ?? 1) INK")
                                .font(Face.label(10))
                                .tracking(1.0)
                                .foregroundStyle(game.ink >= (game.clearCost(at: sel) ?? 1) ? Ink.alarm : Ink.dim)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .overlay(Rectangle().stroke(Ink.rule, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(game.ink < (game.clearCost(at: sel) ?? 1))
                    }
                    Text("TAP A NEIGHBOUR OF THE SAME WEIGHT TO KNIT THEM TOGETHER")
                        .font(Face.label(8))
                        .tracking(1.0)
                        .foregroundStyle(Ink.dim)
                }
            } else {
                HStack(spacing: 10) {
                    primary("DROP A CRATE", tint: Ink.accent) {
                        if game.dropCrate() { Tap.settle() }
                    }
                    .opacity(game.canDrop ? 1 : 0.4)
                    .disabled(!game.canDrop)

                    Button {
                        game.endRun()
                        onDone()
                    } label: {
                        Text("END RUN")
                            .font(Face.label(11))
                            .tracking(1.0)
                            .foregroundStyle(Ink.dim)
                            .padding(.vertical, 15)
                            .padding(.horizontal, 16)
                            .overlay(Rectangle().stroke(Ink.rule, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(game.phase != .bench)
                }
                Text("TAP A SHARD, THEN A NEIGHBOUR OF THE SAME WEIGHT")
                    .font(Face.label(8))
                    .tracking(1.0)
                    .foregroundStyle(Ink.dim)
            }
        }
    }

    private func primary(_ title: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Face.label(11))
                .tracking(1.0)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(tint.opacity(0.12))
                .overlay(Rectangle().stroke(tint.opacity(0.55), lineWidth: 1))
                .foregroundStyle(tint)
        }
        .buttonStyle(.plain)
    }

    private var logLine: some View {
        HStack(spacing: 6) {
            Rectangle().fill(Ink.accent.opacity(0.6)).frame(width: 2, height: 10)
            Text(game.logLine)
                .font(Face.label(9))
                .tracking(1.0)
                .foregroundStyle(Ink.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
    }

    // MARK: Tap handling

    private func tap(_ index: Int) {
        guard game.phase == .bench else { return }
        if let sel = selected, sel != index, game.canKnit(sel, index) {
            game.knit(sel, index)
            selected = nil
            Tap.settle()
            return
        }
        if selected == index {
            selected = nil
            return
        }
        selected = game.board[index] == nil ? nil : index
        Tap.ok()
    }
}

// MARK: - End of run

struct EndOverlay: View {
    @ObservedObject var game: RecompileGame
    var onDone: () -> Void = {}

    private var chapterIndex: Int? {
        let read = game.chaptersRead
        return read > 0 ? read - 1 : nil
    }

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()
            Rectangle()
                .fill(
                    LinearGradient(colors: [Ink.ground, Ink.panel.opacity(0.9)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .ignoresSafeArea()
            GeometryReader { geo in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                    Caption(text: "BENCH REPORT")
                    Text(game.verdict.title)
                        .font(Face.mono(26, weight: .bold))
                        .foregroundStyle(game.verdict == .recompiled ? Ink.latent : Ink.body)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(game.verdict.line)
                        .font(Face.mono(11))
                        .foregroundStyle(Ink.dim)
                        .fixedSize(horizontal: false, vertical: true)

                    SheetRule()

                    VStack(spacing: 0) {
                        row("PAGES FILED", "\(game.archivedPages)/\(game.chapterTarget)", Ink.latent)
                        row("CHAPTERS READ", "\(game.chaptersRead)/\(RecompileRules.chapters)", Ink.accent)
                        row("CRATES OPENED", "\(RecompileRules.crates - game.cratesLeft)/\(RecompileRules.crates)", Ink.body)
                        row("SHEETS LOST", "\(game.lostSheets)", Ink.dim)
                        row("POLLUTION", "\(game.pollution)", game.pollution > 20 ? Ink.alarm : Ink.dim)
                        row("SCORE", "\(game.score)", Ink.body)
                    }

                    if let ci = chapterIndex {
                        VStack(alignment: .leading, spacing: 6) {
                            Caption(text: "LAST CHAPTER READ")
                            Text("CHAPTER \(ci + 1) · \(Chapter.titles[ci])")
                                .font(Face.mono(13, weight: .semibold))
                                .foregroundStyle(Ink.accent)
                            Text(Chapter.bodies[ci])
                                .font(Face.mono(11))
                                .foregroundStyle(Ink.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .background(Ink.panel)
                        .overlay(Rectangle().stroke(Ink.accent.opacity(0.3), lineWidth: 1))
                    }

                    InstrumentButton(title: "BACK TO THE BENCH") {
                        game.dismissReport()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 28)
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height, alignment: .center)
                }
                }
            }
        }
    }

    private func row(_ caption: String, _ value: String, _ tint: Color) -> some View {
        HStack {
            Text(caption)
                .font(Face.label(9))
                .tracking(1.2)
                .foregroundStyle(Ink.dim)
            Spacer()
            Text(value)
                .font(Face.mono(14, weight: .semibold))
                .foregroundStyle(tint)
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { SheetRule() }
    }

// MARK: - Color mix helper

extension Color {
    func mix(with other: Color, by amount: Double) -> Color {
        let a = UIColor(self)
        let b = UIColor(other)
        var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
        var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
        a.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
        b.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
        let t = CGFloat(max(0, min(1, amount)))
        return Color(red: Double(ar + (br - ar) * t),
                     green: Double(ag + (bg - ag) * t),
                     blue: Double(ab + (bb - ab) * t),
                     opacity: Double(aa + (ba - aa) * t))
    }
}
