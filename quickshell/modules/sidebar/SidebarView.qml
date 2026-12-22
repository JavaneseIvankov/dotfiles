import QtQuick
import qs.components
import qs.modules.notifications

pragma ComponentBehavior: Bound

// What the sidebar looks like and how it reacts to clicks.
Item {
  id: root

  required property var model
  property real now: Date.now()
  // What the System tab shows: row(id), set(id, percent).
  property var controls: null
  // What the Notif tab shows: rows, doNotDisturb; and its rows as a view model.
  property var notifications: null
  property var notificationRows: notifications?.rows ?? []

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

    Row {
      Repeater {
        model: root.model.tabs

        TextButton {
          required property string modelData
          objectName: `tab-${modelData}`
          text: ({ ai: "AI", notif: "Notif", system: "System" })[modelData]
          active: root.model.tab === modelData
          onClicked: root.model.tab = modelData
        }
      }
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
    visible: root.model.tab === "ai" && root.model.sessions.length === 0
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
    visible: root.model.tab === "ai"
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: parent.bottom
    width: parent.width - x
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: root.model.sessions
    currentIndex: visible ? root.model.selectedIndex : -1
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

  Loader {
    active: root.model.tab === "notif"
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: parent.bottom
    width: parent.width - x

    sourceComponent: NotificationList {
      model: root.model
      controls: root.notifications
      entries: root.notificationRows
      now: root.now
    }
  }

  Loader {
    active: root.model.tab === "system"
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: parent.bottom
    width: parent.width - x

    sourceComponent: ListView {
      id: system
      objectName: "system"
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      model: root.model.systemIds
      currentIndex: root.model.selectedIndex
      highlightFollowsCurrentItem: false
      onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

      delegate: SystemRow {
        required property string modelData
        required property int index
        objectName: `row-${modelData}`
        width: system.width
        row: root.controls.row(modelData)
        selected: root.model.focused && index === root.model.selectedIndex
        onActivated: root.model.activated(modelData)
        onMenuRequested: root.model.menuRequested(modelData)
        onAdjusted: (direction) => root.model.adjusted(modelData, direction)
        onLevelChosen: (fraction) => root.controls.set(modelData, Math.round(fraction * 100))
      }
    }
  }
}
