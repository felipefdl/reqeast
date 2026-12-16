//
//  SocketPort.swift
//  Reqeast
//

import Foundation

/// TCP and UDP port numbers as typed into a port field and handed to the networking core.
enum SocketPort {
    /// The digits of `text` as a port number. Other characters are dropped; text without digits is 0,
    /// which `validated` rejects.
    static func parse(_ text: String) -> Int {
        Int(text.filter { ("0"..."9").contains($0) }.prefix(6)) ?? 0
    }

    /// `port` as the core's `UInt16`, or nil when it is outside 1...65535.
    static func validated(_ port: Int) -> UInt16? {
        guard let value = UInt16(exactly: port), value > 0 else { return nil }
        return value
    }

    /// The invalid-configuration error for a port `validated` rejected, naming the accepted range.
    static func outOfRangeError(_ port: Int) -> RequestError {
        let shown = String(port)
        return RequestError.from(
            message: String(localized: "Port \(shown) is out of range. Use a port from 1 to 65535."),
            kind: .invalidConfig
        )
    }
}
