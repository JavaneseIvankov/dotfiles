import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar idle_inhibitor: format "{icon}",
// format-icons activated \uF06E, deactivated \uF070.
BarModule {
  text: Utils.Format.idleIcon(Idle.activated)

  MouseArea {
    anchors.fill: parent
    onClicked: Idle.toggle()
  }
}
