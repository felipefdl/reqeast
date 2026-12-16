//
//  SpecStatusToolbarBadge.swift
//  Reqeast
//

import SwiftUI

struct SpecStatusToolbarBadge: View {
    let label: String
    /// Localized accessibility value for UI tests and VoiceOver (e.g. "Linked spec, 1 stale").
    let accessibilityState: String
    var systemImage: String = "doc.text"
    var highlightsStaleState: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // Title plus symbol: toolbars show the symbol, the overflow menu shows both, and the
            // item can join the vertical bar on iPhone Duo.
            Label {
                Text(label)
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(highlightsStaleState ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary))
            }
        }
        .accessibilityLabel(label)
        .accessibilityValue(accessibilityState)
        .accessibilityIdentifier(SpecSyncAccessibility.toolbarBadge)
    }
}