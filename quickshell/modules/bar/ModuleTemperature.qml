import QtQuick
import Quickshell.Io
import qs.utils 1.0 as Utils

// waybar temperature: format "{temperatureC}\u00b0C {icon}", critical-threshold 80.
BarModule {
  id: root

  property var celsius: null
  property int criticalThreshold: 80

  text: Utils.Format.temperatureText(root.celsius)
  // waybar/style.css defines no colour for the temperature module, so the
  // critical threshold stays a computed state only (format-critical is
  // commented out in config.niri.jsonc).
  readonly property bool critical: Utils.Format.temperatureCritical(root.celsius, root.criticalThreshold)

  property Process sampler: Process {
    id: sampler
    // Hottest readable sensor across hwmon and thermal zones.
    command: ["sh", "-c",
      "cat /sys/class/hwmon/hwmon*/temp1_input /sys/class/thermal/thermal_zone*/temp 2>/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.celsius = Utils.Format.pickTemperature(Utils.Format.parseTempList(text));
      }
    }
  }

  property Timer poll: Timer {
    interval: 5000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: sampler.running = true
  }
}
