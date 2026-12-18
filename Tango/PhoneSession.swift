//
//  PhoneSession.swift
//  Tango
//
//  Answers requests from the watch app: "review", "test" and "commit".
//

import Foundation
import WatchConnectivity

final class PhoneSession: NSObject, WCSessionDelegate {
    private let library: WordLibrary

    init(library: WordLibrary) {
        self.library = library
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        let request = message["request"] as? String
        let words = message["words"] as? [[String: Any]]
        let reply = SendableReply(replyHandler)
        let payload = SendableValue(words ?? [])
        Task { @MainActor in
            let response: [String: Any]
            switch request {
            case "review": response = ["words": self.library.watchReviewMaterial()]
            case "test": response = ["words": self.library.watchTestMaterial()]
            case "commit":
                self.library.commitWatchTest(payload.value)
                response = [:]
            default: response = [:]
            }
            reply.send(response)
        }
    }
}

/// Property-list values from WatchConnectivity are immutable and safe to hand across actors.
nonisolated struct SendableValue<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

nonisolated struct SendableReply: @unchecked Sendable {
    let handler: ([String: Any]) -> Void
    init(_ handler: @escaping ([String: Any]) -> Void) { self.handler = handler }
    func send(_ reply: [String: Any]) { handler(reply) }
}
