//
//  TimerLayout.swift
//  TomaTask
//

import SwiftUI

/// Sizes for a timer face: on iPad and the open iPhone Duo the time, ruler and buttons grow
/// together and the ruler stops at a readable width, instead of stretching edge to edge.
struct TimerScale {
    let factor: CGFloat

    init(size: CGSize) {
        factor = min(max(min(size.width / 480, size.height / 620), 1), 1.8)
    }

    var maxWidth: CGFloat { 520 * factor }

    /// The stem keeps its real size on big screens and shrinks on short ones, clear of the text.
    static func stemWidth(in size: CGSize) -> CGFloat {
        min(size.width, size.height * (size.height < 520 ? 0.5 : 1), 440)
    }
}

/// The tomato both timers share: red field, stem, time and ruler, play button, footer.
/// With an iPhone Duo half open, the time and ruler take one half and the controls the other.
struct TimerLayout<Face: View, Controls: View, Footer: View>: View {
    let color: Color
    @ViewBuilder var face: (CGFloat) -> Face
    @ViewBuilder var controls: (CGFloat) -> Controls
    @ViewBuilder var footer: (CGFloat) -> Footer

    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                color.ignoresSafeArea()
                if let fold = geo.fold {
                    folded(fold)
                } else {
                    let inset = geo.leadingFoldInset
                    let size = CGSize(width: geo.size.width - inset, height: geo.size.height)
                    Group {
                        stem(in: size)
                        flat(size: size)
                    }
                    .frame(width: size.width)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .foregroundStyle(.white)
    }

    private func stem(in size: CGSize) -> some View {
        let width = TimerScale.stemWidth(in: size)
        return PomodoroStemView()
            .frame(width: width)
            .offset(y: -width * 0.32)
            .allowsHitTesting(false)
            .ignoresSafeArea(edges: .top)
            .zIndex(2)
    }

    private func flat(size: CGSize) -> some View {
        let isLandscape = verticalSizeClass == .compact
        let scale = TimerScale(size: size)
        return VStack(spacing: 0) {
            Spacer(minLength: 0)
            face(scale.factor)
                .frame(maxWidth: scale.maxWidth)
                .padding(.horizontal, 8)
            Spacer(minLength: isLandscape ? 4 : 8)
                .frame(maxHeight: isLandscape ? 4 : 20)
            controls(scale.factor)
            Spacer(minLength: 0)
            // The closed iPhone Duo is short but still has room for today's blocks.
            if !isLandscape || size.height > 400 {
                footer(scale.factor)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func folded(_ fold: Fold) -> some View {
        FoldSplit(fold: fold) {
            ZStack(alignment: .top) {
                stem(in: CGSize(width: fold.isVertical ? fold.frame.minX : 440, height: fold.isVertical ? 600 : 440))
                face(1)
                    .padding(.horizontal, 8)
                    .padding(.top, fold.isVertical ? 0 : 72)
                    .frame(maxWidth: 520, maxHeight: .infinity)
            }
        } second: {
            VStack(spacing: 40) {
                controls(1.4)
                footer(1)
            }
            .frame(maxHeight: .infinity)
        }
    }
}
