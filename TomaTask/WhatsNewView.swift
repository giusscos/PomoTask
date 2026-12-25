import SwiftUI

/// Bump `version` when the feature list changes so existing users see it once after updating.
enum WhatsNew {
    static let version = "1.1.4-2" // app version, then the sheet's own revision
    static let lastSeenVersionKey = "whatsNewLastSeenVersion"
}

struct WhatsNewFeature: Identifiable {
    let id = UUID()
    let title: LocalizedStringResource
    let icon: String
    let description: LocalizedStringResource
    var hiddenForSubscribers = false
}

let newFeatures: [WhatsNewFeature] = [
    WhatsNewFeature(
        title: "Progressive remembers you",
        icon: "dial.medium.fill",
        description: "Sessions start at the length that works for you, and ease you back in after a break."
    ),
    WhatsNewFeature(
        title: "Plan with Apple Intelligence",
        icon: "sparkles",
        description: "Say what you want to get done and get a timer that fits. It all happens on your device."
    ),
    WhatsNewFeature(
        title: "Stats you can tap",
        icon: "chart.bar.fill",
        description: "Pick a day in the chart to see its focus time and every block."
    ),
    WhatsNewFeature(
        title: "New Lock Screen timer",
        icon: "lock.iphone",
        description: "Follow your progress and pause without opening the app."
    ),
    WhatsNewFeature(
        title: "Timers keep running",
        icon: "timer",
        description: "Check your stats or browse your timers without losing your session."
    ),
]

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Store.self) private var store

    @State private var showingReview = false

    private var visibleFeatures: [WhatsNewFeature] {
        let isSubscribed = !store.purchasedSubscriptions.isEmpty
        return newFeatures.filter { !(isSubscribed && $0.hiddenForSubscribers) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Text("What's New")
                    .font(.system(size: 44, weight: .heavy))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 24) {
                    ForEach(visibleFeatures) { feature in
                        FeatureRow(title: feature.title, icon: feature.icon, description: feature.description)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 40)
            .padding(.bottom, 24)
            .frame(maxWidth: 520, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 4) {
                Button { dismiss() } label: { TomatoCapsuleLabel(title: "Continue") }
                Button("Rate PomoTask") { showingReview = true }
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 28)
            .padding(.vertical, 12)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
            .background(BrandColors.tomatoRed)
        }
        .fontDesign(.rounded)
        .foregroundStyle(.white)
        .background(BrandColors.tomatoRed.ignoresSafeArea())
        .presentationBackground(BrandColors.tomatoRed)
        .sheet(isPresented: $showingReview) { ReviewSheet() }
    }
}

struct FeatureRow: View {
    let title: LocalizedStringResource
    let icon: String
    let description: LocalizedStringResource

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(BrandColors.tomatoRed)
                .frame(width: 46, height: 46)
                .background(.white, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline.weight(.bold))
                Text(description)
                    .font(.subheadline.weight(.medium))
                    .opacity(0.85)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Says why reviews matter, then opens the App Store's review form.
struct ReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var contentHeight: CGFloat = 420

    var body: some View {
        VStack(spacing: 24) {
            // Growing like the focus blocks on the timer.
            HStack(spacing: 8) {
                ForEach(0..<5) { index in
                    let size = 38 + CGFloat(index) * 6
                    Image(systemName: "star.fill")
                        .font(.system(size: size * 0.46, weight: .bold))
                        .foregroundStyle(BrandColors.tomatoRed)
                        .frame(width: size, height: size)
                        .background(.white, in: Circle())
                        .onboardingPop(delay: Double(index) * 0.06)
                }
            }
            .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("Help PomoTask grow")
                    .font(.title.weight(.heavy))
                    .accessibilityAddTraits(.isHeader)
                Text("Reviews help new people discover the app and tell us what to improve next.")
                    .font(.body.weight(.medium))
                    .opacity(0.9)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 4) {
                Button {
                    openURL(ReviewPrompt.writeReviewURL)
                    dismiss()
                } label: {
                    TomatoCapsuleLabel(title: "Write a Review")
                }
                Button("Not now") { dismiss() }
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 28)
        .padding(.top, 40)
        .padding(.bottom, 12)
        .frame(maxWidth: 520)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .fontDesign(.rounded)
        .foregroundStyle(.white)
        .presentationBackground(BrandColors.tomatoRed)
        .presentationDetents([.height(contentHeight)])
        .presentationDragIndicator(.visible)
    }
}

#Preview {
    WhatsNewView()
        .environment(Store())
}
