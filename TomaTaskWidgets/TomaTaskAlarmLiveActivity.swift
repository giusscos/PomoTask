//
//  TomaTaskAlarmLiveActivity.swift
//  TomaTaskWidgets
//

import AlarmKit
import SwiftUI
import WidgetKit

@available(iOS 26.0, *)
struct TomaTaskAlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<TomaTaskAlarmMetadata>.self) { context in
            FocusActivityLockScreen(state: FocusActivityState(context))
        } dynamicIsland: { context in
            focusDynamicIsland(FocusActivityState(context))
        }
    }
}

@available(iOS 26.0, *)
private extension FocusActivityState {
    init(_ context: ActivityViewContext<AlarmAttributes<TomaTaskAlarmMetadata>>) {
        let clock: Clock = switch context.state.mode {
        case .countdown(let info):
            .running(min(info.fireDate.addingTimeInterval(-max(info.totalCountdownDuration, 1)), info.fireDate)...info.fireDate)
        case .paused(let info):
            .paused(
                remaining: max(0, info.totalCountdownDuration - info.previouslyElapsedDuration),
                total: info.totalCountdownDuration
            )
        default:
            .finished
        }
        let metadata = context.attributes.metadata
        self.init(isBreak: metadata?.isBreak == true, title: metadata?.title, clock: clock)
    }
}
