//
//  ProgressiveLockedView.swift
//  TomaTask
//

import SwiftUI

struct ProgressiveLockedView: View {
    @Environment(Store.self) private var store
    @State private var showingPaywall = false
    
    var body: some View {
        GeometryReader { geo in
            let stemWidth = TimerScale.stemWidth(in: geo.size)
            ZStack(alignment: .top) {
                BrandColors.tomatoRed.ignoresSafeArea()

                PomodoroStemView()
                    .frame(width: stemWidth)
                    .offset(y: -stemWidth * 0.32)
                    .allowsHitTesting(false)
                    .ignoresSafeArea(edges: .top)

                VStack(spacing: 20) {
                    Text("Progressive Timer")
                        .font(.system(size: 38, weight: .heavy))
                        .minimumScaleFactor(0.7)
                    Text("You’ve used your \(ProgressiveTrial.freeSessionLimit) free Progressive sessions. Unlock Pro to keep growing your focus.")
                        .font(.body.weight(.semibold))
                        .opacity(0.85)
                    Button { showingPaywall = true } label: { TomatoCapsuleLabel(title: "Upgrade to Pro") }
                        .buttonStyle(.plain)
                        .padding(.top, 8)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clearOfFold()
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(.white)
        .tomatoTitle("Progressive")
        .sheet(isPresented: $showingPaywall) {
            SubscriptionStoreContentView(context: .trialEnded)
        }
    }
}

#Preview {
    NavigationStack {
        ProgressiveLockedView()
    }
    .environment(Store())
}
