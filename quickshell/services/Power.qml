pragma Singleton

import Quickshell
import Quickshell.Services.UPower

Singleton {
  // Without the service every machine claims to be "balanced".
  readonly property bool available: UPower.displayDevice?.ready ?? false
  readonly property string profileName: ({
    [PowerProfile.PowerSaver]: "power saver", [PowerProfile.Balanced]: "balanced", [PowerProfile.Performance]: "performance"
  })[PowerProfiles.profile] ?? ""

  function step(direction) {
    const all = [PowerProfile.PowerSaver, PowerProfile.Balanced];
    if (PowerProfiles.hasPerformanceProfile) all.push(PowerProfile.Performance);
    const at = all.indexOf(PowerProfiles.profile);
    PowerProfiles.profile = all[(at + direction + all.length) % all.length];
  }
}
