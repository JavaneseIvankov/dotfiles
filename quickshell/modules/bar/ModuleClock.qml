import QtQuick
import Quickshell
import qs.utils 1.0 as Utils

// waybar clock: format "{:%H:%M}", format-alt "{:%Y-%m-%d}".
BarModule {
  id: root

  property bool alt: false
  // #clock { background-color: #64727D }
  moduleColor: "#64727D"

  property SystemClock clock: SystemClock {
    precision: SystemClock.Minutes
    enabled: true
  }

  text: root.alt
    ? Utils.Format.clockAltText(root.clock.date)
    : Utils.Format.clockText(root.clock.hours, root.clock.minutes)

  MouseArea {
    anchors.fill: parent
    onClicked: root.alt = !root.alt
  }
}
