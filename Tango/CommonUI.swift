//
//  CommonUI.swift
//  Tango
//
//  The two button looks from the original storyboard app.
//

import SwiftUI

/// Big button: a 10pt rounded ring (radius 25) with a filled 50pt dot in the
/// middle holding the title — the old `setViewMask(isHollow: true)` look.
struct RingButton: View {
    let title: String
    let color: Color
    var fontSize: CGFloat = 15
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 25)
                    .strokeBorder(color, lineWidth: 10)
                Circle()
                    .fill(color)
                    .frame(width: 50, height: 50)
                Text(title)
                    .font(.system(size: fontSize))
                    .foregroundStyle(Color(.systemBackground))
                    .lineLimit(1)
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Small 60×60 filled button with radius-25 corners — the old
/// `setViewMask(isHollow: false)` look.
struct TileButton: View {
    let title: String
    let color: Color
    var fontSize: CGFloat = 15
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize))
                .foregroundStyle(Color(.systemBackground))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: 60, height: 60)
                .background(color, in: RoundedRectangle(cornerRadius: 25))
        }
        .buttonStyle(.plain)
    }
}

/// The storyboard screens pin a 50pt bar to the vertical centre of the whole
/// screen; content sits above it and buttons below it.
struct CenterBarLayout<Top: View, Bar: View, Bottom: View>: View {
    var topInset: CGFloat = 16
    @ViewBuilder let top: Top
    @ViewBuilder let bar: Bar
    @ViewBuilder let bottom: Bottom

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let full = proxy.size.height + safe.top + safe.bottom
            let barTop = full / 2 - 25 - safe.top            // in safe-area coordinates
            let margin: CGFloat = proxy.size.width >= 414 ? 20 : 16

            VStack(spacing: 8) {
                top
                    .frame(maxWidth: .infinity)
                    .frame(height: max(0, barTop - 8 - topInset))
                    .padding(.top, topInset)
                bar
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                bottom
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, margin)
        }
    }
}
