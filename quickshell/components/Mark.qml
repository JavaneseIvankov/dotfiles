import QtQuick
import qs.components

// How something stands, told by its shape and not only by its colour: a filled "!" wants
// something, ▶ is running, ✓ is done.
Item {
  id: root

  property string state: "" // "needs", "working", "done"
  property bool fresh: false // done, and not seen yet
  property color tone: Tokens.attention // of the "!"
  property int size: Tokens.iconMedium

  implicitWidth: size
  implicitHeight: size

  Rectangle {
    visible: root.state === "needs"
    anchors.fill: parent
    radius: Tokens.radiusSmall
    color: root.tone
  }

  ShellText {
    anchors.centerIn: parent
    text: ({ needs: "!", working: "▶", done: "✓" })[root.state] ?? ""
    small: true
    font.weight: root.state === "needs" ? Tokens.bold : Font.Normal
    color: root.state === "needs" ? Tokens.bg : root.state === "done" && root.fresh ? Tokens.success : Tokens.tx2
  }
}
