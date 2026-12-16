//
//  FoldReader.swift
//  Reqeast
//

import SwiftUI

extension View {
    /// Reports the vertical span, in this view's coordinates, of an active fold that runs across
    /// it horizontally (iPhone Duo partially folded like a laptop), or nil when there is none.
    /// A split that places its panes around that span keeps each pane on one side of the fold.
    func onHorizontalFoldChange(_ action: @escaping (ClosedRange<CGFloat>?) -> Void) -> some View {
        onGeometryChange(for: ClosedRange<CGFloat>?.self) { proxy in
            #if os(iOS)
            if #available(iOS 27.1, *) {
                let fold = proxy.reservedRegions(kind: .division)
                    .map(\.frame)
                    .first { $0.width > $0.height && $0.minY > 0 && $0.maxY < proxy.size.height }
                return fold.map { $0.minY...$0.maxY }
            }
            #endif
            return nil
        } action: { fold in
            action(fold)
        }
    }
}
