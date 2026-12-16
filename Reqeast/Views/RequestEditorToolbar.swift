//
//  RequestEditorToolbar.swift
//  Reqeast
//

import SwiftUI

/// Shared request editor toolbar. Every item has a title and a symbol so the system can show it
/// in a horizontal bar, the vertical bar on iPhone Duo, or the overflow menu.
struct RequestEditorToolbar: ToolbarContent {
    let request: Request
    @Binding var environments: [ApiEnvironment]
    /// Compact width has no history button in the URL bar, so the toolbar carries it.
    let isCompact: Bool
    @Binding var showingHistory: Bool
    @Binding var showingImportRequest: Bool
    @Binding var showingCodeSnippet: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            EnvironmentToolbarPicker(
                environments: $environments,
                projectId: request.projectId
            )
        }
        .keepsVisibleLongest()

        if request.type == .http {
            if isCompact {
                ToolbarItem(placement: .automatic) {
                    Button { showingHistory.toggle() } label: {
                        Label("History", systemImage: "clock.arrow.circlepath")
                    }
                }
            }
            if #available(iOS 27, macOS 26.1, *) {
                #if os(iOS)
                if isCompact {
                    // Compact bars keep the title room the editor needs; these live in the
                    // system overflow menu there, not in a menu of our own.
                    ToolbarOverflowMenu {
                        importButton
                        snippetButton
                    }
                } else {
                    lowPriorityItems
                }
                #else
                lowPriorityItems
                #endif
            } else if isCompact {
                ToolbarItem(placement: .automatic) {
                    Menu {
                        importButton
                        snippetButton
                    } label: {
                        Label("More", systemImage: "ellipsis.circle")
                    }
                }
            } else {
                ToolbarItem(placement: .automatic) { importButton }
                ToolbarItem(placement: .automatic) { snippetButton }
            }
        }
    }

    /// The system overflow menu takes these first when the bar runs out of room.
    @available(iOS 27, macOS 26.1, *)
    @ToolbarContentBuilder
    private var lowPriorityItems: some ToolbarContent {
        ToolbarItem(placement: .automatic) { importButton }
            .visibilityPriority(.low)
        ToolbarItem(placement: .automatic) { snippetButton }
            .visibilityPriority(.low)
    }

    private var importButton: some View {
        Button { showingImportRequest = true } label: {
            Label("Import Request", systemImage: "square.and.arrow.down")
        }
        .help("Import from cURL, wget, or HTTPie")
    }

    private var snippetButton: some View {
        Button { showingCodeSnippet = true } label: {
            Label("Code Snippet", systemImage: "square.and.arrow.up")
        }
        .help("Generate Code Snippet")
    }
}
