//
//  WordLibrary.swift
//  Tango
//

import Foundation
import Observation

enum QuizMode: Hashable {
    case learn
    case review
}

@Observable
final class WordLibrary {
    static let serverAddress = URL(string: "https://tango.eunmo.be")!
    static let testLimit = 7
    static let watchTestLimit = 7
    static let refHour = 5

    private(set) var levels: [Level] = []
    private(set) var isSyncing = false
    var lastSyncError: String?

    @ObservationIgnored private let storeURL: URL
    @ObservationIgnored private let legacyURL: URL

    init(directory: URL = URL.documentsDirectory) {
        storeURL = directory.appending(path: "words.json")
        legacyURL = directory.appending(path: "words")
        load()
    }

    // MARK: Persistence

    private func load() {
        if let data = try? Data(contentsOf: storeURL),
           let decoded = try? JSONDecoder().decode([Level].self, from: data) {
            levels = decoded
        } else if let migrated = LegacyArchive.load(from: legacyURL) {
            // First launch after upgrading from the old NSKeyedArchiver build.
            levels = migrated
            save()
        }
        levels.sort { $0.name < $1.name }
    }

    func save() {
        do {
            let data = try JSONEncoder().encode(levels)
            try data.write(to: storeURL, options: .atomic)
        } catch {
            print("Failed to save words: \(error)")
        }
    }

    // MARK: Queries

    var levelsToLearn: [Level] {
        levels.filter { !$0.wordsToLearn.isEmpty }
    }

    func levelsToLearn(_ language: Language) -> [Level] {
        levelsToLearn.filter { $0.language == language }
    }

    func levels(_ language: Language?) -> [Level] {
        guard let language else { return levels }
        return levels.filter { $0.language == language }
    }

    func wordsToLearn(_ language: Language) -> [Word] {
        levelsToLearn(language).flatMap(\.wordsToLearn)
    }

    func learnedWords(_ language: Language? = nil) -> [Word] {
        levels(language).flatMap(\.learnedWords)
    }

    func wordsForReview(_ language: Language? = nil, now: Date = Date()) -> [Word] {
        let ref = Self.refDate(now: now)
        return learnedWords(language).filter { $0.isDue(refDate: ref) }
    }

    func count(_ language: Language, _ mode: QuizMode) -> Int {
        switch mode {
        case .learn: wordsToLearn(language).count
        case .review: wordsForReview(language).count
        }
    }

    func title(_ language: Language, _ mode: QuizMode) -> String {
        switch mode {
        case .learn: levelsToLearn(language).first?.name ?? language.displayName
        case .review: language.reviewName
        }
    }

    func quizWords(_ language: Language, _ mode: QuizMode) -> [Word] {
        let pool = mode == .learn ? wordsToLearn(language) : wordsForReview(language)
        return Array(pool.shuffled().prefix(Self.testLimit))
    }

    /// The next 5 AM: words are due for the whole "day" that ends then.
    static func refDate(now: Date = Date(), calendar: Calendar = .current) -> Date {
        var components = calendar.dateComponents([.year, .month, .day, .hour], from: now)
        if components.hour! >= refHour {
            components.day! += 1
        }
        components.hour = refHour
        return calendar.date(from: components)!
    }

    // MARK: Updates

    private func update(_ key: WordKey, _ body: (inout Word) -> Void) {
        guard let l = levels.firstIndex(where: { $0.name == key.level }),
              let w = levels[l].words.firstIndex(where: { $0.index == key.index }) else { return }
        body(&levels[l].words[w])
    }

    /// Records a finished quiz. In review mode each word's streak is updated;
    /// in both modes every word becomes learned.
    func record(_ words: [Word], results: [WordKey: Bool], review: Bool) {
        for word in words {
            update(word.key) { w in
                if review, let correct = results[word.key] {
                    if correct { w.markCorrect() } else { w.markIncorrect() }
                }
                w.learned = true
            }
        }
        save()
    }

    // MARK: Server sync

