import QtQuick
import Quickshell

// Stub: ticket 03 (Bar — full waybar parity port) replaces this with the real bar.
PanelWindow {
  required property var modelData

  screen: modelData
  anchors.top: true
  anchors.left: true
  anchors.right: true
  implicitHeight: 30

  Text {
    text: "quickshell"
  }
}
