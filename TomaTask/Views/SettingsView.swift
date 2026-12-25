//
//  SettingsView.swift
//  TomaTask
//
//  Created by Giuseppe Cosenza on 01/11/24.
//

import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.modelContext) private var modelContext
    @Binding var appIcon: String
    @State var showSheet: Bool = false
    @State var showManageSheet: Bool = false
#if DEBUG
    @State private var showSeedConfirmation = false
#endif

    @AppStorage(ProgressiveDuration.goalMinutesKey) private var goalMinutes = 25
    @AppStorage(SessionAlertStorage.alarmEnabled) private var alarmEnabled = true
    @AppStorage(SessionAlertStorage.notificationEnabled) private var notificationEnabled = true

    private var isSubscribed: Bool {
        Store.bypassPaywall || !store.purchasedSubscriptions.isEmpty
    }

    /// What to call the plan someone is on. `nil` when it can't be told (screenshot runs).
    private var planName: LocalizedStringKey? {
        let ids = store.purchasedSubscriptions.map(\.id)
        if ids.contains(Store.lifetimeID) { return "Lifetime" }
        if ids.contains(Store.yearlyID) { return "Yearly" }
        if ids.contains(Store.monthlyID) { return "Monthly" }
        if ids.contains(Store.weeklyID) { return "Weekly" }
        return nil
    }

    private var ownsLifetime: Bool {
        store.purchasedSubscriptions.contains { $0.id == Store.lifetimeID }
    }

    /// Lifetime owners may still have a subscription running that they'll want to cancel.
    private var hasSubscription: Bool {
        store.purchasedSubscriptions.contains { $0.id != Store.lifetimeID }
    }

    var body: some View {
        TomatoPage {
            proSection
            focusGoalSection
        } trailing: {
            sessionAlertsSection
            appIconRow
            supportSection
#if DEBUG
            developerSection
#endif
        }
        .tomatoNavigation("Settings")
        .sheet(isPresented: $showSheet) {
            SubscriptionStoreContentView()
        }
        .manageSubscriptionsSheet(isPresented: $showManageSheet)
#if DEBUG
        .alert("Screenshot data seeded", isPresented: $showSeedConfirmation) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Sample tasks and focus stats were added for App Store screenshots.")
        }
