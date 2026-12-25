//
//  OnboardingAdaptView.swift
//  TomaTask
//

import SwiftUI

struct OnboardingAdaptView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(ProgressiveDuration.goalMinutesKey) private var goalMinutes = 25
    
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)
            
            Group {
                if reduceMotion {
                    durationRow(active: 2)
                } else {
                    PhaseAnimator([0, 1, 2]) { active in
                        durationRow(active: active)
                    } animation: { _ in
                        .spring(duration: 0.5, bounce: 0.3).delay(0.8)
                    }
                }
            }
            .padding(.horizontal)
            
            Text("Start short. Grow with flow.")
                .font(.title.weight(.bold))
                .fontDesign(.rounded)
                .multilineTextAlignment(.center)
                .padding(.top, 36)
                .padding(.horizontal, 24)
                .onboardingPop(delay: 0.2)
            
            Text("Every focus block begins around 5 minutes. When you’re in the flow, the next block gets a little longer — up to the goal you choose.")
                .font(.body.weight(.medium))
                .fontDesign(.rounded)
                .multilineTextAlignment(.center)
                .opacity(0.8)
                .padding(.horizontal, 28)
                .padding(.top, 16)
                .onboardingPop(delay: 0.35)
            
            goalPicker
                .padding(.horizontal, 24)
                .padding(.top, 36)
                .onboardingPop(delay: 0.45)
            
            Spacer()
            
            NavigationLink {
                OnboardingCheckInView()
            } label: {
                OnboardingContinueButton(title: "Next")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .padding(.bottom, 36)
            .onboardingPop(delay: 0.5)
        }
        .onboardingChrome()
    }
    
    private var goalPicker: some View {
        VStack(spacing: 12) {
            Text("Focus goal")
                .font(.headline.weight(.bold))
            HStack(spacing: 8) {
                ForEach(ProgressiveDuration.goalChoices, id: \.self) { minutes in
                    let isSelected = minutes == goalMinutes
                    Button {
                        withAnimation(.snappy) { goalMinutes = minutes }
                    } label: {
                        Text(verbatim: "\(minutes)′")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(isSelected ? OnboardingStyle.tomatoRed : .white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(.white.opacity(isSelected ? 1 : 0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            Text("Change anytime in Settings")
                .font(.footnote.weight(.medium))
                .opacity(0.8)
        }
        .fontDesign(.rounded)
        .sensoryFeedback(.selection, trigger: goalMinutes)
    }
    
    /// About halfway to the goal, on a five-minute step.
    private var midwayMinutes: Int { (goalMinutes + 9) / 10 * 5 }
    
    /// From 5′ up to the chosen goal, with the current block lit.
    private func durationRow(active: Int) -> some View {
        HStack(spacing: 12) {
            durationChip("5′", isActive: active == 0, delay: 0.05)
            arrow(delay: 0.2)
            durationChip("\(midwayMinutes)′", isActive: active == 1, delay: 0.3)
            arrow(delay: 0.4)
            durationChip("\(goalMinutes)′", isActive: active == 2, delay: 0.5)
        }
    }
    
    private func arrow(delay: Double) -> some View {
        Image(systemName: "arrow.right")
            .font(.title3.weight(.bold))
            .opacity(0.7)
            .onboardingPop(delay: delay)
    }
    
    private func durationChip(_ label: String, isActive: Bool, delay: Double) -> some View {
        Text(verbatim: label)
            .contentTransition(.numericText())
            .frame(minWidth: 34)
            .font(.title2.weight(.bold))
            .fontDesign(.rounded)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(.white.opacity(isActive ? 0.35 : 0.2), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(isActive ? 1 : 0), lineWidth: 2.5)
            }
            .opacity(isActive ? 1 : 0.65)
            .scaleEffect(isActive ? 1.15 : 1)
            .onboardingPop(delay: delay)
    }
}

#Preview {
    NavigationStack {
        OnboardingAdaptView()
    }
}
