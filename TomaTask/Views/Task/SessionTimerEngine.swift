//
//  SessionTimerEngine.swift
//  TomaTask
//

import SwiftUI
import SwiftData
import UIKit

/// Keeps the Classic session alive while the person looks at other screens, one at a time.
@Observable
@MainActor
final class ClassicSessions {
    static let shared = ClassicSessions()

    private(set) var taskID: PersistentIdentifier?
    private(set) var engine: SessionTimerEngine?

    func engine(for task: TomaTask) -> SessionTimerEngine {
        if let engine, engine.hasProgress, taskID == task.persistentModelID { return engine }
        return SessionTimerEngine()
    }

    /// Called when `engine` starts: whatever ran before it ends.
    fileprivate func claim(_ engine: SessionTimerEngine, taskID: PersistentIdentifier?) {
        if let current = self.engine, current !== engine { current.tearDown() }
        self.engine = engine
        self.taskID = taskID
    }

    func endSession(for id: PersistentIdentifier) {
        guard taskID == id else { return }
        engine?.tearDown()
        engine = nil
        taskID = nil
    }
}

@Observable
@MainActor
final class SessionTimerEngine {
    var time: TimeInterval = 0
    var isRunning = false
    var isBreak = false
    var repetition = 0
    /// 1 → 0 as the current phase elapses.
    var progress: Double = 1
    /// Solid-timer fill height (drains on focus, fills on break).
    var fillHeight: CGFloat = screenSize
    var isComplete = false
    
    private var timer: Timer?
    private var pendingFocusSeconds: TimeInterval = 0
    private var sessionStats: Statistics?

    // Wall-clock anchor — recomputed each tick so Timer drift is impossible.
    private var startAnchor: Date?
    private var timeAtAnchor: TimeInterval = 0
    private var timerSecondsElapsed: Int = 0

    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var backgroundTime: TimeInterval = 0
    private var backgroundStartDate: Date?
    
    private var taskTitle: String = ""
    private var maxDuration: TimeInterval = 25 * 60
    private var pauseDuration: TimeInterval = 5 * 60
    private var targetRepetitions: Int = 4
    private var useSolidFill = true
    
    private weak var modelContext: ModelContext?
    private var taskID: PersistentIdentifier?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// Started and not finished, so it is worth keeping when the screen goes away.
    var hasProgress: Bool {
        !isComplete && (isRunning || isBreak || repetition > 0 || time < maxDuration)
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }
    
