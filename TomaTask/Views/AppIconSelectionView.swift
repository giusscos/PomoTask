//
//  AppIconSelectionView.swift
//  TomaTask
//
//  Created by Giuseppe Cosenza on 19/04/25.
//

import SwiftUI

struct AppIconSelectionView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var selectedIcon: String

    let store: Store

    @State private var iconSwitchError: String?
    @State private var showingPaywall = false

    let appIconSet: [String] = [
        defaultAppIcon, "TomatoAppIcon", "TomatoSliceAppIcon",
        "TomatoMinimalClassic", "LemonClassic", "EggPlantClassic", "CarrotClassic",
        "CarrotAppIcon", "EggPlantAppIcon", "LemonAppIcon"
    ]

    private var isSubscribed: Bool {
        Store.bypassPaywall || !store.purchasedSubscriptions.isEmpty
    }

    private func displayName(for icon: String) -> String {
        switch icon {
        case defaultAppIcon:          return "Default"
        case "TomatoAppIcon":         return "Tomato"
        case "TomatoSliceAppIcon":    return "Tomato Slice"
        case "TomatoMinimalClassic":  return "Tomato Classic Minimal"
        case "LemonClassic":          return "Lemon Classic"
        case "EggPlantClassic":       return "Eggplant Classic"
        case "CarrotClassic":         return "Carrot Classic"
        case "CarrotAppIcon":         return "Carrot"
        case "EggPlantAppIcon":       return "Eggplant"
        case "LemonAppIcon":          return "Lemon"
        default:                      return icon
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if let error = iconSwitchError {
                    Text(error)
                        .font(.footnote.weight(.semibold))
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 28) {
                    ForEach(appIconSet, id: \.self) { icon in
                        iconTile(for: icon)
                    }
                }
            }
            .frame(maxWidth: 680)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .fontDesign(.rounded)
        .foregroundStyle(.white)
        .background(BrandColors.tomatoRed.ignoresSafeArea())
        .navigationTitle("App Icon")
        .navigationBarTitleDisplayMode(.inline)
        .background(WhiteNavigationTitle())
        .toolbarColorScheme(.dark, for: .navigationBar)
        .sheet(isPresented: $showingPaywall) { SubscriptionStoreContentView() }
    }

    private func setIcon(_ icon: String) {
        guard UIApplication.shared.supportsAlternateIcons else {
            iconSwitchError = "Alternate icons are not supported in this build."
            return
        }
        let targetName: String? = (icon == defaultAppIcon) ? nil : icon
        Task { @MainActor in
            do {
                try await UIApplication.shared.setAlternateIconName(targetName)
                selectedIcon = icon
                dismiss()
            } catch {
                iconSwitchError = "Could not change icon: \(error.localizedDescription)"
            }
        }
    }

    /// Locked icons open the paywall instead of doing nothing.
    private func iconTile(for icon: String) -> some View {
        let isUnlocked = isSubscribed || icon == defaultAppIcon || icon == "TomatoAppIcon" // free before, still free
        let isSelected = selectedIcon == icon

        return Button {
            if isUnlocked { setIcon(icon) } else { showingPaywall = true }
        } label: {
            VStack(spacing: 12) {
                iconImage(for: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 4)
                    .padding(6)
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .strokeBorder(.white, lineWidth: 3)
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if isSelected || !isUnlocked {
                            Image(systemName: isSelected ? "checkmark" : "lock.fill")
                                .font(.system(size: 13, weight: .heavy))
                                .foregroundStyle(BrandColors.tomatoRed)
                                .frame(width: 30, height: 30)
                                .background(.white, in: Circle())
                        }
                    }

                Text(displayName(for: icon))
                    .font(.subheadline.weight(.bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    static func previewAsset(for icon: String) -> String {
        switch icon {
        case defaultAppIcon:         return "TomatoDialPreview"
        case "PomoTask":             return "PomoTaskPreview"
        case "TomatoAppIcon":        return "TomatoPreview"
        case "TomatoSliceAppIcon":   return "TomatoSlicePreview"
        case "TomatoMinimalClassic": return "TomatoClassicMinimalPreview"
        case "LemonClassic":         return "LemonClassicPreview"
        case "EggPlantClassic":      return "EggPlantClassicPreview"
        case "CarrotClassic":        return "CarrotClassicPreview"
        case "CarrotAppIcon":        return "CarrotPreview"
        case "EggPlantAppIcon":      return "EggPlantPreview"
        case "LemonAppIcon":         return "LemonPreview"
        default:                     return icon
        }
    }

    private func iconImage(for name: String) -> Image {
        let assetName = AppIconSelectionView.previewAsset(for: name)
        if let ui = UIImage(named: assetName) {
            return Image(uiImage: ui)
        }
        return Image(assetName)
    }
}
