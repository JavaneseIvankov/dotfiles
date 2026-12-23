import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// The name of a tab, with a count when something waits there.
Item {
  id: root

  required property string text
  property string note: ""
  property color noteColor: Tokens.tx2
  property bool active: false
  readonly property int padding: Tokens.gap + Tokens.gapTiny
  signal clicked()

  implicitWidth: row.implicitWidth + padding * 2
  implicitHeight: Tokens.controlHeight
  Accessible.role: Accessible.PageTab
  Accessible.name: [text, note].filter(Boolean).join(" ")
  Accessible.onPressAction: clicked()

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Tokens.gapSmall

    ShellText {
      id: caption
      text: root.text
      font.weight: root.active ? Tokens.bold : Font.Normal
      color: root.active || mouse.containsMouse ? Tokens.tx : Tokens.tx2
    }

    ShellText {
      visible: text !== ""
      anchors.baseline: caption.baseline
      text: root.note
      small: true
      color: root.noteColor
    }
  }

  Rectangle {
    visible: root.active
    x: root.padding
    anchors.bottom: parent.bottom
    width: row.width
    height: Tokens.mark
    color: Tokens.accent
  }

  ClickArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    onChosen: root.clicked()
  }
}
