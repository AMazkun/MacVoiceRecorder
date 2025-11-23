//
//  MacVoiceRecorderApp.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import SwiftUI

@main
struct MacVoiceRecorderApp: App {
    let persistenceController = PersistenceController.shared
    @StateObject private var viewModel: AudioRecorderViewModel = .init()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .frame(minWidth: 600, minHeight: 400)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
