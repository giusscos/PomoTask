//
//  WeekBars.swift
//  TomaTask
//

import SwiftUI

/// This week as seven bars. Tap a day, or press and slide across, to read it in the headline above.
struct WeekBars: View {
    let days: [(date: Date, seconds: TimeInterval)]
    @Binding var selectedDay: Date?

    @Environment(\.tomatoPageHeight) private var pageHeight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasGrown = false
    @State private var width: CGFloat = 1

    private let calendar = Calendar.current

    private var barHeight: CGFloat {
        guard let pageHeight else { return 168 }
        if TomatoArrangement(pageHeight: pageHeight) == .tall { return 400 }
        return min(max(pageHeight * 0.2, 120), 280)
    }

    private var peak: TimeInterval { max(days.map(\.seconds).max() ?? 0, 60) }

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(days, id: \.date) { day in
                bar(date: day.date, seconds: day.seconds)
            }
        }
        .contentShape(Rectangle())
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .gesture(SpatialTapGesture().onEnded { tap in
            guard let day = day(at: tap.location.x) else { return }
            select(day == selectedDay ? nil : day)
        })
        .gesture(PressAndSlide { x in
            if let day = day(at: x) { select(day) }
        })
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.75)) { hasGrown = true }
        }
        .sensoryFeedback(.selection, trigger: selectedDay)
    }

    private func bar(date: Date, seconds: TimeInterval) -> some View {
        let isSelected = selectedDay == date
        let isDimmed = selectedDay != nil && !isSelected
        let isToday = calendar.isDateInToday(date)
        let height = max(10, barHeight * (hasGrown ? seconds / peak : 0))

        return VStack(spacing: 10) {
            ZStack(alignment: .bottom) {
                Color.clear
                Capsule()
                    .fill(.white.opacity(seconds > 0 ? (isDimmed ? 0.35 : 1) : 0.25))
                    .frame(maxWidth: 44)
                    .frame(height: height)
            }
            .frame(height: barHeight)

            Text(verbatim: date.formatted(.dateTime.weekday(.narrow)))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(isToday ? BrandColors.tomatoRed : .white.opacity(isDimmed ? 0.5 : 0.85))
                .frame(width: 28, height: 28)
                .background(.white.opacity(isToday ? (isDimmed ? 0.5 : 1) : 0), in: Circle())
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: date.formatted(.dateTime.weekday(.wide).day().month(.wide))))
        .accessibilityValue(Text(verbatim: StatisticsAggregator.formatFocusTime(seconds)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { select(isSelected ? nil : date) }
    }

    private func day(at x: CGFloat) -> Date? {
        guard !days.isEmpty else { return nil }
        let isRightToLeft = Locale.current.language.characterDirection == .rightToLeft
        let index = min(max(Int(x / width * CGFloat(days.count)), 0), days.count - 1)
        return days[isRightToLeft ? days.count - 1 - index : index].date
    }

    private func select(_ day: Date?) {
        guard day != selectedDay else { return }
        withAnimation(.snappy(duration: 0.25)) { selectedDay = day }
    }
}

/// A short press, then sliding. UIKit's recognizer fails on a plain swipe, so the page still scrolls
/// from here; SwiftUI's sequenced press and drag holds the scroll back.
private struct PressAndSlide: UIGestureRecognizerRepresentable {
    let onMove: (CGFloat) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0.16
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        guard recognizer.state == .began || recognizer.state == .changed else { return }
        onMove(context.converter.localLocation.x)
    }
}
