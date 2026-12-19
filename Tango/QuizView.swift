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
        CenterBarLayout(topInset: 12) {
            card
        } bar: {
            progress
        } bottom: {
            HStack(spacing: 16) {
                GlassButton(tint: .orange, prominent: pending == false, action: handleFalse) {
                    Image(systemName: "xmark")
                        .font(.system(size: 40, weight: .bold))
                }
                .opacity(isFinished ? 0.4 : 1)
                GlassButton(tint: .blue, prominent: pending == true || isFinished, action: handleTrue) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 40, weight: .bold))
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .persistentSystemOverlays(.hidden)
        .animation(.snappy(duration: 0.25), value: pending)
        .animation(.snappy(duration: 0.25), value: index)
        .sensoryFeedback(.selection, trigger: pending)
        .sensoryFeedback(trigger: answers.count) { old, new in
            guard new > old, let last = answers.last else { return nil }
            return last ? .success : .error
        }
        .alert("\(incorrectCount)/\(words.count) wrong", isPresented: $showRestart) {
            Button("Restart", action: restart)
        }
        #if DEBUG
        .onAppear(perform: applyDemoState)
        #endif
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

        return ZStack {
            RoundedRectangle(cornerRadius: 32)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
            RoundedRectangle(cornerRadius: 32)
                .strokeBorder(borderColor, lineWidth: 4)
            if isFinished {
                summaryView
            } else {
                wordView(words[index], revealed: pending != nil)
                    .id(index)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
            }
        }
        .clipShape(.rect(cornerRadius: 32))
        .contentShape(Rectangle())
    }

    /// The word stays exactly centred: the reading and the meaning get equal
    /// flexible space above and below it.
    private func wordView(_ word: Word, revealed: Bool) -> some View {
        VStack(spacing: 10) {
            Text(word.yomigana)
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 6)
            Text(word.word)
                .font(.system(size: 48, weight: .bold))
                .minimumScaleFactor(0.3)
                .lineLimit(1)
            Text(formatMeaning(word.meaning))
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxHeight: .infinity, alignment: .top)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : -6)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    private var summaryView: some View {
        let duration = Int(Date().timeIntervalSince(startTime))
        return VStack(spacing: 6) {
            Image(systemName: incorrectCount == 0 ? "checkmark.seal.fill" : "checkmark.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(.blue)
                .symbolEffect(.bounce, value: isFinished)
            Text("\(correctCount)/\(words.count)")
                .font(.system(size: 56, weight: .bold, design: .rounded))
            Text(String(format: "correct · %02d:%02d", duration / 60, duration % 60))
                .font(.title3)
                .foregroundStyle(.secondary)
            Text("Tap ✓ to save")
                .font(.footnote)
                .foregroundStyle(.tertiary)
                .padding(.top, 8)
        }
    }

    private var progress: some View {
        Button(action: prev) {
            HStack(spacing: 8) {
                ForEach(words.indices, id: \.self) { i in
                    Capsule()
                        .fill(dotColor(i))
                        .frame(width: i == index ? 28 : 12, height: 12)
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
        return Color(.systemGray4)
    }

    #if DEBUG
    /// See HomeView.openDemoScreen: `-demo reveal` shows word 3 revealed, `-demo done` the summary.
    private func applyDemoState() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("reveal"), words.count > 2 {
            answers = [true, false]
            index = 2
            pending = true
        } else if args.contains("done") {
            answers = words.indices.map { $0 != 1 }
            index = words.count
            startTime = Date().addingTimeInterval(-83)
        }
    }
    #endif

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
