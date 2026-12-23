import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// A word or a sign to click: on a filled ground, or bare where the place says enough.
Item {
  id: root

  required property string text
  property bool filled: true
  property bool strong: false // the one of several that matters most
  signal clicked()

  implicitWidth: Math.max(Tokens.buttonHeight, caption.implicitWidth + (filled ? Tokens.gap * 3 : Tokens.gap * 2))
  implicitHeight: Tokens.buttonHeight
  Accessible.role: Accessible.Button
  Accessible.name: text
  Accessible.onPressAction: if (enabled) clicked()

  Rectangle {
    anchors.fill: parent
    radius: Tokens.radiusSmall
    color: mouse.containsMouse && root.enabled ? Tokens.ui3 : root.filled ? Tokens.ui2 : "transparent"
  }

  ShellText {
    id: caption
    anchors.centerIn: parent
    text: root.text
    small: root.filled
    font.weight: root.strong ? Tokens.bold : Font.Normal
    color: !root.enabled ? Tokens.tx3 : root.filled || root.strong || mouse.containsMouse ? Tokens.tx : Tokens.tx2
  }

  ClickArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onChosen: root.clicked()
  }
}
