import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar power-profiles-daemon: format "{icon}", format-icons
// default/performance \uF0E7, balanced \uF24E, power-saver \uF06C.
BarModule {
  id: root

  readonly property string profileName: Power.profileName

  text: Utils.Format.powerProfileIcon(root.profileName)

  // Cycle through available profiles on click.
  MouseArea {
    anchors.fill: parent
    onClicked: {
      Power.cycle();
    }
  }
}
