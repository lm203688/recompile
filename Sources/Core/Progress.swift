import Foundation

@MainActor
final class RecompileProgress: ObservableObject {
    @Published var bestScore: Int {
        didSet { defaults.set(bestScore, forKey: Keys.best) }
    }
    @Published var runs: Int {
        didSet { defaults.set(runs, forKey: Keys.runs) }
    }
    @Published var recompiled: Int {
        didSet { defaults.set(recompiled, forKey: Keys.recompiled) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let best = "rc.best"
        static let runs = "rc.runs"
        static let recompiled = "rc.recompiled"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.bestScore = defaults.integer(forKey: Keys.best)
        self.runs = defaults.integer(forKey: Keys.runs)
        self.recompiled = defaults.integer(forKey: Keys.recompiled)
    }

    func record(score: Int, recompiled done: Bool) {
        runs += 1
        if score > bestScore { bestScore = score }
        if done { recompiled += 1 }
    }
}
