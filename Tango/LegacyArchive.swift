//
//  LegacyArchive.swift
//  Tango
//
//  Reads the NSKeyedArchiver file ("Documents/words") written by the old
//  UIKit version of the app, so progress survives the upgrade.
//

import Foundation

enum LegacyArchive {
    static func load(from url: URL) -> [Level]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            let unarchiver = try NSKeyedUnarchiver(forReadingFrom: data)
            unarchiver.requiresSecureCoding = false
            register(unarchiver)
            defer { unarchiver.finishDecoding() }
            guard let levels = unarchiver.decodeObject(forKey: NSKeyedArchiveRootObjectKey) as? [LegacyLevel] else {
                return nil
            }
            return levels.map { $0.level }
        } catch {
            print("Failed to read legacy archive: \(error)")
            return nil
        }
    }

    static func register(_ unarchiver: NSKeyedUnarchiver) {
        unarchiver.setClass(LegacyLevel.self, forClassName: "Tango.Level")
        unarchiver.setClass(LegacyWord.self, forClassName: "Tango.Word")
    }

    /// Writes an archive in the old format (used by tests).
    static func archive(_ levels: [Level]) throws -> Data {
        let archiver = NSKeyedArchiver(requiringSecureCoding: false)
        archiver.setClassName("Tango.Level", for: LegacyLevel.self)
        archiver.setClassName("Tango.Word", for: LegacyWord.self)
        archiver.encode(levels.map(LegacyLevel.init(level:)), forKey: NSKeyedArchiveRootObjectKey)
        archiver.finishEncoding()
        return archiver.encodedData
    }
}

nonisolated final class LegacyWord: NSObject, NSCoding {
    let word: Word

    init(word: Word) { self.word = word }

    init?(coder: NSCoder) {
        guard let text = coder.decodeObject(forKey: "word") as? String else { return nil }
        var word = Word(
            level: "",
            index: coder.decodeInteger(forKey: "index"),
            word: text,
            yomigana: coder.decodeObject(forKey: "yomigana") as? String ?? "",
            meaning: coder.decodeObject(forKey: "meaning") as? String ?? "")
        word.learned = coder.decodeBool(forKey: "learned")
        word.streak = coder.decodeInteger(forKey: "streak")
        word.lastCorrect = coder.decodeObject(forKey: "lastCorrect") as? Date
        self.word = word
    }

    func encode(with coder: NSCoder) {
        coder.encode(word.word, forKey: "word")
        coder.encode(word.index, forKey: "index")
        coder.encode(word.yomigana, forKey: "yomigana")
        coder.encode(word.meaning, forKey: "meaning")
        coder.encode(word.learned, forKey: "learned")
        coder.encode(word.streak, forKey: "streak")
        coder.encode(word.lastCorrect, forKey: "lastCorrect")
    }
}

nonisolated final class LegacyLevel: NSObject, NSCoding {
    let name: String
    let words: [LegacyWord]

    init(level: Level) {
        name = level.name
        words = level.words.map(LegacyWord.init(word:))
    }

    init?(coder: NSCoder) {
        guard let name = coder.decodeObject(forKey: "name") as? String else { return nil }
        self.name = name
        words = coder.decodeObject(forKey: "words") as? [LegacyWord] ?? []
    }

    func encode(with coder: NSCoder) {
        coder.encode(words, forKey: "words")
        coder.encode(name, forKey: "name")
    }

    var level: Level {
        Level(name: name, words: words.map { legacy in
            var w = legacy.word
            w = Word(level: name, index: w.index, word: w.word, yomigana: w.yomigana,
                     meaning: w.meaning, learned: w.learned, streak: w.streak,
                     lastCorrect: w.lastCorrect)
            return w
        })
    }
}
