//
//  PlatformHelpers.swift
//  Reqeast
//

import SwiftUI

extension EnvironmentValues {
    /// True while the root `NavigationSplitView` shows one column at a time (compact width:
    /// iPhone, the iPhone Duo outer display, a narrow iPad window). Then the sidebar is the only
    /// pane on screen and owns the empty state. `ProjectManagerView` sets it from the window's
    /// size class, which changes live as iPhone Duo folds or a window resizes.
    @Entry var isSplitViewCollapsed = false
}

extension ToolbarContent {
    /// Keeps the item in the bar longest when space runs out: vertical bars on iPhone Duo,
    /// a narrow window, or a toolbar with more items than fit.
    @ToolbarContentBuilder
    func keepsVisibleLongest() -> some ToolbarContent {
        if #available(iOS 27, macOS 26.1, *) {
            visibilityPriority(.high)
        } else {
            self
        }
    }

    /// Lets an item whose content is a custom view (not a plain title and symbol) join the
    /// vertical bar on iPhone Duo instead of staying in a horizontal bar.
    @ToolbarContentBuilder
    func prefersVerticalBar() -> some ToolbarContent {
        #if os(iOS)
        if #available(iOS 27.1, *) {
            axisBehavior(.verticalPreferred)
        } else {
            self
        }
        #else
        self
        #endif
    }
}
