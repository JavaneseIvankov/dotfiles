import QtQuick
import Quickshell
import "Format.js" as F

// waybar clock: format "{:%H:%M}", format-alt "{:%Y-%m-%d}".
Module {
  id: root

  property bool alt: false
  // #clock { background-color: #64727D }
  moduleColor: "#64727D"

  property SystemClock clock: SystemClock {
    precision: SystemClock.Minutes
    enabled: true
  }

  text: root.alt
    ? F.clockAltText(root.clock.date)
    : F.clockText(root.clock.hours, root.clock.minutes)

  MouseArea {
    anchors.fill: parent
    onClicked: root.alt = !root.alt
  }
}
