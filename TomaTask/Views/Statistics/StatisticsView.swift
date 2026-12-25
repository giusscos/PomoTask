import SwiftData
import SwiftUI

struct StatisticsView: View {
    @Environment(Store.self) private var store
    @Query private var statistics: [Statistics]
    @Query(sort: \FocusSession.startedAt) private var sessions: [FocusSession]

    @State private var displayedMonth = Date()
    /// Day picked on the week bars; the headline reads it out.
    @State private var weekDay: Date?
    /// Day picked on the calendar; the calendar's own readout shows it.
    @State private var calendarDay: Date?
    @State private var showingPaywall = false

    private let calendar = Calendar.current

    private var isSubscribed: Bool {
        Store.bypassPaywall || !store.purchasedSubscriptions.isEmpty
    }

    var body: some View {
        let focusByDay = StatisticsAggregator.dailyFocusMap(from: statistics)
        let dayTotals = StatisticsAggregator.dailyTotals(from: statistics)
        let week = weekDays(focusByDay)

        TomatoPage {
            headline(week: week, focusByDay: focusByDay, dayTotals: dayTotals)
                .frame(maxWidth: .infinity, alignment: .leading)
            WeekBars(days: week, selectedDay: $weekDay)
            if isSubscribed {
                TomatoPart(arrangements: [.sideBySide]) { FocusInsightCard() }
            }
        } trailing: {
            // This week is free; the calendar, records and insights are Pro.
            if isSubscribed {
                TomatoSplashCalendarView(
                    focusByDay: focusByDay,
                    dayTotals: dayTotals,
                    displayedMonth: $displayedMonth,
                    selectedDay: $calendarDay
                )
                // Below the calendar when stacked, so late advice can't move it while tomatoes fly.
                TomatoPart(arrangements: [.stacked, .tall]) { FocusInsightCard() }
            } else {
                lockedCalendar
            }
        }
        .tomatoNavigation("Statistics")
        .onAppear { SharedStatsSync.publish(from: statistics) }
        .sheet(isPresented: $showingPaywall) { SubscriptionStoreContentView() }
    }

    private func weekDays(_ focusByDay: [Date: TimeInterval]) -> [(date: Date, seconds: TimeInterval)] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start else { return [] }
        return (0..<7).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let key = calendar.startOfDay(for: day)
            return (key, focusByDay[key] ?? 0)
        }
    }

    // MARK: - Headline

    private func headline(
        week: [(date: Date, seconds: TimeInterval)],
        focusByDay: [Date: TimeInterval],
        dayTotals: [Date: StatisticsAggregator.DayTotal]
    ) -> some View {
        let seconds = weekDay.map { focusByDay[$0] ?? 0 } ?? week.reduce(0) { $0 + $1.seconds }

        return VStack(alignment: .leading, spacing: 2) {
            Group {
                if let weekDay {
                    Text(verbatim: weekDay.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                } else {
                    Text("This week")
                }
            }
            .font(.headline)
            .opacity(0.85)

            Text(verbatim: StatisticsAggregator.formatFocusTime(seconds))
                .font(.system(size: 64, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            // Fixed height: the day's blocks replace the streak without moving the bars.
            Group {
                if let weekDay {
                    dayDetail(weekDay, total: dayTotals[weekDay])
                } else {
                    streak(focusByDay)
                }
            }
            .frame(height: 56)
        }
        .accessibilityElement(children: .combine)
    }

    private func streak(_ focusByDay: [Date: TimeInterval]) -> some View {
        HStack(spacing: 8) {
            Label("\(StatisticsAggregator.currentStreak(focusByDay: focusByDay))-day streak", systemImage: "flame.fill")
                .foregroundStyle(BrandColors.tomatoRed)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.white, in: Capsule())
            Text("Best run \(StatisticsAggregator.longestStreak(focusByDay: focusByDay))")
                .opacity(0.85)
        }
        .font(.subheadline.weight(.bold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    /// The day's blocks as the timer draws them, or its count when only totals were kept.
    @ViewBuilder
    private func dayDetail(_ day: Date, total: StatisticsAggregator.DayTotal?) -> some View {
        let blocks = sessions.filter { calendar.isDate($0.startedAt, inSameDayAs: day) }.suffix(6)
        if blocks.isEmpty {
            HStack(spacing: 6) {
                Text("Timers completed")
                Text(verbatim: "\(total?.timersCompleted ?? 0)")
            }
            .font(.subheadline.weight(.bold))
            .opacity(0.85)
        } else {
            HStack(spacing: 6) {
                ForEach(blocks) { block in
                    let minutes = Int((block.focusSeconds / 60).rounded())
                    let size = 30 + min(CGFloat(minutes), 60) * 0.4
                    Text(verbatim: "\(minutes)")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(BrandColors.tomatoRed)
                        .frame(width: size, height: size)
                        .background(.white, in: Circle())
                }
            }
            .transition(.scale(scale: 0.8, anchor: .leading).combined(with: .opacity))
        }
    }

    // MARK: - Free

    private var lockedCalendar: some View {
        VStack(spacing: 18) {
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { index in
                    LiquidTomatoSplash(
                        seed: UInt64(index * 7 + 3),
                        color: StatisticsAggregator.splashColor(intensity: 0.3 + Double(index) * 0.18),
                        size: 30 + CGFloat(index) * 7
                    )
                }
            }
            .frame(height: 84)
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text("Tomato splash calendar")
                    .font(.title2.weight(.heavy))
                Text("See every focus day as a tomato hit — streaks, heat, and a stage full of smashed tomatoes. Unlock with Progressive Pro.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Color.primary)

            Button { showingPaywall = true } label: {
                Text("Upgrade to Pro")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(BrandColors.tomatoRed, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(22)
        .background(StatisticsAggregator.stageFloor, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
    }
}

#Preview {
    NavigationStack {
        StatisticsView()
            .environment(Store())
    }
}
