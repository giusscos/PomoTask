//
//  TomaTaskWatchApp.swift
//  TomaTaskWatch Watch App
//
//  Created by Giuseppe Cosenza on 20/04/25.
//

import SwiftUI
import SwiftData

@main
struct TomaTaskWatch_Watch_AppApp: App {
    let container: ModelContainer
    @State private var store = Store()
    
    init() {
        WatchSessionManager.shared.activate()
        WatchSessionNotifier.requestPermissionIfNeeded()
        do {
            container = try ModelContainer(for: TomaTask.self, Statistics.self, FocusSession.self)
        } catch {
            fatalError("Failed to initialize ModelContainer")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
        .modelContainer(container)
    }
}
