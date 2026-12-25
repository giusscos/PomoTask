//
//  TodayTrack.swift
//  TomaTask
//

import SwiftData
import SwiftUI

/// Today's focus blocks as growing dots, with the next one outlined.
struct TodayTrack: View {
    @Query private var sessions: [FocusSession]
    let nextSeconds: Double

    init(nextSeconds: Double) {
        self.nextSeconds = nextSeconds
        let today = Calendar.current.startOfDay(for: .now)
        _sessions = Query(
            filter: #Predicate { $0.startedAt >= today },
            sort: \FocusSession.startedAt
        )
    }

    private var totalMinutes: Int { Int(sessions.reduce(0) { $0 + $1.focusSeconds } / 60) }

    var body: some View {
        if !sessions.isEmpty {
            VStack(spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    ForEach(sessions.suffix(5)) { session in
                        dot(seconds: session.focusSeconds)
                            .background(.white, in: Circle())
                            .foregroundStyle(BrandColors.tomatoRed)
                    }
                    dot(seconds: nextSeconds)
                        .overlay(Circle().strokeBorder(.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [4, 4])))
                }
                Text("Today · \(StatisticsAggregator.formatFocusTime(Double(totalMinutes * 60)))")
                    .font(.footnote.weight(.semibold))
                    .opacity(0.8)
            }
            .fontDesign(.rounded)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Today · \(StatisticsAggregator.formatFocusTime(Double(totalMinutes * 60)))")
        }
    }

    private func dot(seconds: Double) -> some View {
        let minutes = Int((seconds / 60).rounded())
        let size = 30 + min(CGFloat(minutes), 60) * 0.7
        return Text(verbatim: "\(minutes)")
            .font(.system(size: 15, weight: .heavy))
            .monospacedDigit()
            .frame(width: size, height: size)
    }
}
