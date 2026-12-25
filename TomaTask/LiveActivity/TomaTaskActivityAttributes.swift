//
//  TomaTaskActivityAttributes.swift
//  TomaTask
//

import ActivityKit
import Foundation

struct TomaTaskActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
        var isBreak: Bool
        var isPaused: Bool
        var timeRemainingWhenPaused: TimeInterval
        /// Whole length of the phase, for the progress bar.
        var phaseDuration: TimeInterval?
    }

    /// The Classic timer's name; empty for Progressive.
    var taskTitle: String
}
