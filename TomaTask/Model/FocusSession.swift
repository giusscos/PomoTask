//
//  FocusSession.swift
//  TomaTask
//

import Foundation
import SwiftData

/// How a focus block felt, from the Progressive check-in.
enum FocusFeeling: String, Codable {
    case flow
    case tooMuch
    case needBreak
}

/// One finished focus block. Daily totals live in `Statistics`; this keeps the detail
/// (time of day, length, feeling) that tailors the next block to the person.
/// Every property has a default because the store syncs through CloudKit.
@Model
class FocusSession {
    var startedAt: Date = Date()
    var focusSeconds: Double = 0
    /// "progressive" or "classic".
    var mode: String = "progressive"
    /// `FocusFeeling` raw value, empty when the person wasn't asked.
    var feeling: String = ""
    var title: String = ""

    init(startedAt: Date, focusSeconds: Double, mode: String, feeling: FocusFeeling? = nil, title: String = "") {
        self.startedAt = startedAt
        self.focusSeconds = focusSeconds
        self.mode = mode
        self.feeling = feeling?.rawValue ?? ""
        self.title = title
    }

    static let progressiveMode = "progressive"
    static let classicMode = "classic"

    /// Blocks from the last 60 days, oldest first.
    static func recentBlocks(in context: ModelContext, now: Date = .now) -> [FocusPlanner.Block] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -60, to: now) ?? .distantPast
        let descriptor = FetchDescriptor<FocusSession>(
            predicate: #Predicate { $0.startedAt >= cutoff },
            sortBy: [SortDescriptor(\.startedAt)]
        )
        return ((try? context.fetch(descriptor)) ?? []).map(\.block)
    }

    var block: FocusPlanner.Block {
        FocusPlanner.Block(
            startedAt: startedAt,
            seconds: focusSeconds,
            isProgressive: mode == Self.progressiveMode,
            feeling: FocusFeeling(rawValue: feeling)
        )
    }
}
