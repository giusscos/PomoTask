//
//  TomaTaskLiveActivity.swift
//  TomaTaskWidgets
//

import ActivityKit
import SwiftUI
import WidgetKit

/// Used when alarms are off or unavailable; otherwise AlarmKit shows `TomaTaskAlarmLiveActivity`.
struct TomaTaskLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TomaTaskActivityAttributes.self) { context in
            FocusActivityLockScreen(state: FocusActivityState(context))
        } dynamicIsland: { context in
            focusDynamicIsland(FocusActivityState(context))
        }
    }
}

private extension FocusActivityState {
    init(_ context: ActivityViewContext<TomaTaskActivityAttributes>) {
        let state = context.state
        let total = max(state.phaseDuration ?? state.timeRemainingWhenPaused, 1)
        let clock: Clock = if state.isPaused {
            .paused(remaining: state.timeRemainingWhenPaused, total: total)
        } else if context.isStale || state.endDate <= .now {
            .finished
        } else {
            .running(state.endDate.addingTimeInterval(-total)...state.endDate)
        }
        self.init(isBreak: state.isBreak, title: context.attributes.taskTitle, clock: clock)
    }
}
