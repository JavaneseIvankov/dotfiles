import QtQuick
import qs.components

pragma ComponentBehavior: Bound

// The Notif tab: everything that has not been closed yet.
Item {
  id: root

  required property var model // SidebarModel
  required property var controls // rows, doNotDisturb, enabled
  required property var entries // the rows as a view model
  required property real now
  readonly property bool elsewhere: root.controls.enabled === false

  Connections {
    target: root.model
    function onExpandToggled(id) {
      const card = list.itemAtIndex(root.model.itemIds.indexOf(id)) as NotificationCard;
      if (card) card.expanded = !card.expanded;
    }
  }

  Row {
    id: tools
    visible: !root.elsewhere
    height: visible ? Tokens.rowHeight : Tokens.gap

    TextButton {
      objectName: "quiet"
      small: true
      text: `D do not disturb: ${root.controls.doNotDisturb ? "on" : "off"}`
      active: root.controls.doNotDisturb
      onClicked: root.model.quietToggled()
    }

    TextButton {
      objectName: "clear"
      visible: root.controls.rows.length > 0
      small: true
      text: "C clear all"
      onClicked: root.model.cleared()
    }
  }

  ShellText {
    objectName: "empty"
    visible: root.controls.rows.length === 0
    x: Tokens.gap + Tokens.mark
    width: parent.width - x * 2
    anchors.top: tools.bottom
    anchors.topMargin: Tokens.gapTiny
    wrapMode: Text.Wrap
    text: root.elsewhere ? "swaync shows the notifications. Super+E, n opens its list." : "No notifications"
    color: Tokens.tx2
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

  ScrollMark { list: list }
}
