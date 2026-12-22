import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// What the sidebar looks like and how it reacts to clicks.
Item {
  id: root

  required property var model
  property real now: Date.now()

  Rectangle {
    anchors.fill: parent
    color: Tokens.bg

    Rectangle {
      width: Tokens.border
      height: parent.height
      color: root.model.focused ? Tokens.accent : Tokens.ui3
    }
  }

  Item {
    id: header
    x: Tokens.border
    width: parent.width - x
    height: Tokens.rowHeight + Tokens.border

    Text {
      x: Tokens.gap + 2
      height: Tokens.rowHeight
      verticalAlignment: Text.AlignVCenter
      text: "AI"
      color: Tokens.accent
      font.family: Tokens.fontFamily
      font.pixelSize: Tokens.fontSize
    }

    Row {
      anchors.right: parent.right

      TextButton {
        objectName: "pin"
        text: root.model.pinned ? "pinned" : "pin"
        onClicked: root.model.togglePin()
      }

      TextButton {
        objectName: "close"
        text: "×"
        onClicked: root.model.close()
      }
    }

    Rectangle {
      anchors.bottom: parent.bottom
      width: parent.width
      height: Tokens.border
      color: Tokens.ui2
    }
  }

  Text {
    visible: root.model.sessions.length === 0
    x: Tokens.gap + 3
    anchors.top: header.bottom
    anchors.topMargin: Tokens.gap
    text: "No AI sessions"
    color: Tokens.tx2
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSize
  }

  ListView {
    id: list
    objectName: "list"
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: parent.bottom
    width: parent.width - x
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: root.model.sessions
    currentIndex: root.model.selectedIndex
    highlightFollowsCurrentItem: false
    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

    delegate: SessionCard {
      required property var modelData
      required property int index
      objectName: `card-${modelData.id}`
      width: list.width
      session: modelData
      now: root.now
      selected: root.model.focused && index === root.model.selectedIndex
      onClicked: root.model.choose(modelData.id)
    }
  }
}
