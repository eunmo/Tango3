//
//  Views.swift
//  TangoWatch
//

import SwiftUI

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
            }
            .navigationTitle("Tango")
            .navigationDestination(isPresented: $testing) {
                TestView(words: $words) { testing = false }
            }
        }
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
