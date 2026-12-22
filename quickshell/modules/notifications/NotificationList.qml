import QtQuick
import qs.components
import qs.modules.notifications

pragma ComponentBehavior: Bound

// The Notif tab: everything that has not been closed yet.
Item {
  id: root

  required property var model // SidebarModel
  required property var controls // rows, doNotDisturb
  required property var entries // the rows as a view model
  required property real now

  Row {
    id: tools
    height: Tokens.rowHeight

    TextButton {
      objectName: "quiet"
      text: `do not disturb: ${root.controls.doNotDisturb ? "on" : "off"}`
      active: root.controls.doNotDisturb
      onClicked: root.model.quietToggled()
    }

    TextButton {
      objectName: "clear"
      visible: root.controls.rows.length > 0
      text: "clear all"
      onClicked: root.model.cleared()
    }
  }

  Text {
    visible: root.controls.rows.length === 0
    x: Tokens.gap + 2
    anchors.top: tools.bottom
    text: "No notifications"
    color: Tokens.tx2
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.fontSize
  }

  ListView {
    id: list
    anchors.top: tools.bottom
    anchors.bottom: parent.bottom
    width: parent.width
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: root.entries
    currentIndex: root.model.selectedIndex
    highlightFollowsCurrentItem: false
    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

    delegate: NotificationCard {
      required property var modelData
      required property int index
      objectName: modelData.id
      width: list.width
      row: modelData
      now: root.now
      selected: root.model.focused && index === root.model.selectedIndex
      onActivated: root.model.activated(modelData.id)
      onDismissed: root.model.dismissed(modelData.id)
      onPressed: (button) => root.model.pressed(modelData.id, button)
    }
  }
}
