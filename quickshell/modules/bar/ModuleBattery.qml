import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar battery: format "{capacity}% {icon}", format-charging "{capacity}% \u{F0084}",
// states warning 30 / critical 15, #battery.charging background #26A65B,
// #battery.warning:not(.charging) blinks between #f53c3c and white.
BarModule {
  id: root

  readonly property string batteryState: Utils.Format.batteryState(Battery.capacity, Battery.status)
  readonly property bool warning: batteryState === "warning"

  text: Utils.Format.batteryText(Battery.capacity, Battery.status)

  // #battery.charging { color: white; background-color: #26A65B }
  // #battery.warning:not(.charging) blinks between #f53c3c/white and #ffffff/black.
  moduleColor: {
    if (root.batteryState === "charging") return "#26A65B";
    if (root.warning) return Battery.blinkOn ? "#ffffff" : "#f53c3c";
    return Qt.rgba(0, 0, 0, 0.5);
  }
  textColor: (root.warning && Battery.blinkOn) ? "black" : "white"

}
