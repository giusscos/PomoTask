//
//  PlanTimerSheet.swift
//  TomaTask
//

import SwiftData
import SwiftUI

/// "What do you want to get done?" → a timer built by Apple Intelligence and the person's own focus history.
struct PlanTimerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var goal = ""
    @State private var plan: FocusCoach.Plan?
    @State private var failed = false
    @State private var planning: Task<Void, Never>?
    @FocusState private var goalFocused: Bool

    private var trimmedGoal: String { goal.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("What do you want to get done?")
                        .font(.title2.weight(.bold))

                    TextField("e.g. Study biology for 2 hours", text: $goal, axis: .vertical)
                        .lineLimit(2...5)
                        .focused($goalFocused)
                        .padding(16)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    if let plan {
                        planCard(plan)
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }

                    if failed {
                        Text("Couldn’t plan this one. Try describing it differently.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    if plan == nil {
                        Label("Planned on your device with Apple Intelligence. Nothing you type leaves it.", systemImage: "lock.fill")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .fontDesign(.rounded)
                .padding(20)
            }
            .safeAreaInset(edge: .bottom) { actionButton }
            .navigationTitle("Plan a Timer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
        }
        .tint(OnboardingStyle.tomatoRed)
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-fakeCoach") {
                goal = "Study for my biology exam, I have 2 hours"
                makePlan()
                return
            }
            #endif
            goalFocused = true
        }
        .onChange(of: goal) { if planning == nil { plan = nil } }
        .onDisappear { planning?.cancel() }
    }

    private func planCard(_ plan: FocusCoach.Plan) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.category.displayName)
                    .font(.subheadline.weight(.semibold))
                    .opacity(0.8)
                Text(plan.title)
                    .font(.title.weight(.heavy))
            }
            HStack(alignment: .top) {
                figure("\(plan.timer.focusMinutes)′", label: Text("Focus"))
                figure("\(plan.timer.breakMinutes)′", label: Text("Break"))
                figure("×\(plan.timer.rounds)", label: Text("Rounds"))
            }
            Label(plan.firstStep, systemImage: "arrow.turn.down.right")
                .font(.subheadline.weight(.medium))
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(OnboardingStyle.tomatoRed, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func figure(_ value: String, label: Text) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .monospacedDigit()
            label
                .font(.caption.weight(.semibold))
                .opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var actionButton: some View {
        Button {
            if let plan { save(plan) } else { makePlan() }
        } label: {
            Group {
                if planning != nil {
                    ProgressView().tint(.white)
                } else if plan != nil {
                    Text("Add Timer")
                } else {
                    Label("Plan It", systemImage: "sparkles")
                }
            }
            .font(.headline.weight(.bold))
            .fontDesign(.rounded)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(OnboardingStyle.tomatoRed, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(planning != nil || trimmedGoal.isEmpty)
        .opacity(trimmedGoal.isEmpty ? 0.5 : 1)
        .padding(20)
    }

    private func makePlan() {
        goalFocused = false
        failed = false
        let request = trimmedGoal
        let blocks = FocusSession.recentBlocks(in: modelContext)
        planning = Task {
            defer { planning = nil }
            do {
                let result = try await FocusCoach.plan(for: request, blocks: blocks)
                withAnimation(.spring(duration: 0.4)) { plan = result }
            } catch is CancellationError {
                return
            } catch {
                failed = true
            }
        }
    }

    private func save(_ plan: FocusCoach.Plan) {
        modelContext.insert(TomaTask(
            title: plan.title,
            maxDuration: plan.timer.focusMinutes,
            pauseDuration: plan.timer.breakMinutes,
            repetition: plan.timer.rounds,
            category: plan.category
        ))
        try? modelContext.save()
        dismiss()
    }
}
