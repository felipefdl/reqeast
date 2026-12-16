//
//  ProjectManagerSidebarContent.swift
//  Reqeast
//

import SwiftUI

/// Sidebar column: the project list, then the chosen project's requests.
///
/// On iOS the requests are a push in a `NavigationStack` whose path is derived from
/// `selectedProjectId`, so the selection stays the one source of truth. In compact width the
/// collapsed split view merges this stack with the detail column (projects, requests, editor),
/// each level with the system back button and edge swipe-back. In regular width (iPad, the iPhone
/// Duo inner display) the push stays inside the sidebar beside the editor. The detail column keeps
/// its identity either way, so editor state survives fold and unfold.
struct ProjectManagerSidebarContent: View {
    var store: ProjectStore
    var selectedProject: Project?
    @Binding var selectedProjectId: Project.ID?
    @Binding var selectedRequestId: Request.ID?
    @Binding var showingSettings: Bool
    @Binding var showingFilePicker: Bool
    @Binding var showingSpecImport: Bool
    @Binding var projectToExport: Project?
    @Binding var specExportTarget: SpecExportTarget?
    var onNewProject: () -> Void
    var onExportSpec: (Project, SpecExportKind) -> Void

    var body: some View {
        #if os(macOS)
        if let project = selectedProject {
            requestList(for: project)
                .toolbar {
                    ToolbarItem(placement: .navigation) {
                        Button {
                            selectedProjectId = nil
                            selectedRequestId = nil
                        } label: {
                            Label("Projects", systemImage: "chevron.backward")
                        }
                    }
                    .keepsVisibleLongest()
                }
        } else {
            projectList
        }
        #else
        NavigationStack(path: projectPath) {
            projectList
                .navigationDestination(for: ProjectRoute.self) { route in
                    if let project = selectedProject, project.id == route.id {
                        requestList(for: project)
                    }
                }
        }
        #endif
    }

    #if !os(macOS)
    private struct ProjectRoute: Hashable {
        let id: Project.ID
    }

    /// Pushed while a live project is selected; popping (back button or swipe) clears the selection.
    private var projectPath: Binding<[ProjectRoute]> {
        Binding(
            get: { selectedProject.map { [ProjectRoute(id: $0.id)] } ?? [] },
            set: { path in selectedProjectId = path.last?.id }
        )
    }
    #endif

    private func requestList(for project: Project) -> some View {
        RequestListView(
            store: store,
            project: project,
            selectedRequestId: $selectedRequestId
        )
    }

    private var projectList: some View {
        ProjectSidebarView(
            store: store,
            selectedProjectId: $selectedProjectId,
            onNewProject: onNewProject,
            onShowSettings: { showingSettings = true },
            onImportSpec: { showingSpecImport = true },
            onImportProject: { showingFilePicker = true },
            onExportProject: { project in projectToExport = project },
            onExportSpec: onExportSpec
        )
    }
}
