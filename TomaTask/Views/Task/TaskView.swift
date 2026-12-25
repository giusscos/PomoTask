//
//  TaskView.swift
//  TomaTask
//

import SwiftData
import SwiftUI
import StoreKit
import TipKit

struct StartTimerTip: Tip {
    /// Set by TabBarViewController so the tip never pops over onboarding or What's New.
    @Parameter(.transient) static var isOnboardingComplete: Bool = false
    
    var rules: [Rule] {
        #Rule(Self.$isOnboardingComplete) { $0 == true }
    }
    
    var title: Text { Text("Start your session") }
    var message: Text? { Text("Tap play to start. While paused, drag the dial to wind or reset time.") }
    var image: Image? { Image(systemName: "timer") }
}

/// Minimal tomato-timer session: fixed red field, centered dial, dedicated play/pause button.
struct TaskView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(Store.self) private var store
    
    @State var task: TomaTask
    @State private var engine: SessionTimerEngine
    
    @AppStorage(SessionAlertStorage.alarmEnabled) private var alarmEnabled = true
    @AppStorage("preventScreenLock") private var preventScreenLock = true
    @AppStorage("allowTimerDialDrag") private var allowTimerDialDrag = true
    
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.requestReview) private var requestReview
    
    private let startTimerTip = StartTimerTip()

    init(task: TomaTask) {
        _task = State(initialValue: task)
        _engine = State(initialValue: ClassicSessions.shared.engine(for: task))
    }
    
    var body: some View {
        TimerLayout(color: BrandColors.phaseColor(isBreak: engine.isBreak)) { scale in
            VStack(spacing: verticalSizeClass == .compact ? 0 : 6) {
                header(scale: scale)
                    .padding(.horizontal, 16)
                dialSection(scale: scale)
            }
        } controls: { scale in
            playPauseButton(scale: scale)
                .popoverTip(startTimerTip, arrowEdge: .top)
        } footer: { _ in
            EmptyView()
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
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

                    if engine.hasProgress {
                        Button(role: .destructive) {
                            engine.stop()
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
        .onAppear {
            engine.configure(
                task: task,
                modelContext: modelContext,
                useSolidFill: false
            )
            UIApplication.shared.isIdleTimerDisabled = preventScreenLock
        }
        .onChange(of: engine.isComplete) { _, isComplete in
            guard isComplete else { return }
            ReviewPrompt.recordCompletedFocusBlock()
            if ReviewPrompt.shouldRequestAfterPositiveMoment() {
                Task {
                    try? await Task.sleep(for: .seconds(1))
                    requestReview()
                }
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .tomaTaskDeepLink)) { notification in
            guard let path = notification.userInfo?["path"] as? String else { return }
            switch path {
            case "pause":
                engine.handleDeepLinkPause()
            case "play":
                engine.handleDeepLinkPlay()
            default:
                break
            }
        }
        .statusBarHidden(false)
    }
    
    /// Sits above the time, clear of the stem.
    private func header(scale: CGFloat) -> some View {
        VStack(spacing: 2) {
            if engine.isComplete {
                Text("Done")
                    .font(.system(size: 22 * scale, weight: .bold, design: .rounded))
            } else {
                Text(task.title.isEmpty ? "Pomodoro" : task.title)
                    .font(.system(size: 22 * scale, weight: .bold, design: .rounded))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(engine.isBreak ? "Break" : "Focus")
                    Text("\(engine.repetition)/\(task.repetition)")
                        .monospacedDigit()
                }
                .font(.system(size: 17 * scale, weight: .semibold, design: .rounded))
                .opacity(0.85)
            }
        }
        .fontDesign(.rounded)
    }

    // MARK: - Dial
    
    private func dialSection(scale: CGFloat) -> some View {
        PomodoroDialPicker(
            formattedTime: engine.formattedTime,
            remainingMinutes: engine.remainingMinutes,
            maxMinutes: engine.phaseDurationMinutes,
            isInteractive: allowTimerDialDrag && !engine.isRunning,
            onWind: { engine.windDial(toMinutes: $0) },
            scale: scale
        )
    }
    
    // MARK: - Play / Pause
    
    private func playPauseButton(scale: CGFloat) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            engine.togglePlayPause()
            startTimerTip.invalidate(reason: .actionPerformed)
        } label: {
            Image(systemName: engine.isRunning ? "pause.circle.fill" : "play.circle.fill")
                .font(.system(size: verticalSizeClass == .compact ? 48 : 64 * scale))
                .foregroundStyle(.white.opacity(0.9))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(engine.isRunning ? "Pause" : "Start")
    }
}

#Preview {
    TabView {
        Tab("Classic", systemImage: "timer") {
            NavigationStack {
                TaskView(task: TomaTask(title: "Deep Work", maxDuration: 25, pauseDuration: 5, repetition: 4))
            }
        }
        
        Tab("Progressive", systemImage: "dial.medium") {
            NavigationStack {
                ProgressiveTimerView()
            }
        }
    }
    .environment(Store())
    .task { try? Tips.configure([.displayFrequency(.immediate)]) }
}
