//
//  Models.swift
//  Tango
//

import Foundation

enum Language: Int, CaseIterable, Identifiable {
    case english = 0, french, japanese

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .english: "English"
        case .french: "Français"
        case .japanese: "日本語"
        }
    }

    var reviewName: String {
        switch self {
        case .english: "Review"
        case .french: "Revoir"
        case .japanese: "復習"
        }
    }

    /// Levels are named with a language prefix: E…, F…, J… or N… (JLPT).
    init?(levelName: String) {
        switch levelName.first {
        case "E": self = .english
        case "F": self = .french
        case "J", "N": self = .japanese
        default: return nil
        }
    }
}

struct WordKey: Hashable, Codable {
    let level: String
    let index: Int
}

struct Word: Codable, Hashable, Identifiable {
    let level: String
    let index: Int
    var word: String
    var yomigana: String
    var meaning: String
    var learned = false
    var streak = 0
    var lastCorrect: Date?

    var key: WordKey { WordKey(level: level, index: index) }
    var id: WordKey { key }

    mutating func markCorrect(now: Date = Date()) {
        streak += 1
        lastCorrect = now
    }

    mutating func markIncorrect() {
        streak = -2
        lastCorrect = nil
    }

    /// A learned word is due when it was never answered correctly, or when
    /// `streak` days have passed since the last correct answer (relative to the
    /// next 5 AM). Words with a streak above 10 are retired once answered.
    func isDue(refDate: Date) -> Bool {
        guard let lastCorrect else { return true }
        if streak > 10 { return false }
        let interval = lastCorrect.timeIntervalSince(refDate)
        return interval <= Double(streak) * -86400
    }
}

struct Level: Codable, Identifiable {
    var name: String
    var words: [Word]

    var id: String { name }
    var language: Language? { Language(levelName: name) }
    var wordsToLearn: [Word] { words.filter { !$0.learned } }
    var learnedWords: [Word] { words.filter(\.learned) }
}

/// Formats "1) foo 2) bar" as one sense per line.
func formatMeaning(_ meaning: String) -> String {
    var string = meaning
    for i in 2...5 {
        string = string.replacingOccurrences(of: " \(i))", with: "\n\(i))")
    }
    return string
}
