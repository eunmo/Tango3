//
//  CommonUI.swift
//  Tango
//
//  Shared pieces: tinted Liquid Glass buttons and the centre-bar layout the
//  original storyboard screens used (content above the middle, buttons below).
//

import SwiftUI

/// Large rounded button on a tinted Liquid Glass surface. `prominent` fills it
/// with the tint (white content); otherwise the tint only colours the content.
struct GlassButton<Label: View>: View {
    var tint: Color
    var prominent = false
    var cornerRadius: CGFloat = 28
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            label
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(prominent ? Color.white : tint)
                .contentShape(.rect(cornerRadius: cornerRadius))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(prominent ? tint : tint.opacity(0.12)).interactive(),
                     in: .rect(cornerRadius: cornerRadius))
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
                    .padding(.bottom, 8)
            }
            .padding(.horizontal, margin)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }
}
