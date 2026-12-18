//
//  TangoWatchApp.swift
//  TangoWatch
//

import SwiftUI

@main
struct TangoWatchApp: App {
    @State private var session = WatchSession()

    var body: some Scene {
        WindowGroup {
            StartView()
                .environment(session)
        }
    }
}
