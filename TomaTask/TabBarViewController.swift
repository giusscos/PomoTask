//
//  TabBarViewController.swift
//  TomaTask
//
//  Created by Giuseppe Cosenza on 22/10/24.
//

import SwiftData
import SwiftUI
import TipKit

let screenSize = UIScreen.main.bounds.height

let defaultAppIcon = "TomatoDialAppIcon"

struct TabBarViewController: View {
    @Environment(Store.self) private var store
    @Environment(\.modelContext) private var modelContext
    
    @AppStorage("appIcon") var appIcon: String = defaultAppIcon
    @AppStorage("hasSeenWhatsNew") private var hasSeenWhatsNew: Bool = false
    @AppStorage(WhatsNew.lastSeenVersionKey) private var whatsNewLastSeenVersion: String = ""
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding: Bool = false
    @AppStorage(ProgressiveTrial.freeSessionsUsedKey) private var progressiveFreeSessionsUsed = 0
    @State private var selectedTab: AppTab = .progressive
    
    private enum AppTab: Hashable {
        case statistics
        case progressive
        case classic
        case settings
    }
    
    private var isSubscribed: Bool {
        Store.bypassPaywall || !store.purchasedSubscriptions.isEmpty
    }
    
    private var showOnboarding: Binding<Bool> {
        Binding(
            get: { !hasCompletedOnboarding },
            set: { if !$0 { hasCompletedOnboarding = true } }
        )
    }
    
    /// Closing the sheet in any way counts as seen.
    private var showWhatsNew: Binding<Bool> {
        Binding(
            get: { isShowingWhatsNew },
            set: {
                guard !$0 else { return }
                hasSeenWhatsNew = true
                whatsNewLastSeenVersion = WhatsNew.version
            }
        )
    }
    
    var body: some View {
        VStack {
            TabView(selection: $selectedTab) {
                Tab("Statistics", systemImage: "chart.bar.fill", value: .statistics) {
                    NavigationStack {
                        StatisticsView()
                    }
                    .tint(BrandColors.tomatoRed)
                }
                
                Tab("Progressive", systemImage: "dial.medium", value: .progressive) {
                    NavigationStack {
                        if isSubscribed || ProgressiveTrial.hasRemaining(used: progressiveFreeSessionsUsed) {
                            ProgressiveTimerView()
                        } else {
                            ProgressiveLockedView()
                        }
                    }
                    .tint(BrandColors.tomatoRed)
                }
                
                Tab("Classic", systemImage: "timer", value: .classic) {
                    ClassicTabView()
                        .tint(BrandColors.tomatoRed)
                }
                
                Tab("Settings", systemImage: "gear", value: .settings) {
                    NavigationStack {
                        SettingsView(appIcon: $appIcon)
                    }
                    .tint(BrandColors.tomatoRed)
                }
            }
            // Tab bar on compact width; on regular width (iPhone Duo inner display, iPad)
            // it can expand into a sidebar.
            .tabViewStyle(.sidebarAdaptable)
            // Black in light mode, white in dark, also for the selected tab. Each tab sets its own tint back.
            .tint(.primary)
        }
        .onAppear {
            UITextField.appearance().clearButtonMode = .whileEditing
            // The system knows the real icon; a stored name can be an earlier default.
            appIcon = UIApplication.shared.alternateIconName ?? defaultAppIcon
            // Existing users who already saw WhatsNew skip first-launch onboarding.
            if hasSeenWhatsNew && !hasCompletedOnboarding {
                hasCompletedOnboarding = true
            }
            SharedStatsSync.publish(using: modelContext)
            updateStartTimerTipEligibility()
            #if DEBUG
            switch UserDefaults.standard.string(forKey: "screenshotTab") {
            case "statistics": selectedTab = .statistics
            case "classic": selectedTab = .classic
            case "settings": selectedTab = .settings
            default: break
            }
            #endif
        }
        .onChange(of: hasCompletedOnboarding) { updateStartTimerTipEligibility() }
        .onChange(of: whatsNewLastSeenVersion) { updateStartTimerTipEligibility() }
        .onReceive(NotificationCenter.default.publisher(for: .tomaTaskDeepLink)) { notification in
            guard let path = notification.userInfo?["path"] as? String else { return }
            if WidgetDeepLink.shouldOpenStatistics(path: path) {
                selectedTab = .statistics
                return
            }
            guard WidgetDeepLink.shouldOpenTimer(path: path) else { return }
            selectedTab = .progressive
            if WidgetDeepLink.shouldStartTimer(path: path) {
                WidgetDeepLink.pendingPlay = true
            }
        }
        .fullScreenCover(isPresented: showOnboarding) {
            OnboardingRootView()
                .environment(store)
        }
        .sheet(isPresented: showWhatsNew) {
            WhatsNewView()
                .environment(store)
        }
        .overlay {
            if store.isLoading && !Store.bypassPaywall {
                ZStack {
                    Color(uiColor: .systemBackground)
                        .ignoresSafeArea()
                    ProgressView()
                }
            }
        }
    }
}

extension TabBarViewController {
    private var isShowingWhatsNew: Bool {
        hasCompletedOnboarding && whatsNewLastSeenVersion != WhatsNew.version
    }
    
    private func updateStartTimerTipEligibility() {
        StartTimerTip.isOnboardingComplete = hasCompletedOnboarding && !isShowingWhatsNew
    }
}

#Preview {
    TabBarViewController()
        .environment(Store())
}
