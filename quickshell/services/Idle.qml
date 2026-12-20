pragma Singleton

import QtQuick
import Quickshell
Singleton {
  id: root

  property bool activated: false

  readonly property bool isActive: root.activated

  function toggle() {
    root.activated = !root.activated;
  }
}
