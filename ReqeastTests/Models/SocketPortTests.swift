//
//  SocketPortTests.swift
//  ReqeastTests
//

import Testing
@testable import Reqeast

@Suite("SocketPort")
struct SocketPortTests {

    @Test(arguments: [("4242", 4242), ("42a42", 4242), ("abc", 0), ("", 0), ("99999999999", 999_999)])
    func parseKeepsDigitsOnly(text: String, expected: Int) {
        #expect(SocketPort.parse(text) == expected)
    }

    @Test(arguments: [1, 4242, 65535])
    func validatedAcceptsPortRange(port: Int) {
        #expect(SocketPort.validated(port) == UInt16(port))
    }

    @Test(arguments: [0, -1, 65536, 999_999])
    func validatedRejectsOutOfRange(port: Int) {
        #expect(SocketPort.validated(port) == nil)
    }

    @Test @MainActor func tcpConnectWithOutOfRangePortReportsInvalidConfig() {
        let store = TcpSessionStore()
        store.connect(host: "127.0.0.1", port: 70000, useTls: false, allowInsecureTls: false, timeoutSecs: 5)

        #expect(store.error?.kind == .invalidConfig)
        #expect(store.error?.message.contains("70000") == true)
        #expect(!store.isConnecting)
    }

    @Test @MainActor func udpStartWithOutOfRangeBindPortReportsInvalidConfig() {
        let store = UdpSessionStore()
        store.start(host: "127.0.0.1", port: 9999, bindPort: 70000)

        #expect(store.error?.kind == .invalidConfig)
        #expect(!store.isListening)
    }
}
