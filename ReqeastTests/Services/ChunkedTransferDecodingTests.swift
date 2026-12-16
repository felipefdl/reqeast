//
//  ChunkedTransferDecodingTests.swift
//  ReqeastTests
//

import Foundation
import Testing
@testable import Reqeast

@Suite("ChunkedTransferDecoding")
struct ChunkedTransferDecodingTests {

    @Test func joinsChunksAndStopsAtZeroChunk() throws {
        let body = Data("7\r\n{\"opena\r\nA;ext=1\r\npi\":\"3.0\"}\r\n0\r\nX-Trailer: 1\r\n\r\n".utf8)
        let decoded = try ChunkedTransferDecoding.decode(body)
        #expect(String(decoding: decoded, as: UTF8.self) == "{\"openapi\":\"3.0\"}")
    }

    @Test func rejectsTruncatedChunk() {
        let body = Data("10\r\nshort\r\n".utf8)
        #expect(throws: SafeFetchError.invalidResponse) {
            try ChunkedTransferDecoding.decode(body)
        }
    }
}
