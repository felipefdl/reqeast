//
//  RequestDataBindableTests.swift
//  ReqeastTests
//

import Foundation
import SwiftUI
import Testing
@testable import Reqeast

/// Stands in for a protocol request view: it holds the `Request` value it was created with, as the
/// real views do, while editors keep the bindings it hands out.
private struct GrpcFieldsView: RequestDataBindable {
    let store: ProjectStore
    let request: Request

    var body: some View { EmptyView() }

    func readData(from request: Request) -> GrpcRequestData {
        request.grpcData ?? GrpcRequestData()
    }

    func writeData(_ data: GrpcRequestData, to request: inout Request) {
        request.grpcData = data
    }
}

@Suite("RequestDataBindable")
@MainActor
struct RequestDataBindableTests {
    private func makeStore() -> (ProjectStore, Request) {
        var request = Request(projectId: UUID(), name: "Greeter", type: .grpc)
        request.grpcData = GrpcRequestData()
        return (ProjectStore.mock(requests: [request]), request)
    }

    private func stored(_ store: ProjectStore, _ id: UUID) throws -> GrpcRequestData {
        try #require(store.requests.first { $0.id == id }?.grpcData)
    }

    @Test func bindingWriteKeepsFieldsChangedSinceTheViewWasMade() throws {
        let (store, request) = makeStore()
        let bodyEditor = GrpcFieldsView(store: store, request: request).binding(\.requestBodyJSON)

        // Other controls change the request after the body editor captured its binding.
        let connectionBar = GrpcFieldsView(store: store, request: request)
        connectionBar.binding(\.authority).wrappedValue = "localhost:50051"
        connectionBar.binding(\.schemaSource).wrappedValue = .reflection
        connectionBar.binding(\.service).wrappedValue = "helloworld.Greeter"
        connectionBar.binding(\.method).wrappedValue = "SayHello"

        bodyEditor.wrappedValue = #"{"name":"Reqeast"}"#

        let data = try stored(store, request.id)
        #expect(data.requestBodyJSON == #"{"name":"Reqeast"}"#)
        #expect(data.authority == "localhost:50051")
        #expect(data.schemaSource == .reflection)
        #expect(data.service == "helloworld.Greeter")
        #expect(data.method == "SayHello")
    }

    @Test func bindingReadsTheStoredValue() {
        let (store, request) = makeStore()
        let authority = GrpcFieldsView(store: store, request: request).binding(\.authority)

        GrpcFieldsView(store: store, request: request).binding(\.authority).wrappedValue = "api.example.com:443"

        #expect(authority.wrappedValue == "api.example.com:443")
    }

    @Test func consecutiveKeystrokesThroughOneBindingAllLand() throws {
        let (store, request) = makeStore()
        let bodyEditor = GrpcFieldsView(store: store, request: request).binding(\.requestBodyJSON)
        let authority = GrpcFieldsView(store: store, request: request).binding(\.authority)

        for (index, character) in "{}".enumerated() {
            bodyEditor.wrappedValue += String(character)
            authority.wrappedValue = "host\(index):443"
        }

        let data = try stored(store, request.id)
        #expect(data.requestBodyJSON == "{}")
        #expect(data.authority == "host1:443")
    }

    /// A hand-built binding over `readData()`, like the socket port fields, reads what the last
    /// keystroke stored rather than the view's first copy.
    @Test func readDataReflectsTheStoredRequest() {
        let (store, request) = makeStore()
        let view = GrpcFieldsView(store: store, request: request)
        let timeout = Binding(
            get: { String(view.readData().timeoutSeconds) },
            set: { text in view.updateData { $0.timeoutSeconds = Int(text) ?? 0 } }
        )

        for text in ["4", "44", "443"] {
            timeout.wrappedValue = text
        }

        #expect(timeout.wrappedValue == "443")
    }

    @Test func updateDataKeepsFieldsChangedSinceTheViewWasMade() throws {
        let (store, request) = makeStore()
        let staleView = GrpcFieldsView(store: store, request: request)

        GrpcFieldsView(store: store, request: request).binding(\.authority).wrappedValue = "localhost:50051"
        staleView.updateData { $0.rpcKind = .serverStreaming }

        let data = try stored(store, request.id)
        #expect(data.rpcKind == .serverStreaming)
        #expect(data.authority == "localhost:50051")
    }
}
