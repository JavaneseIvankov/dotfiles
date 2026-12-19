import QtQuick
import "Format.js" as F

// waybar "niri/workspaces".
Row {
  id: root

  required property var niri
  property string output: ""

  spacing: 0

  Repeater {
    model: root.niri.workspacesOnOutput(root.output)

    delegate: Rectangle {
      id: wsButton

      required property var modelData

      color: "transparent"
      implicitHeight: 26
      implicitWidth: wsLabel.implicitWidth + 10

      Text {
        id: wsLabel
        anchors.centerIn: parent
        color: "white"
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 13
        text: F.workspaceLabel(wsButton.modelData)
      }

      // #workspaces button.active { border-bottom: 2px solid white }
      // #workspaces button.urgent { border-bottom: 4px solid red }
      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: F.workspaceUrgent(wsButton.modelData) ? 4 : 2
        color: F.workspaceUrgent(wsButton.modelData)
          ? "red"
          : (F.workspaceActive(wsButton.modelData) ? "white" : "transparent")
        visible: F.workspaceUrgent(wsButton.modelData) || F.workspaceActive(wsButton.modelData)
      }
    }
  }
}