    var formattedTime: String {
        // ceil keeps "25:00" visible for the full first second rather than flooring immediately.
        let displaySeconds = time > 0 ? Int(time.rounded(.up)) : 0
        let minutes = displaySeconds / 60
        let seconds = displaySeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    var phaseTotal: TimeInterval {
        isBreak ? pauseDuration : maxDuration
    }
    
    var displayTitle: String {
        taskTitle.isEmpty ? "Classic Timer" : taskTitle
    }
    
    func configure(
        task: TomaTask,
        modelContext: ModelContext,
        useSolidFill: Bool
    ) {
        self.modelContext = modelContext
        self.taskID = task.persistentModelID
        self.taskTitle = task.title
        self.maxDuration = Double(task.maxDuration * 60)
        self.pauseDuration = Double(task.pauseDuration * 60)
        self.targetRepetitions = task.repetition
        self.useSolidFill = useSolidFill
        
        if time == 0 && !isRunning && repetition == 0 && !isBreak {
            time = maxDuration
            progress = 1
            fillHeight = screenSize
        }
    }
    
    func updateSolidFillPreference(_ useSolid: Bool) {
        useSolidFill = useSolid
    }
    
    // MARK: - Controls
    
    func togglePlayPause() {
        if isRunning {
            pause()
        } else {
            start()
        }
    }
    
    func start() {
        if isComplete {
            repetition = 0
            isBreak = false
            isComplete = false
            time = maxDuration
            progress = 1
            fillHeight = screenSize
        }
        
        guard let modelContext else { return }

        observeAppIfNeeded()
        ClassicSessions.shared.claim(self, taskID: taskID)
        NotificationCenter.default.post(name: .focusSessionDidStart, object: FocusSession.classicMode)
        
        let stats = ensureSessionStats(modelContext)
        stats.timersStarted += 1
        try? modelContext.save()
        
        LiveActivityManager.start(
            taskTitle: taskTitle,
            timeRemaining: time,
            phaseDuration: phaseTotal,
            isBreak: isBreak
        )
        SharedTimerSync.publishRunning(
            title: displayTitle,
            timeRemaining: time,
            phaseDuration: phaseTotal,
            isBreak: isBreak
        )
        
        let alarmTitle = taskTitle.isEmpty
            ? (isBreak ? "Break complete" : "Focus complete")
            : taskTitle
        
        Task {
            if SessionAlarmScheduler.hasActiveAlarm {
                SessionAlarmScheduler.resume()
            } else {
                await SessionAlarmScheduler.schedule(
                    duration: time,
                    isBreak: isBreak,
                    title: alarmTitle,
                    taskTitle: taskTitle.isEmpty ? nil : taskTitle
                )
            }
        }
        
        // Anchor to wall-clock so drift is zero regardless of run-loop delays.
        startAnchor = Date()
        timeAtAnchor = time
        timerSecondsElapsed = 0
        isRunning = true
        timer?.invalidate()
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self else { return }
            // Timer fires on main RunLoop; assumeIsolated skips the Task allocation.
            MainActor.assumeIsolated { self.tick() }
        }
        // .common mode keeps ticking while the user interacts with the UI.
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
    
    func pause() {
        startAnchor = nil
        flushFocusStats()
        isRunning = false
        timer?.invalidate()
        timer = nil
        SessionAlarmScheduler.pause()
        LiveActivityManager.update(timeRemaining: time, isBreak: isBreak, isPaused: true)
        SharedTimerSync.publishPaused(
            title: displayTitle,
            timeRemaining: time,
            phaseDuration: phaseTotal,
            isBreak: isBreak
        )
    }
    
    func stop() {
        startAnchor = nil
        flushFocusStats()
        AlarmPlayer.shared.stop()
        SessionAlarmScheduler.cancel()
        LiveActivityManager.endAll()
        SharedTimerSync.publishIdle(title: displayTitle, phaseDuration: maxDuration)
        
        isRunning = false
        isBreak = false
        isComplete = false
        repetition = 0
        timer?.invalidate()
        timer = nil
        time = maxDuration
        progress = 1
        fillHeight = screenSize
        sessionStats = nil
        pendingFocusSeconds = 0
    }
    
    /// Winding the dial: sets remaining time. Dragging back to full phase duration resets the session.
    func windDial(toMinutes minutes: Int) {
        guard !isRunning else { return }
        
        let capped = max(0, min(minutes, Int(phaseTotal / 60)))
        let fullMinutes = Int(phaseTotal / 60)
        
        // Dragged fully back → reset whole session (like rewinding a physical pomodoro).
        if capped >= fullMinutes {
            stop()
            return
        }
        
        isComplete = false
        time = TimeInterval(capped * 60)
        updateProgressVisuals()
        SessionAlarmScheduler.cancel()
        LiveActivityManager.endAll()
    }
    
    /// Fractional minutes remaining — drives smooth dial “rotation”.
    var remainingMinutes: Double {
        time / 60.0
    }
    
    var phaseDurationMinutes: Int {
        max(1, Int(phaseTotal / 60))
    }
    
    // MARK: - Lifecycle

    /// The engine listens itself, because its screen may be gone while the session runs.
    private func observeAppIfNeeded() {
        guard observers.isEmpty else { return }
        observe(UIApplication.willResignActiveNotification) { $0.handleResignActive() }
        observe(UIApplication.didBecomeActiveNotification) { $0.handleBecomeActive() }
        observe(.focusSessionRemoteToggle) { $0.handleRemoteToggle() }
        observers.append(NotificationCenter.default.addObserver(
            forName: .focusSessionDidStart, object: nil, queue: nil
        ) { [weak self] note in
            let isOther = note.object as? String != FocusSession.classicMode
            MainActor.assumeIsolated {
                if isOther { self?.yieldToOtherSession() }
            }
        })
    }

    private func observe(_ name: Notification.Name, _ action: @escaping @MainActor (SessionTimerEngine) -> Void) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { action(self) }
            }
        })
    }

    private func handleRemoteToggle() {
        let snapshot = SharedTimerStore.load()
        guard isRunning || (hasProgress && snapshot.isActive && snapshot.title == displayTitle) else { return }
        FocusSessionRemote.markHandled()
        togglePlayPause()
    }

    /// Progressive started: stop ticking and leave the Live Activity and alarm to it.
    private func yieldToOtherSession() {
        guard hasProgress else { return }
        startAnchor = nil
        flushFocusStats()
        isRunning = false
        timer?.invalidate()
        timer = nil
        SessionAlarmScheduler.cancel()
    }
    
    func handleResignActive() {
        guard isRunning else { return }
        backgroundStartDate = Date()
        backgroundTime = time
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            self?.endBackgroundTask()
        }
        SessionCompletionAlert.scheduleBackgroundNotification(after: time, isBreak: isBreak)
    }
    
    func handleBecomeActive() {
        guard isRunning else { return }
        endBackgroundTask()
        SessionCompletionAlert.cancelPending()
        applyBackgroundElapsed()
    }
    
    func handleDeepLinkPause() {
        guard isRunning else { return }
        pause()
    }

    func handleDeepLinkPlay() {
        guard !isRunning, !isComplete else { return }
        start()
    }
    
    func tearDown() {
        startAnchor = nil
        flushFocusStats()
        isRunning = false
        timer?.invalidate()
        timer = nil
        endBackgroundTask()
        SessionAlarmScheduler.cancel()
        LiveActivityManager.endAll()
        SharedTimerSync.publishIdle(title: displayTitle, phaseDuration: maxDuration)
    }
    
    // MARK: - Private
    
    private func tick() {
        guard let anchor = startAnchor else { return }

        let elapsed = Date().timeIntervalSince(anchor)
        let newTime = max(0, timeAtAnchor - elapsed)

        // Count whole-second crossings rather than trusting timer fire rate.
        if !isBreak {
            let newSecondsElapsed = Int(min(elapsed, timeAtAnchor))
            let delta = newSecondsElapsed - timerSecondsElapsed
            if delta > 0 {
                pendingFocusSeconds += TimeInterval(delta)
                timerSecondsElapsed = newSecondsElapsed
            }
        }

        time = newTime
        updateProgressVisuals()

        if newTime == 0 {
            completePhase()
        }
    }
    
    private func completePhase() {
        let finishedBreak = isBreak
        if !finishedBreak, let modelContext {
            modelContext.insert(FocusSession(
                startedAt: Date().addingTimeInterval(-maxDuration),
                focusSeconds: maxDuration,
                mode: FocusSession.classicMode,
                title: taskTitle
            ))
            try? modelContext.save()
        }
        isBreak.toggle()
        
        if isBreak {
            repetition += 1
            if repetition >= targetRepetitions {
                flushFocusStats()
                if let modelContext {
                    let stats = ensureSessionStats(modelContext)
                    stats.timersCompleted += 1
                    try? modelContext.save()
                }
                isComplete = true
                isBreak = false
            }
        }
        
        finishPhaseTransition(finishedBreak: finishedBreak)
    }
    
    private func finishPhaseTransition(finishedBreak: Bool) {
        flushFocusStats()
        
        Task { @MainActor in
            SessionCompletionAlert.handleSessionFinished(isBreak: finishedBreak)
        }
        
        isRunning = false
        timer?.invalidate()
        timer = nil
        startAnchor = nil
        LiveActivityManager.endAll()

        if isComplete {
            time = maxDuration
            progress = 1
            fillHeight = screenSize
        } else {
            time = isBreak ? pauseDuration : maxDuration
            progress = 1
            fillHeight = isBreak ? 0 : screenSize
        }
    }
    
    private func updateProgressVisuals() {
        let total = max(phaseTotal, 1)
        progress = max(0, min(1, time / total))
        
        guard useSolidFill else { return }
        
        if isBreak {
            fillHeight = screenSize * (1 - progress)
        } else {
            fillHeight = screenSize * progress
        }
    }
    
    private func applyBackgroundElapsed() {
        guard let startDate = backgroundStartDate else { return }
        
        let elapsed = Date().timeIntervalSince(startDate)
        if !isBreak {
            pendingFocusSeconds += min(elapsed, backgroundTime)
        }
        time = max(0, backgroundTime - elapsed)
        backgroundStartDate = nil
        // Re-anchor so the foreground timer resumes from the correct position.
        startAnchor = Date()
        timeAtAnchor = time
        timerSecondsElapsed = 0
        updateProgressVisuals()

        if time == 0 {
            completePhase()
        } else {
            LiveActivityManager.update(timeRemaining: time, isBreak: isBreak, isPaused: false)
        }
    }
    
    private func endBackgroundTask() {
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
    }
    
    private func ensureSessionStats(_ context: ModelContext) -> Statistics {
        if let sessionStats, Calendar.current.isDateInToday(sessionStats.date) { return sessionStats }
        let stats = Statistics.getDailyStats(from: Date(), context: context)
        sessionStats = stats
        return stats
    }
    
    private func flushFocusStats() {
        guard pendingFocusSeconds > 0, let modelContext else { return }
        let stats = ensureSessionStats(modelContext)
        stats.totalFocusTime += pendingFocusSeconds
        pendingFocusSeconds = 0
        try? modelContext.save()
        SharedStatsSync.publish(using: modelContext)
    }
}
