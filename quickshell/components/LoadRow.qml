import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// A few readings side by side, in large figures: [[name, value, alert, percent]].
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

      // A hundred dots, as many of them lit as there are percent.
      Loader {
        active: Tokens.dots
        visible: active
        width: Tokens.dotPitch * 8.5
        height: active ? width + Tokens.gap * 2 : 0

        sourceComponent: Item {
          Dots {
            y: Tokens.gap
            width: parent.width
            height: width
            dots: Utils.Dots.hundred(width, one.modelData[3])
            tone: one.modelData[2] ? Tokens.attention : Tokens.tx
          }
        }
      }
    }
  }
}
