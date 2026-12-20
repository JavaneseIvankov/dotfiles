pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

Singleton {
  id: root

  property bool activated: false

  function toggle() {
    activated = !activated;
  }

  IdleInhibitor {
    enabled: root.activated
  }
}
