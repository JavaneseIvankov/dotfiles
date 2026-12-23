import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

pragma ComponentBehavior: Bound

// Keeps the screen on. That lasts as long as a visible window asks for it, so it has
// one pixel of its own: the bar can be hidden.
Scope {
  LazyLoader {
    active: Idle.isActive

    PanelWindow {
      id: window
      anchors.top: true
      anchors.left: true
      implicitWidth: 1
      implicitHeight: 1
      exclusiveZone: 0
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "shell-awake"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      IdleInhibitor {
        window: window
        enabled: true
      }
    }
  }
}
