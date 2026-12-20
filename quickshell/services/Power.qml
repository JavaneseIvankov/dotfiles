pragma Singleton

import Quickshell
import Quickshell.Services.UPower

Singleton {
  readonly property string profileName: PowerProfile.toString(PowerProfiles.profile)

  function cycle() {
    var cur = PowerProfiles.profile;
    if (cur === PowerProfile.PowerSaver) PowerProfiles.profile = PowerProfile.Balanced;
    else if (cur === PowerProfile.Balanced) PowerProfiles.profile = PowerProfile.PowerSaver;
    else PowerProfiles.profile = PowerProfile.Balanced;
  }
}
