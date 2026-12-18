//
//  StatsView.swift
//  Tango
//
//  Learned words by streak: "due/learned" for positive streaks, dark red
//  rows for streak ≤ 0. Scoped to the selected language, or all if none.
//

import SwiftUI

struct StatsView: View {
    let language: Language?

    @Environment(WordLibrary.self) private var library

    private struct Row: Identifiable {
        let streak: Int
        let learned: Int
        let due: Int
        var id: Int { streak }
    }

    private var rows: [Row] {
        let all = library.learnedWords(language)
        let due = library.wordsForReview(language)
        let learned = Dictionary(grouping: all, by: \.streak).mapValues(\.count)
        let dueCount = Dictionary(grouping: due, by: \.streak).mapValues(\.count)
        let lo = min(0, all.map(\.streak).min() ?? 0)
        let hi = max(0, all.map(\.streak).max() ?? 0)
        return (lo...hi).map { Row(streak: $0, learned: learned[$0] ?? 0, due: dueCount[$0] ?? 0) }
    }

    var body: some View {
        List(rows) { row in
            HStack {
                Text("\(row.streak)")
                Spacer()
                Text(row.streak > 0 ? "\(row.due)/\(row.learned)" : "\(row.learned)")
                    .foregroundStyle(Color(red: 0.557, green: 0.557, blue: 0.576))
            }
            .font(.system(size: 16))
            .listRowBackground(row.streak > 0 ? Color.clear : Color(red: 0.5, green: 0, blue: 0))
        }
        .listStyle(.plain)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }
}
