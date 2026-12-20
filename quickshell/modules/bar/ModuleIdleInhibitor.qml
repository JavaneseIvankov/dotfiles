import QtQuick
import Quickshell.Wayland
import qs.utils 1.0 as Utils

// waybar idle_inhibitor: format "{icon}",
// format-icons activated \uF06E, deactivated \uF070.
BarModule {
  id: root

  property bool activated: false

  text: Utils.Format.idleIcon(root.activated)

  IdleInhibitor {
    enabled: root.activated
  }

  MouseArea {
    anchors.fill: parent
    onClicked: root.activated = !root.activated
  }
}
