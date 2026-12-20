pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils 1.0 as Utils

Singleton {
  id: root

  property var capacity: null
  property string status: ""
  readonly property string batteryState: Utils.Format.batteryState(root.capacity, root.status)
  readonly property bool warning: root.batteryState === "warning"
  property bool blinkOn: false

  Process {
    id: sampler
    command: ["sh", "-c",
      "d=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1); "
      + "[ -n \"$d\" ] || exit 0; cat \"$d/capacity\"; echo; cat \"$d/status\""]
    stdout: StdioCollector {
      onStreamFinished: {
        var b = Utils.Format.parseBattery(text);
        if (b.capacity !== null) root.capacity = b.capacity;
        root.status = b.status;
      }
    }
  }

  Timer {
    interval: 10000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }

  Timer {
    interval: 500
    running: root.warning
    repeat: true
    onTriggered: root.blinkOn = !root.blinkOn
  }
}
