//
//  TomatoPage.swift
//  TomaTask
//

import SwiftUI

/// The timer's red field and white type for scrolling screens, under a native navigation title.
/// Compact width stacks the two parts. Wide screens put them side by side at a comfortable width,
/// so nothing stretches on iPad or the open iPhone Duo. Half open, each part keeps to its own half.
struct TomatoPage<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    private let columnWidth: CGFloat = 480

    var body: some View {
        GeometryReader { geo in
            let fold = geo.fold
            let isWide = geo.size.width >= 700

            Group {
                if let fold, !fold.isVertical {
                    // Standing like a laptop: each half scrolls on its own.
                    FoldSplit(fold: fold) {
                        ScrollView {
                            HStack(alignment: .top, spacing: 32) { leading }
                                .padding(.horizontal, 20)
                                .padding(.vertical, 20)
                        }
                    } second: {
                        ScrollView {
                            column { trailing }
                                .padding(20)
                                .frame(maxWidth: .infinity)
                        }
                    }
                } else {
                    ScrollView {
                        content(isWide: isWide, fold: fold, width: geo.size.width)
                            .padding(.top, isWide ? 24 : 8)
                            .padding(.bottom, 32)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .environment(\.tomatoPageHeight, isWide ? geo.size.height : nil)
        }
        .fontDesign(.rounded)
        .foregroundStyle(.white)
        .tint(.white)
        .background(BrandColors.tomatoRed.ignoresSafeArea())
    }

    @ViewBuilder
    private func content(isWide: Bool, fold: Fold?, width: CGFloat) -> some View {
        if let fold {
            HStack(alignment: .top, spacing: 0) {
                column { leading }
                    .padding(.horizontal, 20)
                    .frame(width: fold.frame.minX)
                Color.clear.frame(width: fold.frame.width, height: 1)
                column { trailing }
                    .padding(.horizontal, 20)
                    .frame(width: width - fold.frame.maxX)
            }
        } else if isWide {
            HStack(alignment: .top, spacing: 56) {
                column { leading }
                column { trailing }
            }
            .padding(.horizontal, 32)
        } else {
            column {
                leading
                trailing
            }
            .padding(.horizontal, 20)
        }
    }

    private func column(@ViewBuilder _ parts: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 32, content: parts)
            .frame(maxWidth: columnWidth, alignment: .leading)
    }
}

extension EnvironmentValues {
    /// Visible height on wide layouts, so charts can use the room. `nil` when stacked.
    @Entry var tomatoPageHeight: CGFloat? = nil
}

extension View {
    /// The system's own title and bar, in white on the red field.
    func tomatoNavigation(_ title: LocalizedStringKey) -> some View {
        navigationTitle(title)
            .background(WhiteNavigationTitle())
    }

    /// Small white title on the leading edge, as on the Progressive timer.
    func tomatoTitle(_ title: LocalizedStringKey) -> some View {
        navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(BrandColors.tomatoRed, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(title)
                        .font(.title3.weight(.bold))
                        .fontDesign(.rounded)
                        .lineLimit(1)
                        .foregroundStyle(.white)
                        .fixedSize()
                        // iPad puts bar items right against the screen edge.
                        .padding(.leading, UIDevice.current.userInterfaceIdiom == .pad ? 24 : 0)
                }
                .hidingSharedBackground()
            }
    }

    /// Quiet grouping on the red field.
    func tomatoPanel() -> some View {
        background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// How a `TomatoPage` is arranged: one column, two columns, or two columns with height to spare (iPad portrait).
enum TomatoArrangement {
    case stacked, sideBySide, tall

    init(pageHeight: CGFloat?) {
        guard let pageHeight else { self = .stacked; return }
        self = pageHeight > 1000 ? .tall : .sideBySide
    }
}

/// Shows its content only in the given arrangements.
struct TomatoPart<Content: View>: View {
    let arrangements: [TomatoArrangement]
    @ViewBuilder var content: Content
    @Environment(\.tomatoPageHeight) private var pageHeight

    var body: some View {
        if arrangements.contains(TomatoArrangement(pageHeight: pageHeight)) { content }
    }
}

/// White capsule with red text, the app's one primary button.
struct TomatoCapsuleLabel: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(.headline.weight(.bold))
            .foregroundStyle(BrandColors.tomatoRed)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(.white, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
    }
}

/// SwiftUI can't color the large title without also covering it, so this page's own navigation item does.
struct WhiteNavigationTitle: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) { controller.apply() }

    final class Controller: UIViewController {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            apply()
        }

        func apply() {
            var page = parent
            while let next = page?.parent, !(next is UINavigationController) { page = next }
            guard let item = page?.navigationItem, page?.parent is UINavigationController else { return }
            // Dark, so the bar's blur, buttons and the status bar all go with white text.
            (page?.parent as? UINavigationController)?.navigationBar.overrideUserInterfaceStyle = .dark
            (page?.parent as? UINavigationController)?.navigationBar.barStyle = .black
            // Only the text color changes. The bar itself stays the system's, with its own scroll effect.
            let expanded = UINavigationBarAppearance()
            expanded.configureWithTransparentBackground()
            let scrolled = UINavigationBarAppearance()
            if #available(iOS 26.0, *) {
                scrolled.configureWithTransparentBackground()
            } else {
                scrolled.configureWithDefaultBackground()
            }
            for appearance in [expanded, scrolled] {
                appearance.titleTextAttributes[.foregroundColor] = UIColor.white
                appearance.largeTitleTextAttributes[.foregroundColor] = UIColor.white
            }
            item.scrollEdgeAppearance = expanded
            item.standardAppearance = scrolled
            item.compactAppearance = scrolled
        }
    }
}
