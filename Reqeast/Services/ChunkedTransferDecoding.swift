//
//  ChunkedTransferDecoding.swift
//  Reqeast
//

import Foundation

/// Decodes an HTTP/1.1 `Transfer-Encoding: chunked` body for SafeFetch's pinned transport, which
/// reads raw HTTP from the socket.
nonisolated enum ChunkedTransferDecoding {
    /// The payload of `body`: each chunk is a hex size line (extensions after `;` ignored), its data,
    /// and a CRLF, ending with a zero-size chunk. Trailer fields after it are dropped.
    static func decode(_ body: Data) throws -> Data {
        let crlf = Data([0x0D, 0x0A])
        var decoded = Data()
        var index = body.startIndex
        while true {
            guard let lineEnd = body.range(of: crlf, in: index..<body.endIndex) else {
                throw SafeFetchError.invalidResponse
            }
            guard let sizeLine = String(bytes: body[index..<lineEnd.lowerBound], encoding: .ascii) else {
                throw SafeFetchError.invalidResponse
            }
            let sizeText = sizeLine.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
                .first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            guard let size = Int(sizeText, radix: 16), size >= 0 else {
                throw SafeFetchError.invalidResponse
            }
            if size == 0 {
                return decoded
            }
            let chunkStart = lineEnd.upperBound
            guard body.distance(from: chunkStart, to: body.endIndex) >= size + crlf.count else {
                throw SafeFetchError.invalidResponse
            }
            let chunkEnd = body.index(chunkStart, offsetBy: size)
            decoded.append(body[chunkStart..<chunkEnd])
            index = body.index(chunkEnd, offsetBy: crlf.count)
        }
    }
}
