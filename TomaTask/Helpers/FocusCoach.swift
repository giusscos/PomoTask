//
//  FocusCoach.swift
//  TomaTask
//

import Foundation
import FoundationModels

/// On-device Apple Intelligence. The model reads what the person typed and words the advice;
/// `FocusPlanner` does all the maths. Nothing leaves the device.
enum FocusCoach {
    static var isAvailable: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fakeCoach") { return true }
        #endif
        guard #available(iOS 26.0, *) else { return false }
        let model = SystemLanguageModel.default
        return model.isAvailable && model.supportsLocale()
    }

    struct Plan: Equatable {
        var title: String
        var category: TomaTask.Category
        var timer: FocusPlanner.TimerPlan
        var firstStep: String
    }

    enum CoachError: Error { case unavailable }

    // MARK: - Plan a timer from a sentence

    static func plan(for goal: String, blocks: [FocusPlanner.Block]) async throws -> Plan {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fakeCoach") {
            return Plan(
                title: "Biology exam",
                category: .study,
                timer: FocusPlanner.timerPlan(effort: .steady, availableMinutes: 120, blocks: blocks),
                firstStep: "List the chapters you know least, then start with the hardest."
            )
        }
        #endif
        guard #available(iOS 26.0, *), isAvailable else { throw CoachError.unavailable }
        let session = LanguageModelSession {
            """
            You are a focus coach. The user describes something they want to get done. \
            Describe it as one focus task. Use 0 for availableMinutes unless the user says how much time they have; \
            convert hours to minutes. Write taskTitle and firstStep in \(languageName).
            """
        }
        let draft = try await session.respond(to: goal, generating: FocusTaskDraft.self).content
        return Plan(
            title: draft.taskTitle,
            category: draft.category.taskCategory,
            timer: FocusPlanner.timerPlan(
                effort: draft.effort.plannerEffort,
                availableMinutes: draft.availableMinutes > 0 ? draft.availableMinutes : nil,
                blocks: blocks
            ),
            firstStep: draft.firstStep
        )
    }

    // MARK: - Weekly advice

    static func weeklyAdvice(for facts: FocusPlanner.WeekFacts) async throws -> String {
        guard #available(iOS 26.0, *), isAvailable else { throw CoachError.unavailable }
        let session = LanguageModelSession {
            """
            You are a warm, plain-spoken focus coach. The user shares facts about their week. \
            Give one practical suggestion for next week in at most two short sentences. \
            Only use the facts given and never invent numbers. Write in \(languageName).
            """
        }
        var lines = [
            "Focus blocks this week: \(facts.blocks)",
            "Total focus: \(facts.totalMinutes) minutes, the week before: \(facts.previousTotalMinutes) minutes",
            "Longest block: \(facts.longestMinutes) minutes",
        ]
        if let part = facts.bestPart { lines.append("Most focus happens in the: \(part.rawValue)") }
        if let flow = facts.flowPercent { lines.append("Blocks that felt like flow: \(flow)%") }
        return try await session.respond(to: lines.joined(separator: "\n")).content
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static var languageName: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale(identifier: "en").localizedString(forIdentifier: code) ?? "English"
    }
}

@available(iOS 26.0, *)
@Generable
private struct FocusTaskDraft {
    @Guide(description: "Two to four words naming the task")
    var taskTitle: String
    var category: DraftCategory
    @Guide(description: "How mentally demanding the task is")
    var effort: DraftEffort
    @Guide(description: "Minutes the user says they have, or 0", .range(0...720))
    var availableMinutes: Int
    @Guide(description: "One short sentence with a concrete first step for this task")
    var firstStep: String
}

@available(iOS 26.0, *)
@Generable
private enum DraftCategory {
    case work, study, home, money

    var taskCategory: TomaTask.Category {
        switch self {
        case .work: .work
        case .study: .study
        case .home: .home
        case .money: .wealth
        }
    }
}

@available(iOS 26.0, *)
@Generable
private enum DraftEffort {
    case light, steady, deep

    var plannerEffort: FocusPlanner.Effort {
        switch self {
        case .light: .light
        case .steady: .steady
        case .deep: .deep
        }
    }
}
