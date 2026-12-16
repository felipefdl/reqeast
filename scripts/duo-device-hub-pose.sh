#!/bin/bash
# Sets the iPhone Duo simulator pose by clicking Device Hub's pose buttons.
# For XCTest without `XCUIDevice.hinge` (Xcode 27.2): capture-screenshots.sh calls it as
# DUO_POSE_CMD. Playbook: scripts/SCREENSHOTS.md ("iPhone Duo").
#
#   bash scripts/duo-device-hub-pose.sh closed|open
#
# Needs: Device Hub showing the booted iPhone Duo at "Zoom To Actual Size", and
# Accessibility + Post Event for the process that runs it (a pool VM's VMPal Tools has both;
# osascript needs its own Accessibility grant to read the window frame).
# The pose buttons only appear while the pointer hovers the device pane, centered under
# the device; their offset from the window's bottom-right corner is fixed:
# Closed 388x27 pt, Open 320x27 pt. A reboot resets the pose to Closed.
set -euo pipefail

case "${1:-}" in
    closed) dx=388 ;;
    open) dx=320 ;;
    *) echo "usage: $0 closed|open" >&2; exit 2 ;;
esac
dy=27

clicker="${TMPDIR:-/tmp}/reqeast-duo-click"
if [ ! -x "$clicker" ]; then
    src="$clicker.swift"
    cat > "$src" <<'SWIFT'
import CoreGraphics
import Foundation
// reqeast-duo-click X Y (global points): hover first (reveals the pose bar), then click.
let args = CommandLine.arguments
let point = CGPoint(x: Double(args[1])!, y: Double(args[2])!)
func post(_ type: CGEventType) {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)!
        .post(tap: .cghidEventTap)
}
post(.mouseMoved)
usleep(600_000)
post(.leftMouseDown)
usleep(80_000)
post(.leftMouseUp)
SWIFT
    xcrun swiftc -O "$src" -o "$clicker"
fi

read -r x y w h < <(osascript \
    -e 'tell application "DeviceHub" to activate' \
    -e 'delay 0.5' \
    -e 'tell application "System Events" to tell process "DeviceHub" to set {p, s} to {position, size} of (first window whose name contains "iPhone Duo")' \
    -e 'return ((item 1 of p) as text) & " " & ((item 2 of p) as text) & " " & ((item 1 of s) as text) & " " & ((item 2 of s) as text)')

"$clicker" $((x + w - dx)) $((y + h - dy))
# Let SpringBoard move to the other display before the next launch.
sleep 3