#endif
    }

    // MARK: - Pro

    /// The six Pro features drawn like the timer's growing blocks: filled when owned, dashed when locked.
    private var proSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 0) {
                ForEach(Array(proFeatures.enumerated()), id: \.element.id) { index, feature in
                    let size = 34 + CGFloat(index) * 5
                    Image(systemName: feature.icon)
                        .font(.system(size: size * 0.42, weight: .bold))
                        .foregroundStyle(isSubscribed ? BrandColors.tomatoRed : .white)
                        .frame(width: size, height: size)
                        .background(.white.opacity(isSubscribed ? 1 : 0), in: Circle())
                        .overlay {
                            if !isSubscribed {
                                Circle().strokeBorder(.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                            }
                        }
                        .onboardingPop(delay: Double(index) * 0.05)
                    if index < proFeatures.count - 1 { Spacer(minLength: 4) }
                }
            }
            .frame(maxWidth: 326)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                if isSubscribed, let planName {
                    Text(planName)
                        .font(.footnote.weight(.heavy))
                        .foregroundStyle(BrandColors.tomatoRed)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.white, in: Capsule())
                }
                Text(isSubscribed ? "Progressive Pro" : "Unlock Progressive")
                    .font(.system(size: 38, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.7)
                    .lineLimit(2)
                Text(
                    isSubscribed
                        ? "Adaptive focus, check-ins, stats, and themes are yours."
                        : "Adaptive focus, check-ins, stats, and themes"
                )
                .font(.body.weight(.semibold))
                .opacity(0.85)
            }
            .fixedSize(horizontal: false, vertical: true)

            if !isSubscribed {
                Button { showSheet = true } label: { TomatoCapsuleLabel(title: "Upgrade to Pro") }
                    .buttonStyle(.plain)
            } else if hasSubscription || !ownsLifetime {
                Button { showManageSheet = true } label: {
                    Text("Manage subscription")
                        .font(.headline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .overlay(Capsule().strokeBorder(.white.opacity(0.7), lineWidth: 2))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Focus goal

    private var focusGoalSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                sectionTitle("Focus goal")
                Text("Progressive blocks grow up to this length.")
                    .font(.footnote.weight(.medium))
                    .opacity(0.75)
            }
            HStack(alignment: .center, spacing: 0) {
                ForEach(Array(ProgressiveDuration.goalChoices.enumerated()), id: \.element) { index, minutes in
                    let size = 42 + CGFloat(index) * 6.5
                    let isSelected = goalMinutes == minutes
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { goalMinutes = minutes }
                    } label: {
                        Text(verbatim: "\(minutes)′")
                            .font(.system(size: 16 + CGFloat(index), weight: .heavy, design: .rounded))
                            .foregroundStyle(isSelected ? BrandColors.tomatoRed : .white)
                            .frame(width: size, height: size)
                            .background(.white.opacity(isSelected ? 1 : 0), in: Circle())
                            .overlay {
                                if !isSelected {
                                    Circle().strokeBorder(.white.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))
                                }
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    if index < ProgressiveDuration.goalChoices.count - 1 { Spacer(minLength: 2) }
                }
            }
            .frame(maxWidth: 360)
            .sensoryFeedback(.selection, trigger: goalMinutes)
        }
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.title3.weight(.heavy))
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - App Icon

    private var appIconRow: some View {
        NavigationLink {
            AppIconSelectionView(selectedIcon: $appIcon, store: store)
        } label: {
            HStack(spacing: 14) {
                (UIImage(named: AppIconSelectionView.previewAsset(for: appIcon)).map { Image(uiImage: $0) } ?? Image(appIcon))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                Text("App Icon")
                    .font(.body.weight(.semibold))
                    .fontDesign(.rounded)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .opacity(0.7)
            }
            .padding(16)
            .tomatoPanel()
        }
        .buttonStyle(.plain)
    }

    // MARK: - Session Alerts

    private var sessionAlertsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Session Alerts")

            VStack(spacing: 0) {
                Toggle(isOn: $alarmEnabled) {
                    Label("Alarm", systemImage: "bell.and.waves.left.and.right")
                        .font(.body.weight(.medium))
                        .fontDesign(.rounded)
                }
                .padding(16)
                .onChange(of: alarmEnabled) { _, isEnabled in
                    if isEnabled {
                        Task {
                            let authorized = await SessionAlarmScheduler.requestAuthorizationIfNeeded()
                            if !authorized {
                                alarmEnabled = false
                                return
                            }
                            if !SessionAlarmScheduler.usesAlarmKit {
                                AlarmPlayer.shared.play(preview: true)
                            }
                        }
                    } else {
                        AlarmPlayer.shared.stop()
                        SessionAlarmScheduler.cancel()
                    }
                }

                settingsDivider

                Toggle(isOn: $notificationEnabled) {
                    Label("Session notification", systemImage: "app.badge")
                        .font(.body.weight(.medium))
                        .fontDesign(.rounded)
                }
                .padding(16)
                .onChange(of: notificationEnabled) { _, isEnabled in
                    if isEnabled {
                        SessionCompletionAlert.requestNotificationPermissionIfNeeded()
                    } else {
                        SessionCompletionAlert.cancelPending()
                    }
                }
            }
            .toggleStyle(TomatoToggleStyle())
            .tomatoPanel()

            Text("Alarms ring like the Clock app, even in Silent mode and Focus. Notifications are used when alarms are off.")
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(0.75)
                .fontDesign(.rounded)
        }
    }

    // MARK: - Support

    private var supportSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Support")

            VStack(spacing: 0) {
                supportLink(title: "Rate PomoTask", url: ReviewPrompt.writeReviewURL)
                settingsDivider

                if isSubscribed {
                    supportLink(title: "Request a feature", url: URL(string: "mailto:hello@giusscos.com")!)
                    settingsDivider
                }

                supportLink(title: "Terms of use", url: LegalURLs.termsOfUse)
                settingsDivider
                supportLink(title: "Privacy Policy", url: LegalURLs.privacyPolicy)
            }
            .tomatoPanel()
        }
    }

    private var settingsDivider: some View {
        Rectangle()
            .fill(.white.opacity(0.2))
            .frame(height: 1)
            .padding(.leading, 16)
    }

    private func supportLink(title: LocalizedStringKey, url: URL) -> some View {
        Link(destination: url) {
            supportRow(title: title)
        }
    }

    private func supportRow(title: LocalizedStringKey) -> some View {
        HStack {
            Text(title)
                .font(.body.weight(.semibold))
                .fontDesign(.rounded)

            Spacer()

            Image(systemName: "arrow.up.right")
                .font(.caption.weight(.semibold))
                .opacity(0.7)
        }
        .padding(16)
        .contentShape(Rectangle())
    }

#if DEBUG
    // MARK: - Developer

    private var developerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Developer")

            VStack(spacing: 0) {
                Button {
                    do {
                        try ScreenshotDataSeeder.seed(into: modelContext)
                        showSeedConfirmation = true
                    } catch {
                        print("Failed to seed screenshot data: \(error)")
                    }
                } label: {
                    HStack {
                        Label("Add screenshot mock data", systemImage: "photo.on.rectangle.angled")
                            .font(.body.weight(.semibold))
                            .fontDesign(.rounded)
            
                        Spacer()
                    }
                    .padding(16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .tomatoPanel()

            Text("DEBUG only. Replaces existing tasks and stats with sample data for App Store screenshots.")
                .font(.caption)
                .opacity(0.75)
                .fontDesign(.rounded)
        }
    }
#endif
}

/// White track with a red knob: the system switch disappears on the red field.
private struct TomatoToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { configuration.isOn.toggle() }
        } label: {
            HStack {
                configuration.label
                Spacer()
                Capsule()
                    .fill(.white.opacity(configuration.isOn ? 1 : 0.22))
                    .frame(width: 54, height: 32)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? BrandColors.tomatoRed : .white)
                            .padding(4)
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: configuration.isOn)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView(appIcon: .constant("AppIcon"))
            .environment(Store())
    }
}
