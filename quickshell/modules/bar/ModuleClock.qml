import QtQuick
import qs.utils 1.0 as Utils
import qs.services
import qs.components

// waybar clock: format "{:%H:%M}", format-alt "{:%Y-%m-%d}".
BarModule {
  id: root

  property bool alt: false
  // #clock { background-color: #64727D }
  moduleColor: "#64727D"

  text: root.alt
    ? Utils.Format.clockAltText(Time.date)
    : Utils.Format.clockText(Time.hours, Time.minutes)

  MouseArea {
    anchors.fill: parent
    onClicked: root.alt = !root.alt
  }
}
