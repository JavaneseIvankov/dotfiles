import QtQuick
import Quickshell.Io
import qs.utils 1.0 as Utils

// waybar battery: format "{capacity}% {icon}", format-charging "{capacity}% \u{F0084}",
// states warning 30 / critical 15, #battery.charging background #26A65B,
// #battery.warning:not(.charging) blinks between #f53c3c and white.
BarModule {
  id: root

  property var capacity: null
  property string status: ""
  property bool blinkOn: false

  readonly property string batteryState: Utils.Format.batteryState(root.capacity, root.status)
  readonly property bool warning: batteryState === "warning"

  text: Utils.Format.batteryText(root.capacity, root.status)

  // #battery.charging { color: white; background-color: #26A65B }
  // #battery.warning:not(.charging) blinks between #f53c3c/white and #ffffff/black.
  moduleColor: {
    if (root.batteryState === "charging") return "#26A65B";
    if (root.warning) return root.blinkOn ? "#ffffff" : "#f53c3c";
    return Qt.rgba(0, 0, 0, 0.5);
  }
  textColor: (root.warning && root.blinkOn) ? "black" : "white"

  property Process sampler: Process {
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

  property Timer poll: Timer {
    interval: 10000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }

  // waybar blink: 0.5s, steps(12), alternate -> toggles background/foreground.
  property Timer blink: Timer {
    interval: 500
    running: root.warning
    repeat: true
    onTriggered: root.blinkOn = !root.blinkOn
  }
}
