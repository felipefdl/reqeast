//
//  ImportExportService.swift
//  Reqeast
//

import Foundation

enum ImportFolderStrategy: String, CaseIterable {
    case mergeByName
    case createNew
    case noFolders

    var localizedName: String {
        switch self {
        case .mergeByName: return String(localized: "Merge by Name")
        case .createNew:   return String(localized: "Create New Folders")
        case .noFolders:   return String(localized: "No Folders")
        }
    }
}

/// Result of importing one project document. `credentialFailureCount` is the number of
/// requests whose credentials could not be written to the Keychain after the commit.
struct ImportOutcome {
    var project: Project
    var credentialFailureCount: Int
}

/// Result of importing a bundle. Counts aggregate across all imported projects.
struct BundleImportOutcome {
    var projects: [Project]
    var credentialFailureCount: Int
}

enum ImportFailure: Error, LocalizedError {
    /// A bundle import failed after earlier projects were already committed.
    case bundlePartiallyImported(importedCount: Int, totalCount: Int, cause: any Error)

    var errorDescription: String? {
        switch self {
        case let .bundlePartiallyImported(importedCount, totalCount, cause):
            let detail = (cause as? LocalizedError)?.errorDescription ?? cause.localizedDescription
            let format = String(
                localized: "Imported \(importedCount) of \(totalCount) projects before an error stopped the import. \(detail)"
            )
            return format
        }
    }
}

enum ImportExportService {

    // MARK: - Export

    static func prepareExportData(
        project: Project,
        requests: [Request],
        requestFolders: [RequestFolder],
        environments: [ApiEnvironment],
        includeCredentials: Bool,
        includeSecrets: Bool
    ) throws -> Data {
        let strippedRequests = requests.map { stripMessageHistory($0) }

        let exportedRequests: [ExportedRequest] = strippedRequests.map { request in
            let credentials: RequestCredentials? = if includeCredentials {
                try? KeychainService.shared.loadCredentials(for: request.id)
            } else {
                nil
            }
            return ExportedRequest(request: request, credentials: credentials)
        }

        let exportedEnvironments: [ExportedEnvironment] = environments.map { env in
            if includeSecrets {
                return ExportedEnvironment(environment: env, includesSecrets: true)
            }
            var sanitized = env
            sanitized.variables = env.variables.map { variable in
                guard variable.isSecret else { return variable }
                var cleared = variable
                cleared.value = ""
                return cleared
            }
            return ExportedEnvironment(environment: sanitized, includesSecrets: false)
        }

        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"

        let document = ExportDocument(
            version: ExportDocument.currentVersion,
            exportedAt: Date(),
            appVersion: appVersion,
            project: project,
            requests: exportedRequests,
            requestFolders: requestFolders,
            environments: exportedEnvironments
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(document)
    }

    // MARK: - Export All

    static func prepareExportAllData(
        store: ProjectStore,
        includeCredentials: Bool,
        includeSecrets: Bool
    ) throws -> Data {
        let documents: [ExportDocument] = try store.projects.filter({ $0.deletedAt == nil }).map { project in
            let data = try prepareExportData(
                project: project,
                requests: store.requests(for: project.id),
                requestFolders: store.requestFolders(for: project.id),
                environments: store.environments(for: project.id),
                includeCredentials: includeCredentials,
                includeSecrets: includeSecrets
            )
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(ExportDocument.self, from: data)
        }

        let exportedProjectIds = Set(store.projects.filter { $0.deletedAt == nil }.map(\.id))
        let projectFolders = store.folders.filter { folder in
            folder.deletedAt == nil && store.projects.contains { $0.folderId == folder.id && exportedProjectIds.contains($0.id) }
        }

        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let bundle = ExportBundle(
            version: ExportBundle.currentVersion,
            exportedAt: Date(),
            appVersion: appVersion,
            projects: documents,
            projectFolders: projectFolders
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(bundle)
    }

    // MARK: - Import Parsing

    enum ParsedImport {
        case single(ImportResult)
        case bundle(ImportBundleResult)
    }

    static func parseImportFile(at url: URL) -> ParsedImport? {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url) else { return nil }
        return parseImportData(data, fileName: url.lastPathComponent)
    }

    static func parseImportData(_ data: Data, fileName: String) -> ParsedImport? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let bundle = try? decoder.decode(ExportBundle.self, from: data) {
            return .bundle(ImportBundleResult(bundle: bundle, fileName: fileName))
        }

        if let document = try? decoder.decode(ExportDocument.self, from: data) {
            return .single(ImportResult(document: document, fileName: fileName))
        }

        return nil
    }

    /// True when `data` is a Reqeast project export (single document or bundle) rather than an API spec.
    static func isReqeastProjectFile(_ data: Data) -> Bool {
        let whitespace: Set<UInt8> = [0x20, 0x09, 0x0A, 0x0D]
        guard data.first(where: { !whitespace.contains($0) }) == UInt8(ascii: "{") else { return false }
        return parseImportData(data, fileName: "") != nil
    }

    // MARK: - Import Execution

