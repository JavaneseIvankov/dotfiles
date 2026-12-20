import QtQuick
import Quickshell
import Quickshell.Wayland

pragma ComponentBehavior: Bound

// Scope allows a panel window to be attached after construction while keeping
// Idle's requested state in the shared singleton.
Scope {
  id: root

  required property var window
  required property bool enabled

  IdleInhibitor {
    window: root.window
    enabled: root.enabled
  }
}
