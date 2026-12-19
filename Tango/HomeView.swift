//
//  HomeView.swift
//  Tango
//
//  The original "Init" screen: a 3×3 grid (language · new · review), pick a
//  cell, then Go. Stat and Sync sit on the left, Go on the right.
//

import SwiftUI

struct QuizRoute: Hashable {
    let language: Language
    let mode: QuizMode
}

enum HomeRoute: Hashable {
    case quiz(QuizRoute)
    case stats(Language?)
}

struct HomeView: View {
    @Environment(WordLibrary.self) private var library
    @State private var path: [HomeRoute] = []
    @State private var selected: QuizRoute?
    @State private var showSyncError = false

    private static let languageTitles = ["EN", "FR", "日"]

    var body: some View {
        NavigationStack(path: $path) {
            CenterBarLayout(topInset: 8) {
                VStack(spacing: 10) {
                    header
                    ForEach(Language.allCases) { languageCard($0) }
                }
            } bar: {
                Color.clear
            } bottom: {
                HStack(spacing: 16) {
                    VStack(spacing: 16) {
                        GlassButton(tint: .purple, action: { path.append(.stats(selected?.language)) }) {
                            Label("Stats", systemImage: "chart.bar.fill")
                                .font(.headline)
                        }
                        GlassButton(tint: .orange, action: sync) {
                            VStack(spacing: 6) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 26, weight: .semibold))
                                    .symbolEffect(.rotate, isActive: library.isSyncing)
                                Text(library.isSyncing ? "Syncing…" : "Sync")
                                    .font(.headline)
                            }
                        }
                        .frame(height: 120)
                        .disabled(library.isSyncing)
                    }
                    GlassButton(tint: .blue, prominent: canGo, action: go) {
                        VStack(spacing: 8) {
                            Image(systemName: "play.fill")
                                .font(.system(size: 34))
                            Text("Go")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                            if let selected {
                                Text("\(selected.language.displayName) · \(library.count(selected.language, selected.mode))")
                                    .font(.subheadline.weight(.medium))
                                    .opacity(0.85)
                                    .contentTransition(.numericText())
                            }
                        }
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .quiz(let quiz):
                    QuizView(
                        title: library.title(quiz.language, quiz.mode),
                        words: library.quizWords(quiz.language, quiz.mode),
                        review: quiz.mode == .review)
                case .stats(let language):
                    StatsView(language: language)
                }
            }
            .alert("Sync failed", isPresented: $showSyncError) {
                Button("OK") {}
            } message: {
                Text(library.lastSyncError ?? "")
            }
            .sensoryFeedback(.selection, trigger: selected)
            .background { keyboardShortcuts }
            #if DEBUG
            .task { openDemoScreen() }
            #endif
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Tango")
                .font(.largeTitle.bold())
            Text("v" + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""))
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private var canGo: Bool {
        guard let selected else { return false }
        return library.count(selected.language, selected.mode) > 0
    }

    private func sync() {
        Task {
            await library.sync()
            showSyncError = library.lastSyncError != nil
        }
    }

    private static let languageTints: [Color] = [.indigo, .teal, .pink]

    private func languageCard(_ language: Language) -> some View {
        HStack(spacing: 12) {
            Text(Self.languageTitles[language.rawValue])
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(Self.languageTints[language.rawValue].gradient, in: .rect(cornerRadius: 16))
            Text(language.displayName)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            modePill(language, .learn, caption: "new")
            modePill(language, .review, caption: "review")
        }
        .padding(10)
        .frame(maxHeight: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))
    }

    private func modePill(_ language: Language, _ mode: QuizMode, caption: String) -> some View {
        let route = QuizRoute(language: language, mode: mode)
        let isSelected = route == selected
        let count = library.count(language, mode)
        return Button {
            withAnimation(.snappy) { selected = isSelected ? nil : route }   // tap again to deselect (Stats then shows all)
        } label: {
            VStack(spacing: 0) {
                Text("\(count)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                Text(caption)
                    .font(.caption.weight(.medium))
                    .opacity(0.8)
            }
            .foregroundStyle(isSelected ? Color.white : count == 0 ? Color.secondary : Color.primary)
            .frame(width: 72, height: 56)
            .background(isSelected ? AnyShapeStyle(Color.blue.gradient) : AnyShapeStyle(Color(.tertiarySystemFill)),
                        in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    #if DEBUG
    /// Simulator screenshots: launch with `-demo home|stats|quiz|reveal|done`.
    private func openDemoScreen() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-demo"), i + 1 < args.count else { return }
        let route = QuizRoute(language: .japanese, mode: .review)
        selected = route
        switch args[i + 1] {
        case "stats": path = [.stats(nil)]
        case "quiz", "reveal", "done": path = [.quiz(route)]
        default: break
        }
    }
    #endif

    private func go() {
        guard let selected, canGo else { return }
        path.append(.quiz(selected))
    }

    // Numeric keypad: 8/2 move between languages, 4/6 between new/review, 5 = Go.
    private func move(row: Int, mode: Int) {
        guard let cur = selected else {
            selected = QuizRoute(language: .english, mode: .learn)
            return
        }
        let r = (cur.language.rawValue + row + 3) % 3
        let m = ((cur.mode == .learn ? 0 : 1) + mode + 2) % 2
        selected = QuizRoute(language: Language(rawValue: r)!, mode: m == 0 ? .learn : .review)
    }

    private var keyboardShortcuts: some View {
        Group {
            Button("") { move(row: -1, mode: 0) }.keyboardShortcut("8", modifiers: .numericPad)
            Button("") { move(row: 1, mode: 0) }.keyboardShortcut("2", modifiers: .numericPad)
            Button("") { move(row: 0, mode: -1) }.keyboardShortcut("4", modifiers: .numericPad)
            Button("") { move(row: 0, mode: 1) }.keyboardShortcut("6", modifiers: .numericPad)
            Button("", action: go).keyboardShortcut("5", modifiers: .numericPad)
        }
        .opacity(0)
        .accessibilityHidden(true)
    }
}
