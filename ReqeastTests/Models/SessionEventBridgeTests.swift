//
//  SessionEventBridgeTests.swift
//  ReqeastTests
//

import Foundation
import ReqeastCoreBindings
import Testing
@testable import Reqeast

/// A late event from a session the user already ended (or replaced) must not touch the store.
@Suite("Session event bridges")
@MainActor
struct SessionEventBridgeTests {

    @Test func webSocketIgnoresDisconnectFromEndedSession() {
        let store = WebSocketSessionStore()
        store.handleEvent(.connected(protocol: nil))
        let logged = store.messages.count

        store.handleEvent(.disconnected(code: 1000, reason: "User disconnected"), from: WsEventBridge(store: store))

        #expect(store.isConnected)
        #expect(store.messages.count == logged)
    }

    @Test func webSocketUserDisconnectLogsOnce() {
        let store = WebSocketSessionStore()
        store.handleEvent(.connected(protocol: nil))
        let logged = store.messages.count

        store.disconnect()
        store.handleEvent(.disconnected(code: 1000, reason: "User disconnected"), from: WsEventBridge(store: store))

        #expect(store.messages.count == logged + 1)
        #expect(store.messages.last?.displayText == String(localized: "Disconnected"))
    }

    @Test func webSocketCloseCodeHasNoGroupingSeparator() {
        let store = WebSocketSessionStore()
        store.handleEvent(.disconnected(code: 1000, reason: "bye"))

        #expect(store.messages.last?.displayText.contains("[1000]") == true)
    }

    @Test func tcpIgnoresErrorFromEndedSession() {
        let store = TcpSessionStore()
        store.handleEvent(.connected)

        store.handleEvent(.error(error: "Connection reset"), from: TcpEventBridge(store: store))

        #expect(store.isConnected)
        #expect(store.error == nil)
    }

    @Test func sseIgnoresDisconnectFromEndedSession() {
        let store = SseSessionStore()
        store.handleEvent(.connected)
        let logged = store.events.count

        store.handleEvent(.disconnected(reason: "User disconnected"), from: SseEventBridge(store: store))

        #expect(store.isConnected)
        #expect(store.events.count == logged)
    }
}
