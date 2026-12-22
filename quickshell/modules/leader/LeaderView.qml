import QtQuick
import qs.components
import qs.modules.leader
import qs.utils as Utils

pragma ComponentBehavior: Bound

// What the leader menu looks like and how it reacts to keys and clicks.
// Knows nothing about windows, so the offscreen tests can click and type in it.
CenterPanel {
  id: root

  required property LeaderModel model
  signal keyChosen(string key)

  onDismissed: keyChosen("Escape")
  Keys.onPressed: (event) => {
    event.accepted = true;
    if (event.isAutoRepeat) return;
    const key = Utils.KeyNames.fromEvent(event.key, event.modifiers);
    if (key) root.keyChosen(key);
  }

  Item {
    width: parent.width
    height: Tokens.rowHeight

    TextButton {
      id: backButton
      objectName: "back"
      anchors.left: parent.left
      visible: !root.model.atRoot
      width: visible ? implicitWidth : 0
      small: true
      text: "backspace ‹"
      onClicked: root.keyChosen("Backspace")
    }

    ShellText {
      objectName: "title"
      anchors.left: backButton.right
      anchors.leftMargin: Tokens.gap
      anchors.right: closeButton.left
      height: Tokens.rowHeight
      verticalAlignment: Text.AlignVCenter
      text: root.model.titles.join(" › ")
    }

    TextButton {
      id: closeButton
      objectName: "close"
      anchors.right: parent.right
      small: true
      text: "esc ×"
      onClicked: root.keyChosen("Escape")
    }
  }

  Divider {}

  Grid {
    id: grid
    columns: 2
    width: parent.width
    topPadding: Tokens.gapTiny
    bottomPadding: Tokens.gapTiny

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
}
