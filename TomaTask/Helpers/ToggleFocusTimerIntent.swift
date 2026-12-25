//
//  ToggleFocusTimerIntent.swift
//  TomaTask
//

import AppIntents
import ActivityKit
import Foundation

/// Play / pause from a widget or Live Activity without opening the app.
/// A `LiveActivityIntent` runs in the app's process, the only place that can pause the alarm and the session.
struct ToggleFocusTimerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Play or Pause Focus Timer"
    static var description = IntentDescription("Starts, pauses, or resumes the Progressive focus timer.")
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = false

    @MainActor
    func perform() async throws -> some IntentResult {
        await FocusSessionRemote.toggle()
        return .result()
    }
}
