import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// A plain clickable word.
Rectangle {
  id: root

  required property string text
  property bool active: false
  signal clicked()

  implicitWidth: caption.implicitWidth + Tokens.gap * 2
  implicitHeight: Tokens.rowHeight
  color: mouse.containsMouse ? Tokens.ui2 : "transparent"

  Text {
    id: caption
    anchors.centerIn: parent
    text: root.text
    textFormat: Text.PlainText
    color: root.active ? Tokens.accent : mouse.containsMouse ? Tokens.tx : Tokens.tx2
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
