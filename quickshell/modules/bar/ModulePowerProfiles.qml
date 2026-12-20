import QtQuick
import Quickshell.Services.UPower
import qs.utils 1.0 as Utils

// waybar power-profiles-daemon: format "{icon}", format-icons
// default/performance \uF0E7, balanced \uF24E, power-saver \uF06C.
BarModule {
  id: root

  readonly property string profileName: PowerProfile.toString(PowerProfiles.profile)

  text: Utils.Format.powerProfileIcon(root.profileName)

  // Cycle through available profiles on click.
  MouseArea {
    anchors.fill: parent
    onClicked: {
      var cur = PowerProfiles.profile;
      if (cur === PowerProfile.PowerSaver) PowerProfiles.profile = PowerProfile.Balanced;
      else if (cur === PowerProfile.Balanced) PowerProfiles.profile = PowerProfile.PowerSaver;
      else PowerProfiles.profile = PowerProfile.Balanced;
    }
  }
}
