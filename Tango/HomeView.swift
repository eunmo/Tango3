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
            CenterBarLayout(topInset: 10) {
                grid
            } bar: {
                Color.clear
            } bottom: {
                HStack(spacing: 16) {
                    VStack(spacing: 16) {
                        RingButton(title: "Stat", color: .purple) {
                            path.append(.stats(selected?.language))
                        }
                        RingButton(title: "Sync", color: library.isSyncing ? .red : .yellow) {
                            Task {
                                await library.sync()
                                showSyncError = library.lastSyncError != nil
                            }
                        }
                        .frame(height: 100)
                        .disabled(library.isSyncing)
                    }
                    RingButton(title: "Go", color: .blue, fontSize: 25, action: go)
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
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
            .background { keyboardShortcuts }
        }
    }

    private var grid: some View {
        VStack {
            ForEach(Language.allCases) { language in
                if language != .english { Spacer(minLength: 0) }
                HStack {
                    TileButton(title: Self.languageTitles[language.rawValue], color: .gray, fontSize: 25) {}
                        .allowsHitTesting(false)
                    Spacer(minLength: 0)
                    tile(language, .learn, title: "\(library.count(language, .learn)) new")
                    Spacer(minLength: 0)
                    tile(language, .review, title: "\(library.count(language, .review))")
                }
            }
        }
        .padding(8)
    }

    private func tile(_ language: Language, _ mode: QuizMode, title: String) -> some View {
        let route = QuizRoute(language: language, mode: mode)
        return TileButton(title: title, color: route == selected ? .blue : .gray) {
            selected = route
        }
    }

    private func go() {
        guard let selected, library.count(selected.language, selected.mode) > 0 else { return }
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
