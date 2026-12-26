import QtQuick
import qs.components
import qs.modules.leader

pragma ComponentBehavior: Bound

// What the leader menu looks like and how it reacts to clicks. Knows nothing about
// windows, so the offscreen tests can click and type in it.
CenterPanel {
  id: root

  required property LeaderModel model
  signal keyChosen(string key)

  onDismissed: keyChosen("Escape")

  Item {
    width: parent.width
    height: Tokens.headHeight

    // Where this is, then its own name: "Leader › " and "Launch".
    ShellText {
      id: before
      objectName: "before"
      x: Tokens.margin
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      text: root.model.titles.slice(0, -1).map((title) => title + " › ").join("")
      title: true
      font.weight: Font.Normal
      color: Tokens.tx2
    }

    ShellText {
      objectName: "title"
      anchors.left: before.right
      anchors.right: keys.left
      height: parent.height
      verticalAlignment: Text.AlignVCenter
      text: root.model.wrong ? `no “${root.model.wrong}” here` : root.model.titles[root.model.titles.length - 1]
      title: true
      color: root.model.wrong ? Tokens.attention : Tokens.tx
    }

    Row {
      id: keys
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      spacing: Tokens.gap

      KeyButton {
        objectName: "back"
        visible: !root.model.atRoot || root.model.wrong !== ""
        key: "backspace"
        label: root.model.wrong ? "go on" : "back"
        onClicked: root.keyChosen("Backspace")
      }

      KeyButton {
        objectName: "close"
        key: "esc"
        onClicked: root.keyChosen("Escape")
      }
    }
  }

  Grid {
    id: grid
    columns: 2
    width: parent.width
    leftPadding: Tokens.margin - Tokens.gap * 2
    rightPadding: leftPadding
    bottomPadding: Tokens.gap * 2
    opacity: root.model.wrong ? 0.4 : 1 // letters choose nothing now, a click still does

    Repeater {
      model: root.model.children

      MenuRow {
        id: row
        required property var modelData
        objectName: "row-" + keyName
        width: (grid.width - grid.leftPadding * 2) / 2
        keyName: modelData.key
        label: modelData.label
        submenu: modelData.kind === "submenu"
        onClicked: {
          root.model.wrong = "";
          root.keyChosen(row.keyName);
        }
      }
    }
  }
}
