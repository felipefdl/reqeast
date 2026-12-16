//
//  KeyboardCrampedReader.swift
//  Reqeast
//

#if !os(macOS)
import SwiftUI
import UIKit

extension View {
    /// Sets `isCramped` while the software keyboard is up and this view, laid out above it, is
    /// shorter than `minHeight`: iPhone in landscape, or the iPhone Duo outer display in landscape.
    /// Editors then collapse secondary chrome (connection bar, tab picker) so the focused field
    /// stays in view. Measure a view that respects the keyboard safe area, and collapse only
    /// views inside it, so the measurement does not depend on what it hides.
    func keyboardCramped(_ isCramped: Binding<Bool>, below minHeight: CGFloat = 300) -> some View {
        modifier(KeyboardCrampedReader(isCramped: isCramped, minHeight: minHeight))
    }
}

private struct KeyboardCrampedReader: ViewModifier {
    @Binding var isCramped: Bool
    let minHeight: CGFloat
    @State private var isKeyboardVisible = false
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                height = newHeight
                update()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                isKeyboardVisible = true
                update()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                isKeyboardVisible = false
                update()
            }
    }

    private func update() {
        let cramped = isKeyboardVisible && height > 0 && height < minHeight
        guard cramped != isCramped else { return }
        withAnimation(.easeInOut(duration: 0.2)) { isCramped = cramped }
    }
}
#endif
