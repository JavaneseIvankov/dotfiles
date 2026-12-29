import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// "! quickshell-explore needs you": click goes there, × only hides the message.
Rectangle {
  id: root

  required property var session
  property real maximumWidth: Tokens.sidebarWidth
  signal chosen()
  signal dismissed()

  implicitWidth: Math.min(maximumWidth, row.implicitWidth + Tokens.gap * 2 + close.width)
  implicitHeight: Tokens.barHeight
  color: mouse.containsMouse ? Tokens.ui : Tokens.bg
  Accessible.role: Accessible.AlertMessage
  Accessible.name: `${name.text} ${needs.text}`
  Accessible.onPressAction: chosen()

  ClickArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton // it stands where the "waiting" button was
    onChosen: root.chosen()
  }

  Row {
    id: row
    x: Tokens.gap
    height: parent.height
    spacing: Tokens.gap

    Mark {
      id: mark
      anchors.verticalCenter: parent.verticalCenter
      size: Tokens.iconSize
      state: "needs"
    }

    ShellText {
      id: name
      anchors.verticalCenter: parent.verticalCenter
      // The name gives way, "needs you" does not.
      width: Math.max(0, Math.min(implicitWidth, Tokens.noticeNameWidth,
        root.maximumWidth - mark.width - needs.width - close.width - Tokens.gap * 4))
      text: root.session ? root.session.name : ""
      font.weight: Tokens.bold
      color: Tokens.tx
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
    filled: false
    text: "×"
    onClicked: root.dismissed()
  }
}
