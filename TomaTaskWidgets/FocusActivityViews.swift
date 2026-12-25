//
//  FocusActivityViews.swift
//  TomaTaskWidgets
//

import AppIntents
import SwiftUI
import WidgetKit

/// What a running session looks like, whether AlarmKit or the app itself drives the Live Activity.
struct FocusActivityState {
    enum Clock {
        case running(ClosedRange<Date>)
        case paused(remaining: TimeInterval, total: TimeInterval)
        case finished
    }

    let isBreak: Bool
    /// The Classic timer's name, when there is one.
    let title: String?
    let clock: Clock

    var color: Color { BrandColors.phaseColor(isBreak: isBreak) }

    /// Bright enough for a thin ring on the black Dynamic Island.
    var ringColor: Color { Color(red: 1, green: 0.32, blue: 0.29) }

    var isPaused: Bool {
        if case .paused = clock { true } else { false }
    }

    var isFinished: Bool {
        if case .finished = clock { true } else { false }
    }

    var label: Text {
        switch clock {
        case .finished: Text("Time’s up")
        case .paused: Text("Paused")
        case .running:
            if isBreak { Text("Break") } else if let title, !title.isEmpty { Text(verbatim: title) } else { Text("Focus") }
        }
    }
}

/// Time left, counting down on its own.
struct FocusActivityTime: View {
    let state: FocusActivityState

    var body: some View {
        switch state.clock {
        case .running(let interval):
            Text(timerInterval: interval, countsDown: true, showsHours: false)
        case .paused(let remaining, _):
            // Unpadded, like the running countdown: 3:30, not 03:30.
            Text(Duration.seconds(remaining), format: .time(pattern: .minuteSecond))
        case .finished:
            Text(verbatim: "0:00")
        }
    }
}

/// Fills up as the block goes on, without needing updates from the app.
struct FocusActivityBar: View {
    let state: FocusActivityState

    var body: some View {
        Group {
            switch state.clock {
            case .running(let interval):
                ProgressView(timerInterval: interval, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
            case .paused(let remaining, let total):
                ProgressView(value: min(max(1 - remaining / max(total, 1), 0), 1))
            case .finished:
                ProgressView(value: 1)
            }
        }
        .progressViewStyle(.linear)
        .accessibilityHidden(true)
    }
}

/// The tomato inside a ring that empties: the whole session at Dynamic Island size.
struct FocusActivityRing: View {
    let state: FocusActivityState

    var body: some View {
        ZStack {
            Circle()
                .fill(BrandColors.tomatoRed)
                .padding(4)
            Group {
                switch state.clock {
                case .running(let interval):
                    ProgressView(timerInterval: interval, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                case .paused(let remaining, let total):
                    ProgressView(value: min(max(remaining / max(total, 1), 0), 1))
                case .finished:
                    ProgressView(value: 0)
                }
            }
            .progressViewStyle(.circular)
            .tint(state.ringColor)

            if state.isPaused {
                Image(systemName: "pause.fill")
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(.white)
            } else {
                Image("tomato_stem")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 14)
                    .brightness(0.15)
                    .offset(y: -2)
            }
        }
        .frame(width: 24, height: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.label)
    }
}

/// The app's round play button.
struct FocusActivityButton: View {
    let state: FocusActivityState
    let size: CGFloat

    var body: some View {
        if !state.isFinished {
            Button(intent: ToggleFocusTimerIntent()) {
                Image(systemName: state.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(state.color)
                    .frame(width: size, height: size)
                    .background(.white, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(state.isPaused ? Text("Play") : Text("Pause"))
        }
    }
}

/// Lock Screen and StandBy.
struct FocusActivityLockScreen: View {
    let state: FocusActivityState
    /// StandBy shows this full screen, where the stem would float in the middle.
    @Environment(\.isActivityFullscreen) private var isFullscreen

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    state.label
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .opacity(0.85)
                        .lineLimit(1)
                    FocusActivityTime(state: state)
                        .font(.system(size: 52, weight: .heavy, design: .rounded).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
                FocusActivityButton(state: state, size: 56)
                    .padding(.bottom, 4)
            }
            FocusActivityBar(state: state)
                .tint(.white)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, isFullscreen ? 16 : 26)
        .padding(.bottom, 18)
        .background(alignment: .top) {
            if !isFullscreen {
                Image("tomato_stem")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 150)
                    .offset(y: -44)
                    .accessibilityHidden(true)
            }
        }
        .activityBackgroundTint(state.color)
        .activitySystemActionForegroundColor(.white)
    }
}

/// Both Live Activities share one Dynamic Island.
func focusDynamicIsland(_ state: FocusActivityState) -> DynamicIsland {
    DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
            VStack(alignment: .leading, spacing: 0) {
                state.label
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
                FocusActivityTime(state: state)
                    .font(.system(size: 44, weight: .heavy, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.leading, 6)
        }
        DynamicIslandExpandedRegion(.trailing) {
            FocusActivityButton(state: state, size: 52)
                .frame(maxHeight: .infinity)
                .padding(.trailing, 6)
        }
        DynamicIslandExpandedRegion(.bottom) {
            FocusActivityBar(state: state)
                .tint(state.ringColor)
                .padding(.horizontal, 6)
                .padding(.top, 8)
        }
    } compactLeading: {
        FocusActivityRing(state: state)
    } compactTrailing: {
        FocusActivityTime(state: state)
            .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(.white)
            .multilineTextAlignment(.trailing)
            .frame(width: 46, alignment: .trailing)
    } minimal: {
        FocusActivityRing(state: state)
    }
    .widgetURL(URL(string: "tomatask://timer"))
    .keylineTint(state.ringColor)
}
