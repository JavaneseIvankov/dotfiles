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

  Rectangle {
    id: keyBox
    anchors.left: parent.left
    anchors.leftMargin: Tokens.gap
    anchors.verticalCenter: parent.verticalCenter
    width: 22
    height: 22
    color: mouse.containsMouse ? Tokens.ui2 : Tokens.ui

    Text {
      anchors.centerIn: parent
      text: root.keyName
      textFormat: Text.PlainText
      color: Tokens.accent
      font.family: Tokens.fontFamily
      font.pixelSize: Tokens.fontSize
    }
  }

  Text {
    id: name
    anchors.left: keyBox.right
    anchors.leftMargin: Tokens.gap + 2
    anchors.verticalCenter: parent.verticalCenter
    width: Math.min(implicitWidth, mark.x - x - Tokens.gap)
    text: root.parts[1]
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Tokens.tx
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSize
  }

  Text {
    anchors.left: name.right
    anchors.leftMargin: Tokens.gap
    anchors.right: mark.left
    anchors.rightMargin: Tokens.gap
    anchors.baseline: name.baseline
    text: root.parts[2]
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Tokens.tx2
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSizeSmall
  }

  Text {
    id: mark
    anchors.right: parent.right
    anchors.rightMargin: Tokens.gap
    anchors.verticalCenter: parent.verticalCenter
    text: root.submenu ? "›" : ""
    textFormat: Text.PlainText
    color: Tokens.tx2
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSize
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
