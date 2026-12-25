//
//  ClassicTabView.swift
//  TomaTask
//

import SwiftData
import SwiftUI

/// Classic tab root: a single stack on compact width, list + timer side by side on
/// regular width (iPhone Duo inner display, iPad).
struct ClassicTabView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @Query private var tomaTasks: [TomaTask]

    @State private var openedTaskID: PersistentIdentifier?

    private var openedTask: TomaTask? {
        tomaTasks.first { $0.persistentModelID == openedTaskID }
    }

    private func openDefaultTask() {
        guard openedTask == nil else { return }
        let running = tomaTasks.first { $0.persistentModelID == ClassicSessions.shared.taskID }
        openedTaskID = (running ?? tomaTasks.first)?.persistentModelID
    }

    var body: some View {
        if horizontalSizeClass == .regular {
            GeometryReader { geo in
                split(fold: geo.fold.flatMap { $0.isVertical ? $0 : nil })
            }
        } else {
            NavigationStack {
                TomaTasksList()
            }
        }
    }

    /// With an iPhone Duo half open the list ends where the fold begins.
    private func split(fold: Fold?) -> some View {
        NavigationSplitView {
            TomaTasksList(openedTaskID: $openedTaskID)
                // Opaque, or the red timer beside it tints the whole list pink.
                .scrollContentBackground(.hidden)
                .background(StatisticsAggregator.stageFloor.ignoresSafeArea())
                .navigationSplitViewColumnWidth(min: fold?.frame.minX ?? 300, ideal: fold?.frame.minX ?? 340, max: fold?.frame.minX ?? 380)
        } detail: {
            if let openedTask {
                NavigationStack {
                    TaskView(task: openedTask)
                }
                .id(openedTask.persistentModelID)
            } else {
                ContentUnavailableView {
                    Label("Pick a Timer", systemImage: "timer")
                } description: {
                    Text("Choose a timer from the list to start a focus session.")
                }
            }
        }
        .tint(OnboardingStyle.tomatoRed)
        .containerBackground(BrandColors.tomatoRed, for: .navigationSplitView)
        .background(BrandColors.tomatoRed.ignoresSafeArea())
        // Open the running timer, or the first one, so half the screen is never empty.
        .onAppear(perform: openDefaultTask)
        .onChange(of: tomaTasks.count) { openDefaultTask() }
    }
}

#Preview {
    ClassicTabView()
}
