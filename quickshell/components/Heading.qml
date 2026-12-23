import QtQuick
import qs.components

// The name of a group of rows. The space above it is what separates the groups.
Item {
  id: root

  property string text: ""
  property bool first: false // right below the tabs

  implicitHeight: text ? (first ? Tokens.gapSmall : Tokens.margin) + label.height + Tokens.gapSmall : 0
  visible: text !== ""

  ShellText {
    id: label
    objectName: "heading"
    x: Tokens.margin
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Tokens.gapSmall
    text: root.text
    small: true
  }
}