    static let syncDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSZ"
        return f
    }()

    /// Same shape as JavaScript's `Date.toISOString()` (UTC, "Z"), which is what
    /// the server compares against, so unchanged words aren't rewritten.
    static let uploadDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return f
    }()

    func syncPayload() throws -> Data {
        var array: [[String: Any]] = []
        for level in levels {
            for word in level.words {
                var item: [String: Any] = [
                    "level": level.name,
                    "index": word.index,
                    "streak": word.streak,
                    "learned": word.learned,
                ]
                if let lastCorrect = word.lastCorrect {
                    item["lastCorrect"] = Self.uploadDateFormatter.string(from: lastCorrect)
                }
                array.append(item)
            }
        }
        array.append([:]) // the old client always sent a trailing {}
        return try JSONSerialization.data(withJSONObject: array)
    }

    struct ServerWord: Decodable {
        let level: String
        let index: Int
        let word: String?
        let yomigana: String?
        let meaning: String?
        let learned: Bool?
        let streak: Int?
        let lastCorrect: String?
    }

    /// Merges the server's word list: text comes from the server, local
    /// progress wins for words we already have, server progress is used for
    /// words new to this device, and words/levels gone from the server are dropped.
    func apply(serverWords: [ServerWord]) {
        var order: [String] = []
        var byLevel: [String: [Word]] = [:]
        for s in serverWords {
            var word = Word(level: s.level, index: s.index, word: s.word ?? "",
                            yomigana: s.yomigana ?? "", meaning: s.meaning ?? "")
            // The current server (tango-server-20) has no `learned` column: a word
            // with a lastCorrect date or a non-zero streak has been studied.
            if s.learned ?? (s.lastCorrect != nil || (s.streak ?? 0) != 0) {
                word.learned = true
                word.streak = s.streak ?? 0
                word.lastCorrect = s.lastCorrect.flatMap { Self.syncDateFormatter.date(from: $0) }
            }
            if byLevel[s.level] == nil { order.append(s.level) }
            byLevel[s.level, default: []].append(word)
        }

        let existing = Dictionary(uniqueKeysWithValues: levels.map { ($0.name, $0) })
        levels = order.map { name in
            let old = Dictionary((existing[name]?.words ?? []).map { ($0.index, $0) },
                                 uniquingKeysWith: { a, _ in a })
            let words = byLevel[name]!.map { new -> Word in
                // Server progress fills in words this device never learned
                // (e.g. after local data was lost); otherwise local progress wins.
                guard var kept = old[new.index], kept.learned || !new.learned else { return new }
                kept.word = new.word
                kept.yomigana = new.yomigana
                kept.meaning = new.meaning
                return kept
            }
            return Level(name: name, words: words)
        }
        levels.sort { $0.name < $1.name }
        save()
    }

    func sync() async {
        guard !isSyncing else { return }
        isSyncing = true
        lastSyncError = nil
        defer { isSyncing = false }

        do {
            var request = URLRequest(url: Self.serverAddress.appending(path: "api/sync"))
            request.httpMethod = "PUT"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try syncPayload()

            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            let serverWords = try JSONDecoder().decode([ServerWord].self, from: data)
            apply(serverWords: serverWords)
        } catch {
            lastSyncError = error.localizedDescription
        }
    }

    // MARK: Watch

    private func watchItem(_ word: Word) -> [String: Any] {
        ["level": word.level, "index": word.index, "word": word.word,
         "yomigana": word.yomigana, "meaning": word.meaning, "streak": word.streak]
    }

    /// Due words from the first language (English, French, Japanese) that has any.
    func watchReviewMaterial() -> [[String: Any]] {
        for language in Language.allCases {
            let due = wordsForReview(language)
            if !due.isEmpty {
                return due.shuffled().prefix(Self.watchTestLimit).map(watchItem)
            }
        }
        return []
    }

    /// The first unlearned words of the first unfinished level, or review if none.
    func watchTestMaterial() -> [[String: Any]] {
        guard let level = levelsToLearn.first else { return watchReviewMaterial() }
        return level.wordsToLearn.prefix(Self.watchTestLimit).map(watchItem).shuffled()
    }

    func commitWatchTest(_ items: [[String: Any]]) {
        let results = items.map { ($0["result"] as? Bool) ?? false }
        let allCorrect = results.allSatisfy { $0 }

        for (item, result) in zip(items, results) {
            guard let level = item["level"] as? String,
                  let index = item["index"] as? Int,
                  let streak = item["streak"] as? Int else { continue }
            update(WordKey(level: level, index: index)) { w in
                if w.learned {
                    // Ignore stale results if the word changed since the test was sent.
                    guard w.streak == streak else { return }
                    if result { w.markCorrect() } else { w.markIncorrect() }
                } else if allCorrect {
                    w.learned = true
                }
            }
        }
        save()
    }
}
