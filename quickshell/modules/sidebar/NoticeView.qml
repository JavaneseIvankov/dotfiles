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
  color: Tokens.ui
  border.width: mouse.containsMouse ? Tokens.mark : Tokens.border
  border.color: Tokens.attention
  Accessible.role: Accessible.AlertMessage
  Accessible.name: `${name.text} ${needs.text}`
  Accessible.onPressAction: chosen()

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.chosen()
  }

  Row {
    id: row
    x: Tokens.gap + Tokens.mark
    height: parent.height
    spacing: Tokens.gap

    Rectangle {
      id: dot
      anchors.verticalCenter: parent.verticalCenter
      width: Tokens.dotSize
      height: Tokens.dotSize
      color: Tokens.attention
    }

    ShellText {
      id: name
      anchors.verticalCenter: parent.verticalCenter
      // The name gives way, "needs you" does not.
      width: Math.max(0, Math.min(implicitWidth, Tokens.noticeNameWidth,
        root.maximumWidth - dot.width - needs.width - close.width - Tokens.gap * 4))
      text: root.session ? root.session.name : ""
    }

    ShellText {
      id: needs
      anchors.verticalCenter: parent.verticalCenter
      text: "needs you"
      color: Tokens.attention
    }
  }

  TextButton {
    id: close
    objectName: "dismiss"
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    framed: false
    strong: true
    implicitHeight: Tokens.rowHeight - Tokens.border
    text: "×"
    onClicked: root.dismissed()
  }
}
