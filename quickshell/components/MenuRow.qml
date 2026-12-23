import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// One entry in a menu: key, label, optional dim note, and a mark for submenus.
Rectangle {
  id: root

  required property string keyName
  required property string label
  property bool submenu: false
  signal clicked()

  // "File Manager (Yazi)" -> "File Manager" plus a dim "Yazi".
  readonly property var parts: /^(.*?)\s*\((.*)\)$/.exec(label) || [label, label, ""]

  implicitHeight: Tokens.rowHeight
  color: mouse.containsMouse ? Tokens.ui : "transparent"
  Accessible.role: Accessible.MenuItem
  Accessible.name: label
  Accessible.onPressAction: clicked()

  Rectangle {
    id: keyBox
    anchors.left: parent.left
    anchors.leftMargin: Tokens.gap
    anchors.verticalCenter: parent.verticalCenter
    width: height
    height: Tokens.rowHeight - Tokens.gap
    radius: Tokens.radiusSmall
    color: mouse.containsMouse ? Tokens.ui2 : Tokens.ui

    ShellText {
      anchors.centerIn: parent
      text: root.keyName
    }
  }

  ShellText {
    id: name
    anchors.left: keyBox.right
    anchors.leftMargin: Tokens.gap + Tokens.mark
    anchors.verticalCenter: parent.verticalCenter
    width: Math.min(implicitWidth, mark.x - x - Tokens.gap)
    text: root.parts[1]
  }

  ShellText {
    anchors.left: name.right
    anchors.leftMargin: Tokens.gap
    anchors.right: mark.left
    anchors.rightMargin: Tokens.gap
    anchors.baseline: name.baseline
    text: root.parts[2]
    small: true
    color: mouse.containsMouse ? Tokens.tx : Tokens.tx2
  }

  ShellText {
    id: mark
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap
    anchors.verticalCenter: parent.verticalCenter
    text: root.submenu ? "›" : ""
    color: mouse.containsMouse ? Tokens.tx : Tokens.tx2
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
