import QtQuick
import qs.components
import qs.utils as Utils

// What lies behind a row: raised with a blue edge where the keyboard is, only a little
// raised where the pointer is, so that the two can always be told apart.
Rectangle {
  id: root

  property bool selected: false
  property bool hovered: false
  property color urgent: "transparent" // of something that wants attention
  readonly property bool wants: urgent.a > 0

  color: selected ? Tokens.ui : hovered ? Tokens.bg2 : "transparent"

  Rectangle {
    objectName: "selection"
    visible: root.selected && !Tokens.dots
    width: Tokens.mark + Tokens.border
    height: parent.height
    color: Tokens.accent
  }

  Loader {
    active: Tokens.dots && (root.selected || root.wants)
    height: parent.height
    width: Tokens.margin - Tokens.gapTiny

    sourceComponent: Dots {
      dots: Utils.Dots.edge(width, height, Tokens.dotPitch * 0.6)
      tone: root.selected ? Tokens.accent : root.urgent
    }
  }
}
