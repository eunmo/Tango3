//
//  Views.swift
//  TangoWatch
//
//  Start → one page per word (scroll down) → Commit. Same look as the phone
//  app: blue ✓ / orange ✗ on tinted Liquid Glass.
//

import SwiftUI

/// "v3.3", shown small under Start so it's clear which version is installed.
let appVersion: String = {
    let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    return "v" + version
}()

struct StartView: View {
    @Environment(WatchSession.self) private var session
    @State private var review = true
    @State private var words: [TestWord] = []
    @State private var testing = false
    @State private var startPage = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        modeButton("New", systemImage: "sparkles", isOn: !review) { review = false }
                        modeButton("Review", systemImage: "arrow.counterclockwise", isOn: review) { review = true }
                    }
                    Button(action: start) {
                        Group {
                            if session.isLoading {
                                ProgressView()
                            } else {
                                Label("Start", systemImage: "play.fill")
                                    .font(.headline)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.blue)
                    .disabled(session.isLoading)
                    if let error = session.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                    Text(appVersion)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.tertiary)
                }
            }
            .navigationTitle("Tango")
            .navigationDestination(isPresented: $testing) {
                TestView(words: $words, startPage: startPage) { testing = false }
            }
        }
        #if DEBUG
        .task { await runDebugLaunchOptions() }
        #endif
    }

    private func modeButton(_ title: String, systemImage: String, isOn: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.footnote.weight(.semibold))
            }
            .foregroundStyle(isOn ? Color.white : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(isOn ? AnyShapeStyle(Color.blue.gradient) : AnyShapeStyle(Color.white.opacity(0.12)),
                        in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private func start() {
        Task {
            words = await session.fetch(review: review)
            testing = !words.isEmpty
        }
    }

    #if DEBUG
    /// Simulator testing: `-autoStartReview` / `-autoStartTest` fetch from the phone;
    /// `-demo word|reveal|done` shows sample words without a phone.
    private func runDebugLaunchOptions() async {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-demo"), i + 1 < args.count {
            // Results are set before the push: mutating them from TestView.onAppear
            // made the vertical-page TabView re-render forever.
            words = TestWord.samples
            switch args[i + 1] {
            case "reveal": words[0].result = true
            case "done":
                for j in words.indices { words[j].result = j != 1 }
                startPage = words.count
            default: break
            }
            testing = args[i + 1] != "start"
            return
        }
        guard args.contains("-autoStartReview") || args.contains("-autoStartTest") else { return }
        try? await Task.sleep(for: .seconds(3))
        words = await session.fetch(review: args.contains("-autoStartReview"))
        print("autoStart fetched \(words.count) words, error: \(session.errorMessage ?? "none")")
        testing = !words.isEmpty
    }
    #endif
}

struct TestView: View {
    @Binding var words: [TestWord]
    let onDone: () -> Void
    @State private var page: Int

    init(words: Binding<[TestWord]>, startPage: Int = 0, onDone: @escaping () -> Void) {
        _words = words
        _page = State(initialValue: startPage)
        self.onDone = onDone
    }

    var body: some View {
        TabView(selection: $page) {
            ForEach($words) { $word in
                WordCard(word: $word)
                    .tag(word.id)
            }
            DoneView(words: words, onDone: onDone)
                .tag(words.count)
        }
        .tabViewStyle(.verticalPage)
    }
}

struct WordCard: View {
    @Binding var word: TestWord

    private var revealed: Bool { word.result != nil }

    var body: some View {
        VStack(spacing: 2) {
            Text(word.yomigana.isEmpty ? " " : word.yomigana)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .opacity(revealed ? 1 : 0)
            Text(word.word)
                .font(.system(size: 30, weight: .bold))
                .minimumScaleFactor(0.4)
                .lineLimit(1)
            Text(formatMeaning(word.meaning))
                .font(.system(size: word.meaning.contains("3)") ? 13 : 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : -4)
                .frame(maxHeight: .infinity, alignment: .top)
            HStack(spacing: 8) {
                answerButton(false)
                answerButton(true)
            }
        }
        .animation(.snappy(duration: 0.25), value: word.result)
    }

    private func answerButton(_ value: Bool) -> some View {
        let tint: Color = value ? .blue : .orange
        let isOn = word.result == value
        return Button {
            word.result = isOn ? nil : value
        } label: {
            Image(systemName: value ? "checkmark" : "xmark")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(isOn ? Color.white : tint)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(isOn ? tint : tint.opacity(0.18)).interactive(), in: .capsule)
    }
}

struct DoneView: View {
    @Environment(WatchSession.self) private var session
    let words: [TestWord]
    let onDone: () -> Void
    @State private var committing = false

    var body: some View {
        let correct = words.filter { $0.result == true }.count
        VStack(spacing: 6) {
            Text("\(correct)/\(words.count)")
                .font(.system(size: 40, weight: .bold, design: .rounded))
            Text("correct")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Button {
                committing = true
                Task {
                    if await session.commit(words) { onDone() }
                    committing = false
                }
            } label: {
                Group {
                    if committing {
                        ProgressView()
                    } else {
                        Label("Commit", systemImage: "arrow.up.circle.fill")
                            .font(.headline)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.glassProminent)
            .tint(.blue)
            .disabled(committing)
            if let error = session.errorMessage {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        }
    }
}

#if DEBUG
extension TestWord {
    static let samples: [TestWord] = [
        ("準備", "じゅんび", "preparation"), ("相談", "そうだん", "1) consultation 2) discussion"),
        ("景色", "けしき", "scenery"), ("約束", "やくそく", "promise"), ("経験", "けいけん", "experience"),
    ].enumerated().map { i, w in
        TestWord(id: i, level: "N3", levelIndex: i + 1, word: w.0, yomigana: w.1, meaning: w.2, streak: 1)
    }
}
#endif

func formatMeaning(_ meaning: String) -> String {
    var string = meaning
    for i in 2...5 {
        string = string.replacingOccurrences(of: " \(i))", with: "\n\(i))")
    }
    return string
}
