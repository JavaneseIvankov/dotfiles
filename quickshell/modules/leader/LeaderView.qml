import QtQuick
import qs.components
import qs.utils 1.0 as Utils

pragma ComponentBehavior: Bound

// What the leader menu looks like and how it reacts to keys and clicks.
// Knows nothing about windows, so the offscreen tests can click and type in it.
FocusScope {
  id: root

  required property var model
  signal keyChosen(string key)

  focus: true
  Keys.onPressed: (event) => {
    event.accepted = true;
    if (event.isAutoRepeat) return;
    const key = Utils.KeyNames.fromEvent(event.key, event.modifiers);
    if (key) root.keyChosen(key);
  }

  // Anywhere outside the panel closes the menu.
  Rectangle {
    anchors.fill: parent
    color: Qt.alpha(Tokens.bg, 0.45)

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      onClicked: root.keyChosen("Escape")
    }
  }

  Rectangle {
    id: panel
    objectName: "panel"
    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.min(Tokens.centerWidth, parent.width)
    height: body.height + Tokens.border * 2
    color: Tokens.bg
    border.width: Tokens.border
    border.color: Tokens.ui3
    radius: Tokens.radius

    // Clicks on empty parts of the panel must not reach the backdrop.
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
    }

    Column {
      id: body
      x: Tokens.border
      y: Tokens.border
      width: parent.width - Tokens.border * 2

      Item {
        width: parent.width
        height: Tokens.rowHeight + Tokens.border

        TextButton {
          id: backButton
          objectName: "back"
          anchors.left: parent.left
          visible: !root.model.atRoot
          width: visible ? implicitWidth : 0
          text: "‹ back"
          onClicked: root.keyChosen("Backspace")
        }

        Text {
          objectName: "title"
          anchors.left: backButton.right
          anchors.leftMargin: Tokens.gap
          anchors.right: closeButton.left
          height: Tokens.rowHeight
          verticalAlignment: Text.AlignVCenter
          text: root.model.titles.join(" › ")
          textFormat: Text.PlainText
          elide: Text.ElideRight
          color: Tokens.tx
          font.family: Tokens.fontFamily
          font.pixelSize: Tokens.fontSize
        }

        TextButton {
          id: closeButton
          objectName: "close"
          anchors.right: parent.right
          text: "esc ×"
          onClicked: root.keyChosen("Escape")
        }

        Rectangle {
          anchors.bottom: parent.bottom
          width: parent.width
          height: Tokens.border
          color: Tokens.ui2
        }
      }

      Item { width: 1; height: Tokens.gap / 2 }

      Grid {
        id: grid
        columns: 2
        width: parent.width

        Repeater {
          model: root.model.children

          MenuRow {
            id: row
            required property var modelData
            objectName: "row-" + keyName
            width: grid.width / 2
            keyName: modelData.key
            label: modelData.label
            submenu: modelData.kind === "submenu"
            onClicked: root.keyChosen(row.keyName)
          }
        }
      }

      Item { width: 1; height: Tokens.gap / 2 }
    }
  }
}
