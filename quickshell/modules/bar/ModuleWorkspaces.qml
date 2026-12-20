import QtQuick
import qs.utils 1.0 as Utils
import qs.components

pragma ComponentBehavior: Bound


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
        text: Utils.Format.workspaceLabel(wsButton.modelData)
      }

      // #workspaces button.active { border-bottom: 2px solid white }
      // #workspaces button.urgent { border-bottom: 4px solid red }
      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Utils.Format.workspaceUrgent(wsButton.modelData) ? 4 : 2
        color: Utils.Format.workspaceUrgent(wsButton.modelData)
          ? "red"
          : (Utils.Format.workspaceActive(wsButton.modelData) ? "white" : "transparent")
        visible: Utils.Format.workspaceUrgent(wsButton.modelData) || Utils.Format.workspaceActive(wsButton.modelData)
      }
    }
  }
}
