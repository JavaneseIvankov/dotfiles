import QtQuick
import Quickshell.Wayland
import "Format.js" as F

// waybar idle_inhibitor: format "{icon}",
// format-icons activated \uF06E, deactivated \uF070.
Module {
  id: root

  property bool activated: false

  text: F.idleIcon(root.activated)

  IdleInhibitor {
    enabled: root.activated
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.activated = !root.activated
  }
}
