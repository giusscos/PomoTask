//
//  FocusPlanner.swift
//  TomaTask
//

import Foundation

/// Turns focus history into the next block, a timer plan and weekly facts.
/// Plain arithmetic, so it works on every device; Apple Intelligence only adds wording on top.
enum FocusPlanner {
    struct Block: Equatable {
        var startedAt: Date
        var seconds: Double
        var isProgressive = true
        var feeling: FocusFeeling?
    }

    enum DayPart: String, CaseIterable {
        case morning, afternoon, evening, night

        init(date: Date, calendar: Calendar = .current) {
            switch calendar.component(.hour, from: date) {
            case 5..<12: self = .morning
            case 12..<17: self = .afternoon
            case 17..<22: self = .evening
            default: self = .night
            }
        }

        var localizedName: String {
            switch self {
            case .morning: String(localized: "Morning")
            case .afternoon: String(localized: "Afternoon")
            case .evening: String(localized: "Evening")
            case .night: String(localized: "Night")
            }
        }
    }

    enum StartReason: Equatable {
        case firstTime
        case pickedUp
        case easedBack
        case dayPart(DayPart)
    }

    struct Start: Equatable {
        var seconds: Double
        var reason: StartReason
    }

    // MARK: - Progressive start

    /// Where the next Progressive session should begin.
    static func nextStart(from blocks: [Block], now: Date = .now, calendar: Calendar = .current) -> Start {
        let history = blocks.filter(\.isProgressive).sorted { $0.startedAt < $1.startedAt }
        guard let last = history.last else {
            return Start(seconds: ProgressiveDuration.defaultTimeStart, reason: .firstTime)
        }

        let comfortable = last.feeling == .tooMuch
            ? ProgressiveDuration.decreased(last.seconds)
            : last.seconds

        // After a few days off, start two steps shorter.
        let daysAway = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: last.startedAt),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        if daysAway >= 3 {
            let eased = ProgressiveDuration.decreased(ProgressiveDuration.decreased(comfortable))
            return Start(seconds: clamp(eased), reason: .easedBack)
        }

        // On a new day, use what usually flows at this time of day.
        let part = DayPart(date: now, calendar: calendar)
        let flowing = history
            .filter { $0.feeling == .flow && DayPart(date: $0.startedAt, calendar: calendar) == part }
            .map(\.seconds)
            .sorted()
        if daysAway >= 1, flowing.count >= 3 {
            return Start(seconds: clamp(flowing[flowing.count / 2]), reason: .dayPart(part))
        }
        return Start(seconds: clamp(comfortable), reason: .pickedUp)
    }

    private static func clamp(_ seconds: Double) -> Double {
        let minutes = (seconds / 60).rounded()
        return min(max(minutes * 60, ProgressiveDuration.defaultTimeStart), ProgressiveDuration.maxSeconds)
    }

    // MARK: - Timer plan

    enum Effort {
        case light, steady, deep

        var baseMinutes: Int {
            switch self {
            case .light: 15
            case .steady: 25
            case .deep: 40
            }
        }
    }

    struct TimerPlan: Equatable {
        var focusMinutes: Int
        var breakMinutes: Int
        var rounds: Int

        var totalMinutes: Int { focusMinutes * rounds + breakMinutes * max(rounds - 1, 0) }
    }

    /// Focus, break and rounds that fit the available time and the length the person can hold today.
    static func timerPlan(effort: Effort, availableMinutes: Int?, blocks: [Block]) -> TimerPlan {
        var focus = effort.baseMinutes
        if let longest = blocks.filter({ $0.feeling != .tooMuch }).suffix(20).map(\.seconds).max() {
            let reachable = Int(longest / 60) + 5
            focus = min(focus, max(10, reachable / 5 * 5))
        }
        guard let availableMinutes, availableMinutes > 0 else {
            return TimerPlan(focusMinutes: focus, breakMinutes: breakMinutes(for: focus), rounds: 4)
        }
        if availableMinutes <= focus {
            return TimerPlan(focusMinutes: max(5, availableMinutes), breakMinutes: 3, rounds: 1)
        }
        let rest = breakMinutes(for: focus)
        let rounds = min(max((availableMinutes + rest) / (focus + rest), 1), 12)
        return TimerPlan(focusMinutes: focus, breakMinutes: rest, rounds: rounds)
    }

    private static func breakMinutes(for focus: Int) -> Int {
        max(3, Int((Double(focus) * 0.2).rounded()))
    }

    // MARK: - Weekly facts

    struct WeekFacts: Equatable {
        var blocks: Int
        var totalMinutes: Int
        var previousTotalMinutes: Int
        var longestMinutes: Int
        var bestPart: DayPart?
        var flowPercent: Int?
    }

    /// Facts about the last 7 days, or nil when there is too little to say something useful.
    static func weekFacts(from blocks: [Block], now: Date = .now, calendar: Calendar = .current) -> WeekFacts? {
        guard let weekAgo = calendar.date(byAdding: .day, value: -7, to: now),
              let twoWeeksAgo = calendar.date(byAdding: .day, value: -14, to: now) else { return nil }
        let week = blocks.filter { $0.startedAt > weekAgo && $0.startedAt <= now }
        guard week.count >= 3 else { return nil }
        let previous = blocks.filter { $0.startedAt > twoWeeksAgo && $0.startedAt <= weekAgo }

        let byPart = Dictionary(grouping: week) { DayPart(date: $0.startedAt, calendar: calendar) }
            .mapValues { $0.reduce(0) { $0 + $1.seconds } }
        let rated = week.compactMap(\.feeling)
        return WeekFacts(
            blocks: week.count,
            totalMinutes: minutes(week),
            previousTotalMinutes: minutes(previous),
            longestMinutes: Int((week.map(\.seconds).max() ?? 0) / 60),
            bestPart: DayPart.allCases.filter { byPart[$0] != nil }.max { byPart[$0]! < byPart[$1]! },
            flowPercent: rated.count >= 3 ? rated.filter { $0 == .flow }.count * 100 / rated.count : nil
        )
    }

    private static func minutes(_ blocks: [Block]) -> Int {
        Int(blocks.reduce(0) { $0 + $1.seconds } / 60)
    }
}
