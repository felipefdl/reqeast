//
//  RequestDataBindable.swift
//  Reqeast
//

import SwiftUI

protocol RequestDataBindable: View {
    associatedtype DataType
    var request: Request { get }
    var store: ProjectStore { get }
    func readData(from request: Request) -> DataType
    func writeData(_ data: DataType, to request: inout Request)
}

extension RequestDataBindable {
    /// The request's data as the store holds it now; custom bindings built on it (a port field's
    /// text, say) stay current for as long as an editor keeps them.
    func readData() -> DataType {
        readData(from: currentRequest)
    }

    /// The request as the store holds it now. A binding can outlive the view value that made it
    /// (AppKit-backed editors keep the first binding they get), so reads and writes go through the
    /// store instead of the captured `request`; a write from the captured copy would restore every
    /// field edited since.
    private var currentRequest: Request {
        store.requests.first { $0.id == request.id } ?? request
    }

    func binding<T>(_ keyPath: WritableKeyPath<DataType, T>) -> Binding<T> {
        Binding(
            get: { readData(from: currentRequest)[keyPath: keyPath] },
            set: { newValue in
                var updated = currentRequest
                var data = readData(from: updated)
                data[keyPath: keyPath] = newValue
                writeData(data, to: &updated)
                updated.updatedAt = Date()
                store.updateRequest(updated)
            }
        )
    }

    func updateData(_ transform: (inout DataType) -> Void) {
        var updated = currentRequest
        var data = readData(from: updated)
        transform(&data)
        writeData(data, to: &updated)
        updated.updatedAt = Date()
        store.updateRequest(updated)
    }
}
