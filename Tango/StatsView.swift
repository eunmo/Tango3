//
//  StatsView.swift
//  Tango
//
//  Learned words by streak: "due/learned" for positive streaks; streak ≤ 0
//  (missed recently) is flagged. Scoped to the selected language, or all.
//

import Charts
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
        let rows = rows
        let totalLearned = rows.reduce(0) { $0 + $1.learned }
        let totalDue = rows.filter { $0.streak > 0 }.reduce(0) { $0 + $1.due }

        List {
            Section {
                HStack(spacing: 12) {
                    summaryTile("\(totalLearned)", "learned", .blue)
                    summaryTile("\(totalDue)", "due", .orange)
                    summaryTile("\(rows.filter { $0.streak <= 0 }.reduce(0) { $0 + $1.learned })", "missed", .red)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section("By streak") {
                // One bar per streak, as tall as the words learned; the due part is orange.
                Chart(rows) { row in
                    if row.streak > 0 {
                        BarMark(x: .value("Streak", row.streak), y: .value("Words", row.due))
                            .foregroundStyle(Color.orange)
                        BarMark(x: .value("Streak", row.streak), y: .value("Words", row.learned - row.due))
                            .foregroundStyle(Color.blue.opacity(0.35))
                    } else {
                        BarMark(x: .value("Streak", row.streak), y: .value("Words", row.learned))
                            .foregroundStyle(Color.red.opacity(0.6))
                    }
                }
                .chartXAxis { AxisMarks(values: .stride(by: 1)) }
                .frame(height: 160)
                .padding(.vertical, 8)
            }

            Section {
                ForEach(rows) { row in
                    HStack {
                        Label {
                            Text("Streak \(row.streak)")
                        } icon: {
                            Image(systemName: row.streak > 0 ? "flame.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(row.streak > 0 ? .orange : .red)
                        }
                        Spacer()
                        if row.streak > 0 {
                            Text("\(row.due)").foregroundStyle(.orange).fontWeight(.semibold)
                            + Text(" / \(row.learned)").foregroundStyle(.secondary)
                        } else {
                            Text("\(row.learned)").foregroundStyle(.red).fontWeight(.semibold)
                        }
                    }
                    .monospacedDigit()
                }
            } footer: {
                Text("due / learned")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(language?.displayName ?? "All languages")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func summaryTile(_ value: String, _ caption: String, _ tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
            Text(caption)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}
