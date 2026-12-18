//
//  TangoTests.swift
//  TangoTests
//

import Foundation
import Testing
@testable import Tango

@MainActor
struct TangoTests {
    private func tempDir() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func word(_ level: String, _ index: Int, learned: Bool = false, streak: Int = 0, lastCorrect: Date? = nil) -> Word {
        Word(level: level, index: index, word: "w\(index)", yomigana: "y", meaning: "m",
             learned: learned, streak: streak, lastCorrect: lastCorrect)
    }

    @Test func refDateIsNextFiveAM() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
        let before = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 3))!
        let after = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 9))!
        #expect(WordLibrary.refDate(now: before, calendar: cal) == cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 5)))
        #expect(WordLibrary.refDate(now: after, calendar: cal) == cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 5)))
    }

    @Test func dueRules() {
        let ref = Date()
        #expect(word("N3", 1, learned: true, streak: 3).isDue(refDate: ref))
        #expect(word("N3", 1, learned: true, streak: 2, lastCorrect: ref.addingTimeInterval(-2 * 86400)).isDue(refDate: ref))
        #expect(!word("N3", 1, learned: true, streak: 2, lastCorrect: ref.addingTimeInterval(-86400)).isDue(refDate: ref))
        #expect(!word("N3", 1, learned: true, streak: 11, lastCorrect: ref.addingTimeInterval(-100 * 86400)).isDue(refDate: ref))
    }

    @Test func migratesLegacyArchive() throws {
        let dir = try tempDir()
        let date = Date(timeIntervalSince1970: 1_500_000_000)
        let levels = [Level(name: "N3", words: [word("N3", 1, learned: true, streak: 4, lastCorrect: date), word("N3", 2)])]
        try LegacyArchive.archive(levels).write(to: dir.appending(path: "words"))

        let library = WordLibrary(directory: dir)
        #expect(library.levels.count == 1)
        let migrated = library.levels[0].words
        #expect(migrated.map(\.index) == [1, 2])
        #expect(migrated[0].level == "N3" && migrated[0].learned && migrated[0].streak == 4 && migrated[0].lastCorrect == date)
        #expect(!migrated[1].learned)
        #expect(FileManager.default.fileExists(atPath: dir.appending(path: "words.json").path))

        // Reloads from the new JSON store.
        #expect(WordLibrary(directory: dir).levels[0].words == migrated)
    }

    @Test func syncMergeKeepsLocalProgress() throws {
        let library = WordLibrary(directory: try tempDir())
        library.apply(serverWords: [
            .init(level: "E1", index: 1, word: "a", yomigana: "", meaning: "x", learned: nil, streak: nil, lastCorrect: nil),
            .init(level: "N3", index: 1, word: "b", yomigana: "", meaning: "y", learned: nil, streak: nil, lastCorrect: nil),
        ])
        library.record([library.levels[0].words[0]], results: [:], review: false)

        library.apply(serverWords: [
            .init(level: "E1", index: 1, word: "a2", yomigana: "", meaning: "x2", learned: false, streak: 0, lastCorrect: nil),
            .init(level: "E1", index: 2, word: "c", yomigana: "", meaning: "z", learned: true, streak: 3,
                  lastCorrect: "2026-01-01T10:00:00.000+0900"),
        ])
        #expect(library.levels.map(\.name) == ["E1"])
        let words = library.levels[0].words
        #expect(words[0].word == "a2" && words[0].learned)
        #expect(words[1].learned && words[1].streak == 3 && words[1].lastCorrect != nil)
    }

    @Test func currentServerFormatRestoresProgress() throws {
        // tango-server-20 sends no `learned`; lastCorrect is an ISO string or null.
        let json = """
        [{"level":"N3","index":1,"word":"a","yomigana":"","meaning":"","streak":3,"lastCorrect":"2026-12-10T03:00:00.000Z"},
         {"level":"N3","index":2,"word":"b","yomigana":"","meaning":"","streak":0,"lastCorrect":null}]
        """
        let serverWords = try JSONDecoder().decode([WordLibrary.ServerWord].self, from: Data(json.utf8))
        let library = WordLibrary(directory: try tempDir())
        // Local copy that lost its progress.
        library.apply(serverWords: [
            .init(level: "N3", index: 1, word: "a", yomigana: "", meaning: "", learned: false, streak: 0, lastCorrect: nil),
        ])
        library.apply(serverWords: serverWords)
        let words = library.levels[0].words
        #expect(words[0].learned && words[0].streak == 3 && words[0].lastCorrect == Date(timeIntervalSince1970: 1_796_871_600))
        #expect(!words[1].learned)
        #expect(library.count(.japanese, .learn) == 1)
    }

    @Test func uploadPayloadMatchesServer() throws {
        let library = WordLibrary(directory: try tempDir())
        library.apply(serverWords: [
            .init(level: "N3", index: 1, word: "a", yomigana: "", meaning: "", learned: nil, streak: 2,
                  lastCorrect: "2026-12-10T03:04:05.678Z"),
        ])
        let array = try #require(try JSONSerialization.jsonObject(with: library.syncPayload()) as? [[String: Any]])
        let item = array[0]
        #expect(item["level"] as? String == "N3")
        #expect(item["index"] as? Int == 1)
        #expect(item["streak"] as? Int == 2)
        // Byte-identical to what the server's toISOString() returns for the stored date.
        #expect(item["lastCorrect"] as? String == "2026-12-10T03:04:05.678Z")
        #expect(array.last?.isEmpty == true)
    }

    @Test func reviewRecordsStreaks() throws {
        let library = WordLibrary(directory: try tempDir())
        library.apply(serverWords: [
            .init(level: "F1", index: 1, word: "a", yomigana: "", meaning: "", learned: true, streak: 2, lastCorrect: nil),
            .init(level: "F1", index: 2, word: "b", yomigana: "", meaning: "", learned: true, streak: 2, lastCorrect: nil),
        ])
        let quiz = library.quizWords(.french, .review)
        #expect(quiz.count == 2)
        library.record(quiz, results: [WordKey(level: "F1", index: 1): true, WordKey(level: "F1", index: 2): false], review: true)
        #expect(library.levels[0].words.map(\.streak) == [3, -2])
        #expect(library.count(.french, .review) == 1)
    }

    @Test func watchCommit() throws {
        let library = WordLibrary(directory: try tempDir())
        library.apply(serverWords: [
            .init(level: "N3", index: 1, word: "a", yomigana: "", meaning: "", learned: nil, streak: nil, lastCorrect: nil),
            .init(level: "N3", index: 2, word: "b", yomigana: "", meaning: "", learned: nil, streak: nil, lastCorrect: nil),
        ])
        let items = library.watchTestMaterial()
        #expect(items.count == 2)
        library.commitWatchTest(items.map { $0.merging(["result": true]) { _, new in new } })
        #expect(library.levels[0].words.allSatisfy { $0.learned })
    }
}
