//
//  ProjectSidebarList.swift
//  Reqeast
//

import SwiftUI

struct ProjectSidebarList: View {
    @Bindable var store: ProjectStore
    @Binding var selectedProjectId: Project.ID?
    @Binding var editingProject: Project?
    var onExportProject: ((Project) -> Void)?
    var onExportSpec: ((Project, SpecExportKind) -> Void)?

    var body: some View {
        #if os(macOS)
        List(selection: $selectedProjectId) {
            projectSections
        }
        #else
        // Picking a project pushes its requests inside the sidebar's stack. Rows are buttons,
        // not list selection: a selection in a collapsed split view pushes the detail column.
        List {
            projectSections
        }
        .refreshable { await CloudSyncService.shared.syncChanges() }
        #endif
    }

    @ViewBuilder
    private var projectSections: some View {
        Section {
            ForEach(store.unfolderedProjects) { project in
                row(for: project)
            }
        }
        ForEach(store.sortedFolders) { folder in
            Section {
                ForEach(store.projects(in: folder)) { project in
                    row(for: project)
                }
            } header: {
                FolderSectionHeader(store: store, folder: folder)
            }
        }
    }

    private func row(for project: Project) -> some View {
        #if os(macOS)
        ProjectListRow(
            project: project,
            store: store,
            selectedProjectId: $selectedProjectId,
            editingProject: $editingProject,
            onExportProject: onExportProject,
            onExportSpec: onExportSpec
        )
        #else
        ProjectButtonRow(
            project: project,
            store: store,
            selectedProjectId: $selectedProjectId,
            editingProject: $editingProject,
            onExportProject: onExportProject,
            onExportSpec: onExportSpec
        )
        #endif
    }
}
