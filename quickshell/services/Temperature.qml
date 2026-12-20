pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils 1.0 as Utils

Singleton {
  id: root

  property var celsius: null
  readonly property int criticalThreshold: 80
  readonly property bool critical: Utils.Format.temperatureCritical(root.celsius, root.criticalThreshold)

  Process {
    id: sampler
    command: ["sh", "-c",
      "cat /sys/class/hwmon/hwmon*/temp1_input /sys/class/thermal/thermal_zone*/temp 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: root.celsius = Utils.Format.pickTemperature(Utils.Format.parseTempList(text));
    }
  }

  Timer {
    interval: 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
