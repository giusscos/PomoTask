//
//  ProgressiveTimer.swift
//  TomaTask
//
//  Created by Giuseppe Cosenza on 23/10/24.
//

import SwiftUI
import StoreKit
import SwiftData
import TipKit
import UserNotifications

enum ProgressiveNextAction {
    case none
    case autoStart
}

struct ProgressiveTimerView: View {
    enum ColorMode: String, CaseIterable, Identifiable {
        case solid
        case mesh
        var id: String { rawValue }
        
        var displayName: String {
            switch self {
            case .solid: String(localized: "Solid")
            case .mesh: String(localized: "Gradient")
            }
        }
    }
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.requestReview) private var requestReview
    @Environment(Store.self) private var store
    
    @AppStorage(ProgressiveTrial.freeSessionsUsedKey) private var freeSessionsUsed = 0
    @AppStorage(SessionAlertStorage.alarmEnabled) private var alarmEnabled = true
    @AppStorage("preventScreenLock") private var preventScreenLock = true
    @AppStorage("allowTimerDialDrag") private var allowTimerDialDrag = true
    
    @State private var showingFocusFeedback = false
    @State private var showingStruggleSheet = false
    @State private var awaitingPlayAfterBreak = false
    @State private var nextAction: ProgressiveNextAction = .none
    @State private var countsAsFreeSession = false
    @State private var shouldRequestReview = false
    
    @State private var selectedTime: Double = ProgressiveDuration.defaultTimeStart
    @State private var lastFocusDuration: Double = ProgressiveDuration.defaultTimeStart
    @State private var timer: Timer?
    @State var time: TimeInterval = 0
    @State private var isRunning: Bool = false
    @State private var isBreakTime: Bool = false
    
    // Accrue focus seconds locally; flush to SwiftData on session boundaries
    @State private var pendingFocusSeconds: TimeInterval = 0
    @State private var sessionStats: Statistics?
    @State private var didSetUp = false
    @State private var startReason: FocusPlanner.StartReason = .firstTime
    /// The block just finished, saved once the check-in says how it felt.
    @State private var finishedBlock: FocusSession?

    // Wall-clock anchor — recomputed each tick so Timer drift is impossible.
    @State private var startAnchor: Date?
    @State private var timeAtAnchor: TimeInterval = 0
    @State private var timerSecondsElapsed: Int = 0

    // Background timer state
    @State private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    @State private var backgroundTime: TimeInterval = 0
    @State private var backgroundStartDate: Date?
    
    private let startTimerTip = StartTimerTip()
    
    private var remainingMinutes: Double {
        time / 60
    }
    
    /// Manual dial wind can exceed the progressive auto-cap (25′), matching EditTask’s focus range.
    private var dialWindMaxMinutes: Int { 120 }
    
    private var statusLine: String {
        if awaitingPlayAfterBreak {
            return String(localized: "Break over · ready when you are")
        }
        if isBreakTime {
            return String(localized: "Break")
        }
        if !isRunning, time == selectedTime, let hint = startHint { return hint }
        let next = ProgressiveDuration.increased(lastFocusDuration)
        if next > lastFocusDuration {
            return String(localized: "Focus · building to \(ProgressiveDuration.minutesLabel(next))")
        }
        return String(localized: "Focus · \(ProgressiveDuration.minutesLabel(lastFocusDuration))")
    }
    
    /// Why the dial starts where it does.
    private var startHint: String? {
        switch startReason {
        case .firstTime: nil
        case .pickedUp: String(localized: "Picking up where you left off")
        case .easedBack: String(localized: "Welcome back · easing you in")
        case .dayPart(.morning): String(localized: "Your usual morning length")
        case .dayPart(.afternoon): String(localized: "Your usual afternoon length")
        case .dayPart(.evening): String(localized: "Your usual evening length")
        case .dayPart(.night): String(localized: "Your usual night length")
        }
    }

    var body: some View {
        TimerLayout(color: BrandColors.phaseColor(isBreak: isBreakTime)) { scale in
            VStack(spacing: verticalSizeClass == .compact ? 0 : 6) {
                Text(statusLine)
                    .font(.system(size: 17 * scale, weight: .semibold, design: .rounded))
                    .opacity(0.85)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                dialSection(scale: scale)
            }
        } controls: { scale in
            playPauseButton(scale: scale)
                .popoverTip(startTimerTip, arrowEdge: .top)
        } footer: { scale in
            TodayTrack(nextSeconds: isBreakTime ? lastFocusDuration : selectedTime)
                .scaleEffect(scale, anchor: .bottom)
                .padding(.bottom, 28 * scale)
        }
        .tomatoTitle("Progressive")
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if isRunning && !isBreakTime {
                    struggleButton
                }
                
                Menu {
                    Button {
                        alarmEnabled.toggle()
                        if !alarmEnabled {
                            AlarmPlayer.shared.stop()
                            SessionAlarmScheduler.cancel()
                        }
                    } label: {
                        Label(
                            alarmEnabled ? "Alarm Sound: On" : "Alarm Sound: Off",
                            systemImage: alarmEnabled
                                ? "bell.and.waves.left.and.right.fill"
                                : "bell.slash.fill"
                        )
                        .contentTransition(.symbolEffect(.replace))
                        .animation(.default, value: alarmEnabled)
                    }
                    
                    Button {
                        preventScreenLock.toggle()
                        UIApplication.shared.isIdleTimerDisabled = preventScreenLock
                    } label: {
                        Label(
                            preventScreenLock ? "Screen Always On" : "Screen Auto-Lock",
                            systemImage: preventScreenLock ? "sun.max.fill" : "moon.zzz.fill"
                        )
                        .contentTransition(.symbolEffect(.replace))
                        .animation(.default, value: preventScreenLock)
                    }
                    
                    Button {
                        allowTimerDialDrag.toggle()
                    } label: {
                        Label(
                            allowTimerDialDrag ? "Dial Drag: On" : "Dial Drag: Off",
                            systemImage: allowTimerDialDrag ? "hand.draw.fill" : "hand.draw"
                        )
                        .contentTransition(.symbolEffect(.replace))
                        .animation(.default, value: allowTimerDialDrag)
                    }
                    
                    if time != selectedTime || isRunning || isBreakTime || awaitingPlayAfterBreak {
                        Button(role: .destructive) {
                            resetTimer()
                        } label: {
                            Label("Reset Timer", systemImage: "arrow.counterclockwise")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
        }
        .sheet(isPresented: $showingFocusFeedback, onDismiss: applyPostFeedbackState) {
            FocusFeedbackSheet(
                currentFocusSeconds: lastFocusDuration,
                onFlow: { handleFlow() },
                onABitMuch: { handleABitMuch() },
                onNeedBreak: { handleNeedBreak() }
            )
            .presentationDetents([.height(376), .large])
        }
        .sheet(isPresented: $showingStruggleSheet) {
            StruggleSheet(
                onKeepGoing: { handleStruggleKeepGoing() },
                onShorten: { handleStruggleShorten() },
                onBreakNow: { handleStruggleBreakNow() }
            )
            .presentationDetents([.height(376), .large])
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = preventScreenLock
            // Switching tabs also lands here: a session in progress must survive it.
            if !didSetUp {
                didSetUp = true
                applyRecommendedStart()
                adoptSharedSessionIfNeeded()
                #if DEBUG
                // After the first layout, or the frozen clock catches views mid-animation.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { applyScreenshotState() }
                #endif
            }
            consumeWidgetPendingPlayIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .focusSessionDidStart)) { note in
            if note.object as? String != FocusSession.progressiveMode { yieldToOtherSession() }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            if isRunning {
                startBackgroundTimer()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            if isRunning {
                stopBackgroundTimer()
                updateTimerFromBackground()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .focusSessionRemoteToggle)) { _ in
            handleRemoteToggleIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchCompanionSnapshotDidUpdate)) { _ in
            adoptCompanionSnapshotIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .tomaTaskDeepLink)) { notification in
            guard let path = notification.userInfo?["path"] as? String else { return }
            switch path {
            case "pause":
                guard isRunning else { return }
                isRunning = false
                pauseTimer()
            case "play":
                startFromDeepLink()
            case "start":
                // Tab switch may remount this view; pending flag covers that race.
                WidgetDeepLink.pendingPlay = true
                startFromDeepLink()
            default:
                break
            }
        }
        .statusBarHidden(false)
    }
    
    // MARK: - Dial
    
    private func dialSection(scale: CGFloat) -> some View {
        PomodoroDialPicker(
            formattedTime: formattedTime(),
            remainingMinutes: remainingMinutes,
            maxMinutes: dialWindMaxMinutes,
            isInteractive: allowTimerDialDrag && !isRunning && !showingFocusFeedback && !showingStruggleSheet,
            onWind: { windDial(toMinutes: $0) },
            scale: scale
        )
    }
    
    // MARK: - Play / Pause
    
    private func playPauseButton(scale: CGFloat) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            awaitingPlayAfterBreak = false
            isRunning.toggle()
            if isRunning {
                startTimer()
            } else {
                pauseTimer()
            }
            startTimerTip.invalidate(reason: .actionPerformed)
        } label: {
            Image(systemName: isRunning ? "pause.circle.fill" : "play.circle.fill")
                .font(.system(size: verticalSizeClass == .compact ? 48 : 64 * scale))
                .foregroundStyle(.white.opacity(0.9))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .geometryGroup()
        .accessibilityLabel(isRunning ? "Pause" : "Start")
    }

    private func consumeWidgetPendingPlayIfNeeded() {
        guard WidgetDeepLink.consumePendingPlay() else { return }
        // Wait a beat so the tab transition finishes before starting.
        DispatchQueue.main.async {
            startFromDeepLink()
        }
    }

    private func startFromDeepLink() {
        guard !isRunning, !showingFocusFeedback, !showingStruggleSheet else { return }
        awaitingPlayAfterBreak = false
        isRunning = true
        startTimer()
        WidgetDeepLink.pendingPlay = false
    }

    private func toggleFromRemote() {
        if isRunning {
            pauseTimer()
        } else {
            startFromDeepLink()
        }
    }

    private func handleRemoteToggleIfNeeded() {
        let snapshot = SharedTimerStore.load()
        let ownsSession = isRunning || awaitingPlayAfterBreak || isBreakTime
        let progressiveIdle = !snapshot.isActive || snapshot.title == "Progressive" || snapshot.title == "Break"
        guard ownsSession || progressiveIdle else { return }
        FocusSessionRemote.markHandled()
        toggleFromRemote()
    }

    private func adoptSharedSessionIfNeeded() {
        let snapshot = SharedTimerStore.load()
        guard !snapshot.isActive || ["Progressive", "Break"].contains(snapshot.title) else { return }
        guard snapshot.isActive else {
            SharedTimerSync.publishIdle(phaseDuration: selectedTime)
            return
        }
        applySnapshot(snapshot, republish: false)
    }

    /// Adopts Watch / App Group Progressive state without echoing back over WatchConnectivity.
    private func adoptCompanionSnapshotIfNeeded() {
        let snapshot = SharedTimerStore.load()
        let progressiveTitles = ["Progressive", "Break"]
        guard !snapshot.isActive || progressiveTitles.contains(snapshot.title) else { return }

        if !snapshot.isActive {
            guard isRunning || awaitingPlayAfterBreak || showingFocusFeedback || time != selectedTime else { return }
            // Companion cleared the session (Watch stop / idle).
            SharedTimerSync.suppressWatchBroadcast = true
            defer { SharedTimerSync.suppressWatchBroadcast = false }
            startAnchor = nil
            flushFocusStats()
            isRunning = false
            timer?.invalidate()
            timer = nil
            LiveActivityManager.endAll()
            SessionAlarmScheduler.cancel()
            isBreakTime = false
            awaitingPlayAfterBreak = false
            showingFocusFeedback = false
            showingStruggleSheet = false
            time = snapshot.phaseDuration > 0 ? snapshot.phaseDuration : ProgressiveDuration.defaultTimeStart
            selectedTime = time
            lastFocusDuration = time
            return
        }

        applySnapshot(snapshot, republish: false)
    }

    private func applySnapshot(_ snapshot: SharedTimerStore.Snapshot, republish: Bool) {
        SharedTimerSync.suppressWatchBroadcast = !republish
        defer { SharedTimerSync.suppressWatchBroadcast = false }

        timer?.invalidate()
        timer = nil
        startAnchor = nil

        isBreakTime = snapshot.isBreak
        selectedTime = snapshot.phaseDuration
        if !snapshot.isBreak {
            lastFocusDuration = snapshot.phaseDuration
        }

        if snapshot.isRunning {
            time = snapshot.displayedRemaining
            guard time > 0 else { return }
            isRunning = true
            awaitingPlayAfterBreak = false
            startTimer(fromAdoption: true)
        } else {
            flushFocusStats()
            time = snapshot.remainingWhenPaused
            isRunning = false
            // Only "ready when you are" when the full phase is queued (e.g. after "A bit much").
            awaitingPlayAfterBreak = !snapshot.isBreak
                && snapshot.remainingWhenPaused > 0
                && snapshot.remainingWhenPaused >= snapshot.phaseDuration - 0.5
            if time > 0 {
                SessionAlarmScheduler.pause()
                LiveActivityManager.update(timeRemaining: time, isBreak: isBreakTime, isPaused: true)
            } else {
                SessionAlarmScheduler.cancel()
                LiveActivityManager.endAll()
            }
        }
    }
    
    private var struggleButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            pauseTimer()
            showingStruggleSheet = true
        } label: {
            Image(systemName: "exclamationmark.bubble")
                .foregroundStyle(.white.opacity(0.9))
        }
        .accessibilityLabel("I'm struggling")
    }
    
    func formattedTime() -> String {
        let displaySeconds = time > 0 ? Int(time.rounded(.up)) : 0
        let minutes = displaySeconds / 60
        let seconds = displaySeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    // MARK: - Feedback handlers
    
    private func handleFlow() {
        let next = ProgressiveDuration.increased(lastFocusDuration)
        saveFinishedBlock(feeling: .flow)
        lastFocusDuration = next
        selectedTime = next
        isBreakTime = false
        nextAction = .autoStart
        shouldRequestReview = ReviewPrompt.shouldRequestAfterPositiveMoment()
        showingFocusFeedback = false
    }
    
    private func handleABitMuch() {
        let next = ProgressiveDuration.decreased(lastFocusDuration)
        saveFinishedBlock(feeling: .tooMuch)
        lastFocusDuration = next
        selectedTime = next
        isBreakTime = false
        nextAction = .none
        showingFocusFeedback = false
    }
    
    private func handleNeedBreak() {
        saveFinishedBlock(feeling: .needBreak)
        let breakSeconds = ProgressiveDuration.breakDuration(forFocusSeconds: lastFocusDuration)
        selectedTime = breakSeconds
        isBreakTime = true
        nextAction = .autoStart
        showingFocusFeedback = false
    }
    
    private func applyPostFeedbackState() {
        // Swiped away without an answer: keep the block, unrated.
        saveFinishedBlock(feeling: nil)
        startReason = .firstTime
        time = selectedTime
        let shouldAutoStart = nextAction == .autoStart
        nextAction = .none
        
        if countsAsFreeSession {
            countsAsFreeSession = false
            freeSessionsUsed += 1
            // Last free block used: TabBarViewController swaps in the Pro paywall, so don't start another phase.
            if !ProgressiveTrial.hasRemaining(used: freeSessionsUsed) {
                shouldRequestReview = false
                return
            }
        }
        
        if shouldAutoStart {
            isRunning = true
            startTimer()
        }
        
        if shouldRequestReview {
            shouldRequestReview = false
            Task {
                try? await Task.sleep(for: .seconds(1))
                requestReview()
            }
        }
    }
    
    // MARK: - Struggle handlers
    
    private func handleStruggleKeepGoing() {
        showingStruggleSheet = false
        isRunning = true
        startTimer()
    }
    
    private func handleStruggleShorten() {
        time = ProgressiveDuration.shortenedRemaining(time)
        selectedTime = time
        SessionAlarmScheduler.cancel()
        showingStruggleSheet = false
        isRunning = true
        startTimer()
    }
    
    private func handleStruggleBreakNow() {
        let breakSeconds = ProgressiveDuration.breakDuration(forFocusSeconds: lastFocusDuration)
        selectedTime = breakSeconds
        time = breakSeconds
        isBreakTime = true
        SessionAlarmScheduler.cancel()
        showingStruggleSheet = false
        isRunning = true
        startTimer()
    }
    
    // MARK: - Stats
    
    private func ensureSessionStats() -> Statistics {
        if let sessionStats, Calendar.current.isDateInToday(sessionStats.date) {
            return sessionStats
        }
        let stats = Statistics.getDailyStats(from: Date(), context: modelContext)
        sessionStats = stats
        return stats
    }
    
    private func flushFocusStats() {
        guard pendingFocusSeconds > 0 else { return }
        let stats = ensureSessionStats()
        stats.totalFocusTime += pendingFocusSeconds
        pendingFocusSeconds = 0
        try? modelContext.save()
        SharedStatsSync.publish(using: modelContext)
    }
    
    // MARK: - Timer
    
    func startTimer(fromAdoption: Bool = false) {
        NotificationCenter.default.post(name: .focusSessionDidStart, object: FocusSession.progressiveMode)
        if !fromAdoption {
            let stats = ensureSessionStats()
            stats.timersStarted += 1
            try? modelContext.save()
        }
        
        LiveActivityManager.start(
            taskTitle: "",
            timeRemaining: time,
            phaseDuration: max(selectedTime, time),
            isBreak: isBreakTime
        )
        SharedTimerSync.publishRunning(
            title: isBreakTime ? "Break" : "Progressive",
            timeRemaining: time,
            phaseDuration: selectedTime,
            isBreak: isBreakTime
        )
        
        Task {
            if SessionAlarmScheduler.hasActiveAlarm {
                SessionAlarmScheduler.resume()
            } else {
                await SessionAlarmScheduler.schedule(
                    duration: time,
                    isBreak: isBreakTime,
                    title: isBreakTime ? "Break complete" : "Focus complete"
                )
            }
        }
        
        // Anchor to wall-clock so drift is zero regardless of run-loop delays.
        startAnchor = Date()
        timeAtAnchor = time
        timerSecondsElapsed = 0

        timer?.invalidate()
        let t = Timer(timeInterval: 0.1, repeats: true) { _ in
            guard let anchor = startAnchor else { return }

            let elapsed = Date().timeIntervalSince(anchor)
            let newTime = max(0, timeAtAnchor - elapsed)

            if !isBreakTime {
                let newSecondsElapsed = Int(min(elapsed, timeAtAnchor))
                let delta = newSecondsElapsed - timerSecondsElapsed
                if delta > 0 {
                    pendingFocusSeconds += TimeInterval(delta)
                    timerSecondsElapsed = newSecondsElapsed
                }
            }

            if newTime > 0 {
                time = newTime
            } else {
                time = 0
                handleTimerCompletion()
            }
        }
        // .common mode keeps ticking while the user interacts with the UI.
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
    
    private func handlePhaseCompletion() {
        if isBreakTime {
            // Break over: restore last focus duration, wait for play
            isBreakTime = false
            selectedTime = lastFocusDuration
            time = lastFocusDuration
            awaitingPlayAfterBreak = true
            isRunning = false
        } else {
            // Focus complete: ask how it felt
            awaitingPlayAfterBreak = false
            showingFocusFeedback = true
        }
    }
    
    func pauseTimer() {
        startAnchor = nil
        flushFocusStats()
        isRunning = false
        timer?.invalidate()
        
        if time > 0 {
            SessionAlarmScheduler.pause()
            LiveActivityManager.update(timeRemaining: time, isBreak: isBreakTime, isPaused: true)
            SharedTimerSync.publishPaused(
                title: isBreakTime ? "Break" : "Progressive",
                timeRemaining: time,
                phaseDuration: selectedTime,
                isBreak: isBreakTime
            )
        } else {
            LiveActivityManager.endAll()
            SharedTimerSync.publishIdle(phaseDuration: selectedTime)
        }
    }
    
    func resetTimer() {
        startAnchor = nil
        flushFocusStats()
        AlarmPlayer.shared.stop()
        SessionAlarmScheduler.cancel()
        isRunning = false
        timer?.invalidate()
        LiveActivityManager.endAll()
        
        isBreakTime = false
        awaitingPlayAfterBreak = false
        showingFocusFeedback = false
        showingStruggleSheet = false
        nextAction = .none
        countsAsFreeSession = false
        sessionStats = nil
        applyRecommendedStart()
        SharedTimerSync.publishIdle(phaseDuration: selectedTime)
    }

    // MARK: - Personal start

    /// Winds the dial to the length this person's history suggests.
    private func applyRecommendedStart() {
        let start = FocusPlanner.nextStart(from: FocusSession.recentBlocks(in: modelContext))
        time = start.seconds
        selectedTime = start.seconds
        lastFocusDuration = start.seconds
        startReason = start.reason
    }

    private func saveFinishedBlock(feeling: FocusFeeling?) {
        guard let finishedBlock else { return }
        finishedBlock.feeling = feeling?.rawValue ?? ""
        modelContext.insert(finishedBlock)
        try? modelContext.save()
        self.finishedBlock = nil
    }

    /// A Classic timer started: stop ticking and leave the Live Activity and alarm to it.
    private func yieldToOtherSession() {
        guard isRunning || time != selectedTime else { return }
        startAnchor = nil
        flushFocusStats()
        isRunning = false
        timer?.invalidate()
        timer = nil
        SessionAlarmScheduler.cancel()
    }

    #if DEBUG
    /// `-screenshotRemaining 754 -screenshotPhase 1080 [-screenshotCheckIn]` freezes the dial for captures.
    private func applyScreenshotState() {
        let defaults = UserDefaults.standard
        let remaining = defaults.double(forKey: "screenshotRemaining")
        guard remaining > 0 else { return }
        timer?.invalidate()
        startAnchor = nil
        isBreakTime = false
        selectedTime = defaults.double(forKey: "screenshotPhase")
        lastFocusDuration = selectedTime
        time = remaining
        isRunning = true
        if ProcessInfo.processInfo.arguments.contains("-screenshotCheckIn") {
            isRunning = false
            showingFocusFeedback = true
        }
        if ProcessInfo.processInfo.arguments.contains("-screenshotStruggle") {
            isRunning = false
            showingStruggleSheet = true
        }
    }
    #endif
    
    /// Winding the dial: sets remaining time. Dragging past the current phase (or the 25′ auto-cap) extends it.
    private func windDial(toMinutes minutes: Int) {
        guard !isRunning else { return }
        
        let capped = max(0, min(minutes, dialWindMaxMinutes))
        let newTime = TimeInterval(capped * 60)
        
        if newTime > selectedTime {
            selectedTime = newTime
            if !isBreakTime {
                lastFocusDuration = newTime
            }
        }
        
        awaitingPlayAfterBreak = false
        startReason = .firstTime
        time = newTime
        SessionAlarmScheduler.cancel()
        LiveActivityManager.endAll()
        
        if time > 0 {
            SharedTimerSync.publishPaused(
                title: isBreakTime ? "Break" : "Progressive",
                timeRemaining: time,
                phaseDuration: selectedTime,
                isBreak: isBreakTime
            )
        } else {
            SharedTimerSync.publishIdle(phaseDuration: max(selectedTime, ProgressiveDuration.defaultTimeStart))
        }
    }
    
    private func startBackgroundTimer() {
        backgroundStartDate = Date()
        backgroundTime = time
        
        backgroundTask = UIApplication.shared.beginBackgroundTask { [self] in
            endBackgroundTask()
        }
        
        SessionCompletionAlert.scheduleBackgroundNotification(after: time, isBreak: isBreakTime)
    }
    
    private func stopBackgroundTimer() {
        endBackgroundTask()
        SessionCompletionAlert.cancelPending()
    }
    
    private func endBackgroundTask() {
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
    }
    
    private func updateTimerFromBackground() {
        guard let startDate = backgroundStartDate else { return }
        
        let elapsedTime = Date().timeIntervalSince(startDate)
        if !isBreakTime {
            pendingFocusSeconds += min(elapsedTime, backgroundTime)
        }
        time = max(0, backgroundTime - elapsedTime)
        backgroundStartDate = nil
        // Re-anchor so the foreground timer resumes from the correct position.
        startAnchor = Date()
        timeAtAnchor = time
        timerSecondsElapsed = 0

        if time == 0 {
            handleTimerCompletion()
        } else {
            LiveActivityManager.update(timeRemaining: time, isBreak: isBreakTime, isPaused: false)
            SharedTimerSync.publishRunning(
                title: isBreakTime ? "Break" : "Progressive",
                timeRemaining: time,
                phaseDuration: selectedTime,
                isBreak: isBreakTime
            )
        }
    }
    
    /// Every phase that reaches zero ends here, in the foreground or after returning to the app.
    private func handleTimerCompletion() {
        // Read now: `handlePhaseCompletion` flips `isBreakTime` before the task runs.
        let finishedBreak = isBreakTime
        Task { @MainActor in
            SessionCompletionAlert.handleSessionFinished(isBreak: finishedBreak)
        }

        startAnchor = nil
        flushFocusStats()
        let stats = ensureSessionStats()
        stats.timersCompleted += 1
        try? modelContext.save()

        if !isBreakTime {
            ReviewPrompt.recordCompletedFocusBlock()
            countsAsFreeSession = store.purchasedSubscriptions.isEmpty
            finishedBlock = FocusSession(
                startedAt: Date().addingTimeInterval(-selectedTime),
                focusSeconds: selectedTime,
                mode: FocusSession.progressiveMode
            )
        }

        LiveActivityManager.endAll()
        SharedTimerSync.publishIdle(phaseDuration: selectedTime)
        isRunning = false
        timer?.invalidate()
        handlePhaseCompletion()
    }
}

extension ToolbarContent {
    /// Drops the iOS 26 glass capsule behind plain-text toolbar items.
    @ToolbarContentBuilder
    func hidingSharedBackground() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

// MARK: - Focus feedback

struct FocusFeedbackSheet: View {
    let currentFocusSeconds: Double
    let onFlow: () -> Void
    let onABitMuch: () -> Void
    let onNeedBreak: () -> Void
    
    private var flowNext: Double { ProgressiveDuration.increased(currentFocusSeconds) }
    private var shorterNext: Double { ProgressiveDuration.decreased(currentFocusSeconds) }
    private var breakNext: Double { ProgressiveDuration.breakDuration(forFocusSeconds: currentFocusSeconds) }
    
    var body: some View {
        ChoiceSheet(title: "How focused did you feel?") {
            ChoiceButton(
                title: "In the flow",
                subtitle: "\(ProgressiveDuration.minutesLabel(currentFocusSeconds)) → \(ProgressiveDuration.minutesLabel(flowNext)) · starts next",
                icon: "flame.fill",
                tint: BrandColors.tomatoRed,
                isPrimary: true,
                action: onFlow
            )
            ChoiceButton(
                title: "A bit much",
                subtitle: "\(ProgressiveDuration.minutesLabel(currentFocusSeconds)) → \(ProgressiveDuration.minutesLabel(shorterNext)) · tap play when ready",
                icon: "tortoise.fill",
                tint: .orange,
                action: onABitMuch
            )
            ChoiceButton(
                title: "Need a break",
                subtitle: "\(ProgressiveDuration.minutesLabel(breakNext)) break · starts next",
                icon: "cup.and.saucer.fill",
                tint: .green,
                action: onNeedBreak
            )
        }
    }
}

// MARK: - Struggle

struct StruggleSheet: View {
    let onKeepGoing: () -> Void
    let onShorten: () -> Void
    let onBreakNow: () -> Void
    
    var body: some View {
        ChoiceSheet(title: "Take a breath", message: "You're paused. What would help?") {
            ChoiceButton(
                title: "Keep going",
                subtitle: "Resume this focus block",
                icon: "play.fill",
                tint: BrandColors.tomatoRed,
                isPrimary: true,
                action: onKeepGoing
            )
            ChoiceButton(
                title: "Shorten remaining",
                subtitle: "Cut about a third, then resume",
                icon: "scissors",
                tint: .orange,
                action: onShorten
            )
            ChoiceButton(
                title: "Break now",
                subtitle: "Start a short break",
                icon: "cup.and.saucer.fill",
                tint: .green,
                action: onBreakNow
            )
        }
    }
}

// MARK: - Choices

/// A question with a few big answers, shown over the timer.
private struct ChoiceSheet<Choices: View>: View {
    let title: LocalizedStringKey
    var message: LocalizedStringKey?
    @ViewBuilder let choices: Choices

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                VStack(spacing: 4) {
                    Text(title)
                        .font(.title2.weight(.bold))
                    if let message {
                        Text(message)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.bottom, 10)

                choices
            }
            .fontDesign(.rounded)
            .frame(maxWidth: 500)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
            .padding(.top, 34)
            .padding(.bottom, 20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.systemBackground))
    }
}

private struct ChoiceButton: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let icon: String
    let tint: Color
    var isPrimary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(isPrimary ? tint : .white)
                    .frame(width: 46, height: 46)
                    .background(isPrimary ? .white : tint, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline.weight(.bold))
                    Text(subtitle)
                        .font(.subheadline.weight(.medium))
                        .opacity(isPrimary ? 0.9 : 0.65)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(14)
            .foregroundStyle(isPrimary ? .white : .primary)
            .background(isPrimary ? tint : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    TabView {
        Tab("Progressive", systemImage: "dial.medium") {
            NavigationStack {
                ProgressiveTimerView()
            }
        }
        
        Tab("Classic", systemImage: "timer") {
            NavigationStack {
                TaskView(task: TomaTask(title: "Deep Work", maxDuration: 25, pauseDuration: 5, repetition: 4))
            }
        }
    }
    .environment(Store())
    .task { try? Tips.configure([.displayFrequency(.immediate)]) }
}

extension Notification.Name {
    /// Posted when a focus session starts ticking; `object` is the `FocusSession` mode. Only one runs at a time.
    static let focusSessionDidStart = Notification.Name("focusSessionDidStart")
}
