import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// A clickable word in a thin frame, or an unframed tab with a line under the active one.
Item {
  id: root

  required property string text
  property bool active: false
  property bool framed: true
  property bool small: false
  // Bright text: on a raised background, or the one of several that matters most.
  property bool strong: false
  signal clicked()

  implicitWidth: caption.implicitWidth + Tokens.gap * 2
  implicitHeight: Tokens.rowHeight

  Accessible.role: framed ? Accessible.Button : Accessible.PageTab
  Accessible.name: text
  Accessible.onPressAction: if (enabled) clicked()

  Rectangle {
    anchors.fill: parent
    anchors.margins: root.framed ? Tokens.mark : 0
    color: mouse.containsMouse && root.enabled ? Tokens.ui2 : "transparent"
    radius: root.framed ? Tokens.radiusSmall : 0
    border.width: root.framed ? Tokens.border : 0
    border.color: Tokens.ui3
  }

  Rectangle {
    visible: root.active && !root.framed
    anchors.bottom: parent.bottom
    width: parent.width
    height: Tokens.mark
    color: Tokens.accent
  }

  ShellText {
    id: caption
    anchors.centerIn: parent
    text: root.text
    small: root.small
    color: !root.enabled ? Tokens.tx3 : root.active || root.strong || mouse.containsMouse ? Tokens.tx : Tokens.tx2
  }

  ClickArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onChosen: root.clicked()
  }
}
