//
//  Fold.swift
//  TomaTask
//

import SwiftUI

/// The strip to keep clear while an iPhone Duo is half open. `nil` when flat, closed or on other devices.
struct Fold: Equatable {
    let frame: CGRect
    /// Runs top to bottom (held like a book) rather than side to side (standing like a laptop).
    let isVertical: Bool
}

extension GeometryProxy {
    /// Only a fold that leaves usable room on both sides of this view.
    var fold: Fold? {
        guard #available(iOS 27.1, *) else { return nil }
        let minimumPane: CGFloat = 180
        for region in reservedRegions(kind: .division) where region.isActive {
            let isVertical = region.frame.height > region.frame.width
            let before = isVertical ? region.frame.minX : region.frame.minY
            let after = isVertical ? size.width - region.frame.maxX : size.height - region.frame.maxY
            if before >= minimumPane, after >= minimumPane {
                return Fold(frame: region.frame, isVertical: isVertical)
            }
        }
        return nil
    }
}

extension GeometryProxy {
    /// How much of the leading side a fold takes when this view starts on it, as the pane beside a list does.
    var leadingFoldInset: CGFloat {
        guard #available(iOS 27.1, *) else { return 0 }
        return reservedRegions(kind: .division)
            .filter { $0.isActive && $0.frame.height > $0.frame.width && $0.frame.minX < 60 && $0.frame.maxX > 0 }
            .map(\.frame.maxX).max() ?? 0
    }
}

/// Two views on either side of the fold, with nothing on it.
struct FoldSplit<First: View, Second: View>: View {
    let fold: Fold
    @ViewBuilder var first: First
    @ViewBuilder var second: Second

    var body: some View {
        if fold.isVertical {
            HStack(spacing: 0) {
                first.frame(width: fold.frame.minX).frame(maxHeight: .infinity)
                Color.clear.frame(width: fold.frame.width)
                second.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            VStack(spacing: 0) {
                first.frame(height: fold.frame.minY).frame(maxWidth: .infinity)
                Color.clear.frame(height: fold.frame.height)
                second.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

/// Moves a single column of content into one half when the screen is folded like a book.
private struct ClearOfFold: ViewModifier {
    func body(content: Content) -> some View {
        GeometryReader { geo in
            let fold = geo.fold.flatMap { $0.isVertical ? $0 : nil }
            content
                .frame(width: fold.map { geo.size.width - $0.frame.maxX } ?? geo.size.width, height: geo.size.height)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

extension View {
    func clearOfFold() -> some View { modifier(ClearOfFold()) }
}
