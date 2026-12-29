import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// A key and what it does. Clicking does the same as the key.
Item {
  id: root

  property string key: ""
  property string label: ""
  property bool again: false // beside a key with the same modifier: "+g" says enough
  property bool active: false
  property bool clickable: true // false: the key needs a selected row, and a row has its own click
  property bool quiet: false // there to be found, not to be read: lit when pointed at
  readonly property bool lit: mouse.containsMouse && enabled
  signal clicked()

  implicitWidth: row.implicitWidth + Tokens.gapSmall * 2
  implicitHeight: Tokens.buttonHeight
  Accessible.role: clickable ? Accessible.Button : Accessible.StaticText
  Accessible.name: [label, key].filter(Boolean).join(", ")
  Accessible.onPressAction: if (enabled && clickable) clicked()

  Rectangle {
    anchors.fill: parent
    radius: Tokens.radiusSmall
    color: root.lit ? Tokens.ui2 : "transparent"
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Tokens.gapSmall

    ShellText {
      text: root.again ? root.key.slice(root.key.indexOf("+")) : root.key
      small: true
      font.weight: root.quiet ? Font.Normal : Tokens.bold
      color: !root.enabled || root.quiet && !root.lit ? Tokens.tx3 : Tokens.tx
    }

    ShellText {
      visible: root.label !== ""
      text: root.label
      small: true
      color: !root.enabled || root.quiet && !root.lit ? Tokens.tx3 : root.active || root.lit ? Tokens.tx : Tokens.tx2
    }
  }

  ClickArea {
    id: mouse
    visible: root.clickable
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onChosen: root.clicked()
  }
}
