//
//  FocusInsightCard.swift
//  TomaTask
//

import SwiftData
import SwiftUI

/// Weekly facts from the person's own sessions, with a suggestion worded by Apple Intelligence when available.
struct FocusInsightCard: View {
    @Query(sort: \FocusSession.startedAt) private var sessions: [FocusSession]
    @AppStorage("insightAdvice") private var cachedAdvice = ""
    @AppStorage("insightAdviceKey") private var cachedKey = ""

    private var facts: FocusPlanner.WeekFacts? {
        FocusPlanner.weekFacts(from: sessions.map(\.block))
    }

    var body: some View {
        if let facts {
            VStack(alignment: .leading, spacing: 16) {
                Label("Your focus pattern", systemImage: "sparkles")
                    .font(.headline)
                    .opacity(0.85)

                HStack(alignment: .top, spacing: 12) {
                    if let part = facts.bestPart {
                        fact(part.localizedName, label: Text("Best time"))
                    }
                    fact("\(facts.longestMinutes)′", label: Text("Longest block"))
                    if let flow = facts.flowPercent {
                        fact("\(flow)%", label: Text("In the flow"))
                    }
                }

                // The advice may arrive late, so room for three lines is kept from the start.
                let advice = cachedKey == key(for: facts) ? cachedAdvice : fallback(for: facts)
                Text(verbatim: advice)
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 66, alignment: .top)
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.4), value: advice)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .task(id: key(for: facts)) { await refreshAdvice(for: facts) }
        }
    }

    private func fact(_ value: String, label: Text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(.title.weight(.heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            label
                .font(.footnote.weight(.semibold))
                .opacity(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func fallback(for facts: FocusPlanner.WeekFacts) -> String {
        guard let part = facts.bestPart else { return "" }
        switch part {
        case .morning: return String(localized: "Mornings are your strongest time. Save your hardest task for then.")
        case .afternoon: return String(localized: "Afternoons are your strongest time. Save your hardest task for then.")
        case .evening: return String(localized: "Evenings are your strongest time. Save your hardest task for then.")
        case .night: return String(localized: "You focus most at night. Leave some time to wind down after.")
        }
    }

    /// Changes at most once a day, so the advice stays stable while blocks are added.
    private func key(for facts: FocusPlanner.WeekFacts) -> String {
        let day = Calendar.current.startOfDay(for: .now).timeIntervalSince1970
        return "\(Int(day))-\(Bundle.main.preferredLocalizations.first ?? "en")"
    }

    private func refreshAdvice(for facts: FocusPlanner.WeekFacts) async {
        let key = key(for: facts)
        guard cachedKey != key, let advice = try? await FocusCoach.weeklyAdvice(for: facts), !advice.isEmpty else { return }
        cachedAdvice = advice
        cachedKey = key
    }
}
