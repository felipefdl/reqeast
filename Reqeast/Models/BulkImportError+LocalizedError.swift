//
//  BulkImportError+LocalizedError.swift
//  Reqeast
//

import Foundation

extension BulkImportError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            String(localized: "An item in this file could not be prepared for sync. Nothing was imported.")
        case .recordTooLarge:
            String(localized: "An item in this file is too large to sync. Nothing was imported.")
        case .localPersistFailed:
            String(localized: "The imported data could not be saved. Nothing was imported.")
        case .projectNotFound:
            String(localized: "The project could not be found.")
        }
    }
}
