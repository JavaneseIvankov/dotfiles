import QtQuick
import qs.components

// What lies behind a row: raised with a blue edge where the keyboard is, only a little
// raised where the pointer is, so that the two can always be told apart.
Rectangle {
  id: root

  property bool selected: false
  property bool hovered: false

  color: selected ? Tokens.ui : hovered ? Tokens.bg2 : "transparent"

  Rectangle {
    objectName: "selection"
    visible: root.selected
    width: Tokens.mark + Tokens.border
    height: parent.height
    color: Tokens.accent
  }
}
