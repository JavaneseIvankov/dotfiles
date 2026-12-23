import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// A few readings side by side, in large figures: [[name, value, alert]].
Row {
  id: root

  required property var numbers

  leftPadding: Tokens.textEdge
  spacing: Tokens.gap

  Repeater {
    model: root.numbers

    Column {
      id: one
      required property var modelData
      width: (root.width - Tokens.textEdge - Tokens.margin - Tokens.gap * 2) / 3
      Accessible.role: Accessible.StaticText
      Accessible.name: `${modelData[0]} ${modelData[1]}`

      ShellText {
        text: one.modelData[1] + (one.modelData[2] ? "!" : "")
        font.pixelSize: Tokens.fontSizeName + Tokens.gap
        color: one.modelData[2] ? Tokens.attention : Tokens.tx
      }

      ShellText {
        text: one.modelData[0]
        small: true
      }
    }
  }
}