    /// Builds the remapped project and commits it atomically with `store.performBulkImport`.
    /// Keychain credentials are written only after a successful commit.
    @MainActor
    static func performImport(
        document: ExportDocument,
        store: ProjectStore,
        importCredentials: Bool,
        importSecrets: Bool,
        folderStrategy: ImportFolderStrategy,
        projectFolderId: UUID? = nil
    ) throws -> ImportOutcome {
        let newProjectId = UUID()
        let now = Date()

        // Build folder ID mapping
        var folderIdMap: [UUID: UUID] = [:]
        var newFolders: [RequestFolder] = []

        switch folderStrategy {
        case .mergeByName:
            let existingFolders = store.requestFolders
            for folder in document.requestFolders {
                if let existing = existingFolders.first(where: {
                    $0.projectId == newProjectId && $0.name == folder.name
                }) {
                    folderIdMap[folder.id] = existing.id
                } else {
                    let newFolder = RequestFolder(
                        projectId: newProjectId, name: folder.name, color: folder.color
                    )
                    folderIdMap[folder.id] = newFolder.id
                    newFolders.append(newFolder)
                }
            }
        case .createNew:
            for folder in document.requestFolders {
                let newFolder = RequestFolder(
                    projectId: newProjectId, name: folder.name, color: folder.color
                )
                folderIdMap[folder.id] = newFolder.id
                newFolders.append(newFolder)
            }
        case .noFolders:
            break
        }

        // Remap requests
        var newRequests: [Request] = []
        var pendingCredentials: [(requestId: UUID, credentials: RequestCredentials)] = []
        for exported in document.requests {
            var request = exported.request
            request.id = UUID()
            request.projectId = newProjectId
            request.createdAt = now
            request.updatedAt = now

            if folderStrategy == .noFolders {
                request.folderId = nil
            } else if let oldFolderId = request.folderId, let newFolderId = folderIdMap[oldFolderId] {
                request.folderId = newFolderId
            } else {
                request.folderId = nil
            }

            newRequests.append(request)

            if importCredentials, let credentials = exported.credentials {
                pendingCredentials.append((request.id, credentials))
            }
        }

        // Remap environments
        var newEnvironments: [ApiEnvironment] = []
        for exported in document.environments {
            var env = exported.environment
            env.id = UUID()
            env.projectId = newProjectId

            if !importSecrets && exported.includesSecrets {
                env.variables = env.variables.map { variable in
                    guard variable.isSecret else { return variable }
                    var cleared = variable
                    cleared.value = ""
                    return cleared
                }
            }

            newEnvironments.append(env)
        }

        // Build the new project
        var newProject = document.project
        newProject.id = newProjectId
        newProject.folderId = projectFolderId
        newProject.createdAt = now
        newProject.updatedAt = now

        try store.performBulkImport(
            project: newProject,
            folders: newFolders,
            requests: newRequests,
            environments: newEnvironments
        )

        // Credentials go to the Keychain only once the import is committed.
        var credentialFailureCount = 0
        for pending in pendingCredentials {
            do {
                try KeychainService.shared.saveCredentials(pending.credentials, for: pending.requestId)
            } catch {
                credentialFailureCount += 1
            }
        }

        return ImportOutcome(project: newProject, credentialFailureCount: credentialFailureCount)
    }

    // MARK: - Bundle Import

    /// Imports each project atomically. Project folders are persisted through store APIs and
    /// assigned before each project commit. If a project fails, project folders created by this
    /// call that no imported project uses are removed and `ImportFailure.bundlePartiallyImported`
    /// (or the underlying error when nothing was imported) is thrown.
    @MainActor
    static func performBundleImport(
        bundle: ExportBundle,
        store: ProjectStore,
        importCredentials: Bool,
        importSecrets: Bool,
        folderStrategy: ImportFolderStrategy
    ) throws -> BundleImportOutcome {
        var projectFolderIdMap: [UUID: UUID] = [:]
        var createdFolders: [ProjectFolder] = []
        for folder in bundle.projectFolders {
            let newFolder = ProjectFolder(name: folder.name, color: folder.color)
            projectFolderIdMap[folder.id] = newFolder.id
            createdFolders.append(newFolder)
            store.addFolder(newFolder)
        }

        var imported: [Project] = []
        var credentialFailureCount = 0
        for document in bundle.projects {
            let targetFolderId = document.project.folderId.flatMap { projectFolderIdMap[$0] }
            do {
                let outcome = try performImport(
                    document: document,
                    store: store,
                    importCredentials: importCredentials,
                    importSecrets: importSecrets,
                    folderStrategy: folderStrategy,
                    projectFolderId: targetFolderId
                )
                imported.append(outcome.project)
                credentialFailureCount += outcome.credentialFailureCount
            } catch {
                let usedFolderIds = Set(imported.compactMap(\.folderId))
                for folder in createdFolders where !usedFolderIds.contains(folder.id) {
                    store.deleteFolder(folder)
                }
                if imported.isEmpty { throw error }
                throw ImportFailure.bundlePartiallyImported(
                    importedCount: imported.count, totalCount: bundle.projects.count, cause: error
                )
            }
        }

        return BundleImportOutcome(projects: imported, credentialFailureCount: credentialFailureCount)
    }

    // MARK: - Helpers

    private static func stripMessageHistory(_ request: Request) -> Request {
        var stripped = request
        stripped.tcpData?.messageHistory = []
        stripped.udpData?.messageHistory = []
        stripped.webSocketData?.messageHistory = []
        return stripped
    }
}
