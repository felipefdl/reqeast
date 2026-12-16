//
//  ProjectSidebarToolbar.swift
//  Reqeast
//

import SwiftUI

struct ProjectSidebarToolbar: ToolbarContent {
    /// False while the collapsed sidebar shows the welcome screen, whose buttons already add projects.
    var showsAddMenu: Bool
    var isSplitViewCollapsed: Bool
    var onNewProject: () -> Void
    var onShowSettings: () -> Void
    var onImportSpec: () -> Void
    var onImportProject: () -> Void
    @Binding var showingFolderManager: Bool

    var body: some ToolbarContent {
        #if !os(macOS)
        if isSplitViewCollapsed {
            ToolbarItem(placement: .topBarLeading) {
                settingsButton
            }
            ToolbarItem(placement: .topBarTrailing) {
                CloudSyncStatusButton()
            }
            .prefersVerticalBar()
        } else {
            // The expanded sidebar's top bar also holds add and the sidebar toggle; with Settings
            // and sync there too, "Projects" truncates (iPhone Duo inner display in landscape).
            ToolbarItem(placement: .bottomBar) {
                settingsButton
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) {
                CloudSyncStatusButton()
            }
        }
        #endif
        #if os(macOS)
        ToolbarItem(placement: .primaryAction) {
            CloudSyncStatusButton()
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button(action: onNewProject) {
                    Label("New Project", systemImage: "plus")
                }
                Button(action: onImportSpec) {
                    Label(String(localized: "Import Spec..."), systemImage: "doc.text")
                }
                .accessibilityIdentifier("spec-import-menu")
                Button(action: onImportProject) {
                    Label("Import Project...", systemImage: "square.and.arrow.down")
                }

                Divider()

                Button {
                    showingFolderManager = true
                } label: {
                    Label("Folders", systemImage: "folder")
                }
            } label: {
                Image(systemName: "plus")
            }
        }
        #else
        if showsAddMenu {
            ToolbarItem(placement: .primaryAction) {
                SidebarAddMenu(
                    onNewProject: onNewProject,
                    onImportSpec: onImportSpec,
                    onImportProject: onImportProject,
                    showingFolderManager: $showingFolderManager
                )
            }
            .keepsVisibleLongest()
        }
        #endif
    }

    #if !os(macOS)
    private var settingsButton: some View {
        Button(action: onShowSettings) {
            Label("Settings", systemImage: "gear")
        }
    }
    #endif
}
