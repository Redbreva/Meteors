import BBCHighScores
import Foundation

public struct MeteorsHighScoreEntry: BBCHighScoreRecord {
    public var name: String
    public var score: Int
    public var sheet: Int

    public init(name: String, score: Int, sheet: Int = 1) {
        self.name = name
        self.score = score
        self.sheet = sheet
    }
}

/// Top-10 "Meteors Hall of Fame" seeded identically to Neil Raine's `SRCEI`
/// (`10` entries of `"Acornsoft"` at `1000` points).
public final class MeteorsHighScoreStore: @unchecked Sendable {
    public static let maxEntries = 10
    private let store: BBCHighScoreStore<MeteorsHighScoreEntry>

    public var entries: [MeteorsHighScoreEntry] { store.entries }
    public var highestScore: Int { store.highest }

    public static let defaultEntries: [MeteorsHighScoreEntry] = (0..<maxEntries).map { _ in
        MeteorsHighScoreEntry(name: "Acornsoft", score: 1000, sheet: 1)
    }

    public init(fileURL: URL? = MeteorsHighScoreStore.defaultURL()) {
        self.store = BBCHighScoreStore(
            fileURL: fileURL,
            maxEntries: Self.maxEntries,
            defaultHighest: 1000,
            seed: Self.defaultEntries,
            prettyPrint: true,
            sort: {
                if $0.score != $1.score { return $0.score > $1.score }
                return $0.sheet > $1.sheet
            }
        )
    }

    public static func defaultURL() -> URL {
        BBCHighScoreStore<MeteorsHighScoreEntry>.defaultURL(appFolder: "Meteors")
    }

    public func qualifies(score: Int) -> Bool {
        score > 0 && store.qualifies(score)
    }

    @discardableResult
    public func insert(name: String, score: Int, sheet: Int) -> Int? {
        guard qualifies(score: score) else { return nil }
        let cleaned = BBCHighScoreStore<MeteorsHighScoreEntry>.sanitizeName(
            name,
            maxLength: 18,
            fallback: "PILOT",
            uppercase: false
        )
        return store.insert(MeteorsHighScoreEntry(name: cleaned, score: score, sheet: sheet))
    }

    public func reload() { store.reload() }
    public func save() { store.save() }
}
