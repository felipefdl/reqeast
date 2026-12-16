//
//  KeyboardDismissModifier.swift
//  Reqeast
//

#if !os(macOS)
import SwiftUI
import UIKit

/// Hide-keyboard button in the navigation toolbar while the software keyboard is up, as Notes
/// shows Done while editing. A `.keyboard` item floats over content on iOS 26+ without insetting
/// it, and on short heights (Duo outer display or iPhone in landscape) the editor cannot shrink
/// above the keyboard, so anything pinned to the keyboard covers the composer's buttons. The
/// navigation bar has its own room, horizontal or vertical on iPhone Duo.
struct KeyboardDismissToolbar: ViewModifier {
    @State private var isKeyboardVisible = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if isKeyboardVisible {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Hide Keyboard", systemImage: "keyboard.chevron.compact.down") {
                            UIApplication.shared.sendAction(
                                #selector(UIResponder.resignFirstResponder),
                                to: nil, from: nil, for: nil
                            )
                        }
                    }
                    .keepsVisibleLongest()
                }
            }
            .task {
                let name = UIResponder.keyboardWillShowNotification
                for await _ in NotificationCenter.default.notifications(named: name) {
                    isKeyboardVisible = true
                }
            }
            .task {
                let name = UIResponder.keyboardWillHideNotification
                for await _ in NotificationCenter.default.notifications(named: name) {
                    isKeyboardVisible = false
                }
            }
    }
}

extension View {
    func keyboardDismissToolbar() -> some View {
        modifier(KeyboardDismissToolbar())
    }
}
#endif
