import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// "quickshell-explore needs you": click goes there, × only hides the message.
Rectangle {
  id: root

  required property var session
  property real maximumWidth: Tokens.sidebarWidth
  signal chosen()
  signal dismissed()

  implicitWidth: Math.min(Tokens.sidebarWidth, maximumWidth, row.implicitWidth + Tokens.gap * 2 + close.width)
  implicitHeight: Tokens.rowHeight + Tokens.border
  color: mouse.containsMouse ? Tokens.ui2 : Tokens.ui
  border.width: Tokens.border
  border.color: Tokens.attention

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.chosen()
  }

  Row {
    id: row
    x: Tokens.gap + 2
    height: parent.height
    spacing: Tokens.gap

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: 8
      height: 8
      color: Tokens.attention
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(0, Math.min(implicitWidth, 220, root.maximumWidth - 160))
      text: root.session ? root.session.name : ""
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: Tokens.tx
      font.family: Tokens.fontFamily
      font.pixelSize: Tokens.fontSize
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: "needs you"
      color: Tokens.attention
      font.family: Tokens.fontFamily
      font.pixelSize: Tokens.fontSize
    }
  }

  TextButton {
    id: close
    objectName: "dismiss"
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    implicitHeight: Tokens.rowHeight - Tokens.border
    text: "×"
    onClicked: root.dismissed()
  }
}
