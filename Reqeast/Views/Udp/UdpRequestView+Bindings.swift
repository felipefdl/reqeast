//
//  UdpRequestView+Bindings.swift
//  Reqeast
//

import SwiftUI

extension UdpRequestFullView {
    var portBinding: Binding<String> {
        Binding(
            get: { udpData.port == 0 ? "" : String(udpData.port) },
            set: { newValue in
                updateData { $0.port = SocketPort.parse(newValue) }
            }
        )
    }
}
