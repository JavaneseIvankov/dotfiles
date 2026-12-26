import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// One line that can be left alone: what it is about, what a click does, and the key that
// opens the panel. Knows nothing about windows or what is running.
Rectangle {
  id: root

  property var card: null // utils/Focus.js: { kind, text, actions: [{ label, act }] }
  signal chosen(string act)

  implicitWidth: content.width + Tokens.gap * 3
  implicitHeight: Tokens.buttonHeight + Tokens.gapTiny
  color: Tokens.bg
  radius: Tokens.radius
  border.width: Tokens.border
  border.color: Tokens.ui2

  Row {
    id: content
    x: Tokens.gap * 2
    height: parent.height

    ShellText {
      objectName: "text"
      anchors.verticalCenter: parent.verticalCenter
      text: root.card?.text ?? ""
      width: Math.min(implicitWidth, Tokens.noticeNameWidth) + Tokens.gap
      small: true
      color: Tokens.tx
    }

    Repeater {
      model: root.card?.actions ?? []

      KeyButton {
        required property var modelData
        objectName: "act-" + modelData.act
        anchors.verticalCenter: parent?.verticalCenter
        label: modelData.label
        onClicked: root.chosen(modelData.act)
      }
    }

    KeyButton {
      objectName: "act-open"
      anchors.verticalCenter: parent.verticalCenter
      key: "super+t"
      label: root.card?.kind === "ask" ? "tasks" : ""
      onClicked: root.chosen("open")
    }
  }
}
