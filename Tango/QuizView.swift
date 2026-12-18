//
//  QuizView.swift
//  Tango
//
//  The original word screen. Tap ✓/✗ once to reveal the reading and meaning,
//  tap the same button again to confirm. Tap the dots to go back one word.
//  Numeric keypad 4 / 6 / 8 also work.
//

import SwiftUI

struct QuizView: View {
    let title: String
    let review: Bool

    @Environment(WordLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var words: [Word]
    @State private var index = 0
    @State private var answers: [Bool] = []      // one per answered word, in order
    @State private var pending: Bool?           // revealed but not yet confirmed
    @State private var startTime = Date()
    @State private var showRestart = false

    init(title: String, words: [Word], review: Bool) {
        self.title = title
        self.review = review
        _words = State(initialValue: words)
    }

    private var isFinished: Bool { index >= words.count }
    private var correctCount: Int { answers.filter { $0 }.count }
    private var incorrectCount: Int { answers.count - correctCount }

    var body: some View {
        CenterBarLayout(topInset: 16) {
            card
        } bar: {
            progress
        } bottom: {
            HStack(spacing: 16) {
                RingButton(title: "✗", color: .orange, fontSize: 30, action: handleFalse)
                RingButton(title: "✓", color: .blue, fontSize: 30, action: handleTrue)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .persistentSystemOverlays(.hidden)
        .alert("\(incorrectCount)/\(words.count) wrong", isPresented: $showRestart) {
            Button("Restart", action: restart)
        }
        .background {
            Group {
                Button("", action: handleFalse).keyboardShortcut("4", modifiers: .numericPad)
                Button("", action: handleTrue).keyboardShortcut("6", modifiers: .numericPad)
                Button("", action: prev).keyboardShortcut("8", modifiers: .numericPad)
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    // MARK: Subviews

    private var card: some View {
        let borderColor: Color = switch pending {
        case .some(true): .blue
        case .some(false): .orange
        case .none: .clear
        }
        let word = isFinished ? nil : words[index]
        let revealed = pending != nil

        return ZStack {
            RoundedRectangle(cornerRadius: 25)
                .strokeBorder(borderColor, lineWidth: 10)

            Text(word?.word ?? summary)
                .font(.system(size: 40, weight: .semibold))
                .minimumScaleFactor(0.3)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .overlay(alignment: .top) {
                    Text("\(word?.yomigana ?? "")  ")
                        .font(.system(size: 17))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .alignmentGuide(.top) { $0[.bottom] + 2 }
                        .opacity(revealed ? 1 : 0)
                }
                .overlay(alignment: .bottom) {
                    Text(formatMeaning(word?.meaning ?? ""))
                        .font(.system(size: 17))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 38)
                        .fixedSize(horizontal: false, vertical: true)
                        .alignmentGuide(.bottom) { $0[.top] - 2 }
                        .opacity(revealed ? 1 : 0)
                }
        }
        .contentShape(Rectangle())
    }

    private var progress: some View {
        Button(action: prev) {
            HStack(spacing: 15) {
                ForEach(words.indices, id: \.self) { i in
                    Circle()
                        .fill(dotColor(i))
                        .frame(width: 30, height: 30)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Previous word")
    }

    private func dotColor(_ i: Int) -> Color {
        if i < answers.count { return answers[i] ? .blue : .orange }
        if i == index { return .primary }
        return Color(.systemGray)
    }

    private var summary: String {
        let duration = Int(Date().timeIntervalSince(startTime))
        return String(format: "%d/%d correct in %02d:%02d", correctCount, words.count, duration / 60, duration % 60)
    }

    // MARK: Actions

    private func handleTrue() {
        if isFinished {
            finish()
        } else if pending == true {
            answer(true)
        } else {
            pending = true
        }
    }

    private func handleFalse() {
        if isFinished { return }
        if pending == false {
            answer(false)
        } else {
            pending = false
        }
    }

    private func answer(_ correct: Bool) {
        answers.append(correct)
        pending = nil
        index += 1
        if isFinished && !review && incorrectCount > 0 {
            showRestart = true
        }
    }

    private func prev() {
        guard index > 0, !showRestart else { return }
        index -= 1
        answers.removeLast()
        pending = nil
    }

    private func restart() {
        words.shuffle()
        answers = []
        pending = nil
        index = 0
    }

    private func finish() {
        var results: [WordKey: Bool] = [:]
        for (word, correct) in zip(words, answers) {
            results[word.key] = correct
        }
        library.record(words, results: results, review: review)
        dismiss()
    }
}
