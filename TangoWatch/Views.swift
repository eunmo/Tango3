//
//  Views.swift
//  TangoWatch
//

import SwiftUI

/// "v2.0 (4)" — marketing version and build number, to tell which build is installed.
let appVersion: String = {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "?"
    let build = info?["CFBundleVersion"] as? String ?? "?"
    return "v\(version) (\(build))"
}()

struct StartView: View {
    @Environment(WatchSession.self) private var session
    @State private var review = true
    @State private var words: [TestWord] = []
    @State private var testing = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Toggle("Review", isOn: $review)
                Button {
                    Task {
                        words = await session.fetch(review: review)
                        testing = !words.isEmpty
                    }
                } label: {
                    if session.isLoading {
                        ProgressView()
                    } else {
                        Text("Start")
                    }
                }
                .disabled(session.isLoading)
                if let error = session.errorMessage {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }
                Text(appVersion)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Tango")
            .navigationDestination(isPresented: $testing) {
                TestView(words: $words) { testing = false }
            }
        }
        #if DEBUG
        // For simulator testing: launch with -autoStartReview or -autoStartTest.
        .task {
            let args = ProcessInfo.processInfo.arguments
            guard args.contains("-autoStartReview") || args.contains("-autoStartTest") else { return }
            try? await Task.sleep(for: .seconds(3))
            words = await session.fetch(review: args.contains("-autoStartReview"))
            print("autoStart fetched \(words.count) words, error: \(session.errorMessage ?? "none")")
            testing = !words.isEmpty
        }
        #endif
    }
}

struct TestView: View {
    @Binding var words: [TestWord]
    let onDone: () -> Void

    var body: some View {
        TabView {
            ForEach($words) { $word in
                WordCard(word: $word)
            }
            DoneView(words: words, onDone: onDone)
        }
        .tabViewStyle(.verticalPage)
    }
}

struct WordCard: View {
    @Binding var word: TestWord

    private var revealed: Bool { word.result != nil }

    var body: some View {
        VStack(spacing: 4) {
            Text(word.word)
                .font(.title2.weight(.semibold))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(word.yomigana.isEmpty ? " " : word.yomigana)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .opacity(revealed ? 1 : 0)
            Text(formatMeaning(word.meaning))
                .font(.system(size: word.meaning.contains("3)") ? 14 : 16))
                .multilineTextAlignment(.center)
                .opacity(revealed ? 1 : 0)
            Spacer(minLength: 0)
            HStack {
                Button { toggle(false) } label: { Image(systemName: "xmark") }
                    .tint(word.result == false ? .red : .gray)
                Button { toggle(true) } label: { Image(systemName: "checkmark") }
                    .tint(word.result == true ? .green : .gray)
            }
        }
    }

    private func toggle(_ value: Bool) {
        word.result = word.result == value ? nil : value
    }
}

struct DoneView: View {
    @Environment(WatchSession.self) private var session
    let words: [TestWord]
    let onDone: () -> Void
    @State private var committing = false

    var body: some View {
        let correct = words.filter { $0.result == true }.count
        VStack {
            Button {
                committing = true
                Task {
                    if await session.commit(words) { onDone() }
                    committing = false
                }
            } label: {
                if committing { ProgressView() } else { Text("Commit \(correct)/\(words.count)") }
            }
            .disabled(committing)
            if let error = session.errorMessage {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        }
    }
}

func formatMeaning(_ meaning: String) -> String {
    var string = meaning
    for i in 2...5 {
        string = string.replacingOccurrences(of: " \(i))", with: "\n\(i))")
    }
    return string
}
