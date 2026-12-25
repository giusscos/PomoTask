//
//  SessionAlarmScheduler.swift
//  TomaTask
//

import AlarmKit
import SwiftUI

/// Schedules system alarms via AlarmKit (iOS 26+). Falls back to in-app audio below that.
@MainActor
enum SessionAlarmScheduler {
    private static var activeAlarmID: UUID?

    static var hasActiveAlarm: Bool {
        activeAlarmID != nil || SharedTimerStore.alarmID != nil
    }

    /// False once the permission is declined, so sound, notifications and the app's own Live Activity take over.
    static var usesAlarmKit: Bool {
        if #available(iOS 26.0, *) {
            return AlarmManager.shared.authorizationState != .denied
        }
        return false
    }

    static func requestAuthorizationIfNeeded() async -> Bool {
        guard #available(iOS 26.0, *) else { return true }

        let manager = AlarmManager.shared
        switch manager.authorizationState {
        case .authorized:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                let state = try await manager.requestAuthorization()
                return state == .authorized
            } catch {
                print("AlarmKit authorization error: \(error.localizedDescription)")
                return false
            }
        @unknown default:
            return false
        }
    }

    static func schedule(duration: TimeInterval, isBreak: Bool, title: String, taskTitle: String? = nil) async {
        guard SessionCompletionAlert.isAlarmEnabled, duration > 0 else {
            cancel()
            return
        }

        guard #available(iOS 26.0, *) else { return }

        let isFirstAsk = AlarmManager.shared.authorizationState == .notDetermined
        guard await requestAuthorizationIfNeeded() else {
            // Declined just now: this session started expecting an alarm, so give it the fallback.
            if isFirstAsk {
                LiveActivityManager.start(
                    taskTitle: taskTitle ?? "",
                    timeRemaining: duration,
                    phaseDuration: duration,
                    isBreak: isBreak
                )
            }
            return
        }

        // Replace any previous countdown; never cancel from session-complete handlers.
        cancel()

        let id = UUID()
        let labelResource: LocalizedStringResource = title.isEmpty
            ? (isBreak ? "Break complete" : "Focus complete")
            : LocalizedStringResource(stringLiteral: title)
        let countdownTitle: LocalizedStringResource = isBreak ? "Break" : "Focus"

        // Open brings the user back into the session flow (feedback / next phase).
        // AlarmKit only allows one secondary action — prefer Open over "+5 min"
        // because snooze wouldn't sync with in-app Progressive/Classic timer state.
        let alert = AlarmPresentation.Alert(
            title: labelResource,
            stopButton: AlarmButton(
                text: "Done",
                textColor: .white,
                systemImageName: "checkmark"
            ),
            secondaryButton: AlarmButton(
                text: "Open",
                textColor: .white,
                systemImageName: "arrow.up.forward.app.fill"
            ),
            secondaryButtonBehavior: .custom
        )

        let countdown = AlarmPresentation.Countdown(
            title: countdownTitle,
            pauseButton: AlarmButton(
                text: "Pause",
                textColor: .orange,
                systemImageName: "pause.fill"
            )
        )

        let paused = AlarmPresentation.Paused(
            title: "Paused",
            resumeButton: AlarmButton(
                text: "Resume",
                textColor: .green,
                systemImageName: "play.fill"
            )
        )

        let attributes = AlarmAttributes<TomaTaskAlarmMetadata>(
            presentation: AlarmPresentation(
                alert: alert,
                countdown: countdown,
                paused: paused
            ),
            metadata: TomaTaskAlarmMetadata(isBreak: isBreak, title: taskTitle),
            tintColor: isBreak
                ? Color(red: 0.72, green: 0.22, blue: 0.28)
                : Color(red: 0.86, green: 0.14, blue: 0.14)
        )

        let openIntent = OpenAlarmAppIntent(alarmID: id.uuidString)

        do {
            _ = try await AlarmManager.shared.schedule(
                id: id,
                configuration: .timer(
                    duration: duration,
                    attributes: attributes,
                    // Done / system stop also launches the app when possible.
                    stopIntent: openIntent,
                    secondaryIntent: openIntent,
                    sound: .default
                )
            )
            activeAlarmID = id
            SharedTimerStore.alarmID = id
        } catch {
            print("Failed to schedule AlarmKit timer: \(error.localizedDescription)")
        }
    }

    /// Pause the system countdown without dismissing it (Clock-style).
    static func pause() {
        guard #available(iOS 26.0, *) else { return }
        guard let id = activeAlarmID ?? SharedTimerStore.alarmID else { return }
        try? AlarmManager.shared.pause(id: id)
    }

    /// Resume a paused system countdown.
    static func resume() {
        guard #available(iOS 26.0, *) else { return }
        guard let id = activeAlarmID ?? SharedTimerStore.alarmID else { return }
        try? AlarmManager.shared.resume(id: id)
    }

    /// User stopped / reset the timer — cancel so it never alerts.
    static func cancel() {
        guard #available(iOS 26.0, *) else { return }
        let id = activeAlarmID ?? SharedTimerStore.alarmID
        guard let id else { return }

        try? AlarmManager.shared.cancel(id: id)
        activeAlarmID = nil
        SharedTimerStore.alarmID = nil
    }

    /// Session reached zero in-app. Do **not** cancel — AlarmKit must be allowed to alert.
    static func clearTrackingOnly() {
        activeAlarmID = nil
        SharedTimerStore.alarmID = nil
    }
}
