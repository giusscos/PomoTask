//
//  OnboardingLoops.swift
//  TomaTask
//

import SwiftUI

/// The app's dial, winding up and back. One clock drives the pointer and the dots, so they stay together.
struct OnboardingDialLoop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date.now

    private static let windUp = 3.2, hold = 0.5, windBack = 1.4, rest = 0.4

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            dial(at: reduceMotion ? 0 : Self.angle(after: context.date.timeIntervalSince(start)))
        }
        .frame(width: 124, height: 124)
        .accessibilityHidden(true)
    }

    private static func angle(after elapsed: TimeInterval) -> Double {
        let time = max(elapsed, 0).truncatingRemainder(dividingBy: windUp + hold + windBack + rest)
        let progress = time < windUp + hold
            ? ease(time / windUp)
            : 1 - ease((time - windUp - hold) / windBack)
        return -135 + 270 * progress
    }

    private static func ease(_ fraction: Double) -> Double {
        (1 - cos(.pi * min(max(fraction, 0), 1))) / 2
    }

    private func dial(at angle: Double) -> some View {
        ZStack {
            ForEach(0..<7, id: \.self) { index in
                let dot = Double(index) * 45 - 135
                Circle()
                    .frame(width: 11, height: 11)
                    .opacity(0.35 + 0.65 * min(max((angle - dot + 20) / 20, 0), 1))
                    .offset(y: -54)
                    .rotationEffect(.degrees(dot))
            }
            Circle()
                .frame(width: 74, height: 74)
                .overlay(alignment: .top) {
                    Capsule()
                        .fill(OnboardingStyle.tomatoRed)
                        .frame(width: 8, height: 32)
                        .padding(.top, 5)
                }
                .rotationEffect(.degrees(angle))
        }
        .transaction { $0.animation = nil }
    }
}

extension View {
    /// Repeats a symbol effect with a rest between plays. Still when Reduce Motion is on.
    func onboardingLoop<T: IndefiniteSymbolEffect & SymbolEffect>(_ effect: T, rest: Double) -> some View {
        modifier(OnboardingSymbolLoop(effect: effect, rest: rest))
    }
}

private struct OnboardingSymbolLoop<T: IndefiniteSymbolEffect & SymbolEffect>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let effect: T
    let rest: Double

    func body(content: Content) -> some View {
        content.symbolEffect(effect, options: .repeat(.periodic(delay: rest)), isActive: !reduceMotion)
    }
}
