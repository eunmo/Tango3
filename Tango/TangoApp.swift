//
//  TangoApp.swift
//  Tango
//

import SwiftUI

@main
struct TangoApp: App {
    @State private var library: WordLibrary
    private let phoneSession: PhoneSession

    init() {
        let library = WordLibrary()
        _library = State(initialValue: library)
        phoneSession = PhoneSession(library: library)
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(library)
        }
    }
}
