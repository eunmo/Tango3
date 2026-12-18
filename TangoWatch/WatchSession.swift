//
//  WatchSession.swift
//  TangoWatch
//
//  Asks the phone for words ("review" / "test") and sends results back ("commit").
//

import Foundation
import Observation
import WatchConnectivity

struct TestWord: Identifiable, Hashable {
    let id: Int
    let level: String
    let levelIndex: Int
    let word: String
    let yomigana: String
    let meaning: String
    let streak: Int
    var result: Bool?
}

@Observable
final class WatchSession: NSObject, WCSessionDelegate {
    var isLoading = false
    var errorMessage: String?

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    func fetch(review: Bool) async -> [TestWord] {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let reply = try await send(["request": review ? "review" : "test"])
            let items = reply["words"] as? [[String: Any]] ?? []
            return items.enumerated().compactMap { i, item in
                guard let level = item["level"] as? String,
                      let index = item["index"] as? Int,
                      let word = item["word"] as? String else { return nil }
                return TestWord(id: i, level: level, levelIndex: index, word: word,
                                yomigana: item["yomigana"] as? String ?? "",
                                meaning: item["meaning"] as? String ?? "",
                                streak: item["streak"] as? Int ?? 0)
            }
        } catch {
            errorMessage = error.localizedDescription
            return []
        }
    }

    func commit(_ words: [TestWord]) async -> Bool {
        let items: [[String: Any]] = words.map {
            ["result": $0.result ?? false, "level": $0.level, "index": $0.levelIndex, "streak": $0.streak]
        }
        do {
            _ = try await send(["request": "commit", "words": items])
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func send(_ message: [String: Any]) async throws -> [String: Any] {
        let box = SendableBox(message)
        // WatchConnectivity calls these handlers on a background queue. They must be
        // @Sendable (not main-actor isolated), or Swift 6 traps when they run.
        let reply: SendableBox<[String: Any]> = try await withCheckedThrowingContinuation { continuation in
            WCSession.default.sendMessage(box.value, replyHandler: { @Sendable reply in
                continuation.resume(returning: SendableBox(reply))
            }, errorHandler: { @Sendable error in
                continuation.resume(throwing: error)
            })
        }
        return reply.value
    }
}

/// Property-list dictionaries from WatchConnectivity are safe to pass between actors.
nonisolated struct SendableBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}
