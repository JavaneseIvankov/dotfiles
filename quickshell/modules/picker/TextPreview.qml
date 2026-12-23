import QtQuick
import qs.components

// What the selected row is about, when that is more than its name.
Rectangle {
  property alias text: words.text

  color: Tokens.bg
  radius: Tokens.radius
  border.width: Tokens.border
  border.color: Tokens.ui2
  implicitHeight: Math.min(Tokens.previewHeight, words.implicitHeight + words.anchors.margins * 2)

  ShellText {
    id: words
    anchors.fill: parent
    anchors.margins: Tokens.cardPadding
    wrapMode: Text.Wrap
  }
}
