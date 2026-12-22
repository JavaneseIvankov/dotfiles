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

  property string toggled: "" // until its card has its new height

  function toggle(id) {
    toggled = id;
    root.model.toggleExpanded(id);
  }

  function reveal() {
    list.forceLayout();
    list.positionViewAtIndex(root.model.itemIds.indexOf(toggled), ListView.Contain);
    toggled = "";
  }

  // Through a text that is longer than the list, before going on to the next one.
  function scrollInside(step) {
    const card = list.itemAtIndex(root.model.selectedIndex);
    if (!card || card.height <= list.height) return false;
    const most = step > 0 ? card.y + card.height - list.height - list.contentY : list.contentY - card.y;
    if (most <= 0) return false;
    list.contentY += step * Math.min(most, Tokens.rowHeight * 3);
    return true;
  }

  Component.onCompleted: {
    root.model.scrollInside = scrollInside;
    Qt.callLater(root.look);
  }
  Component.onDestruction: {
    root.model.scrollInside = () => false;
    root.model.topInView = root.model.restInView = true;
  }

  // New ones go to two places: those of an app with a critical one to the top, the
  // others below all of these.
  readonly property int rest: controls.rows.findIndex((row) => !row.urgent)
  property int looks: 0 // times the rows were laid out: they are there later than their ids
  readonly property bool restInView: {
    looks;
    if (rest <= 0) return controls.rows.length ? list.contentHeight + Tokens.rowHeight <= list.height || rest === 0 && list.atYBeginning : true;
    list.contentHeight; // rows were made or moved
    const above = list.itemAtIndex(rest - 1); // its own is made a moment later
    const y = list.itemAtIndex(rest)?.y ?? (above ? above.y + above.height + list.spacing : NaN);
    // Right at the edge is not enough: the row there keeps its place, so new ones go above it.
    return y > list.contentY && y + Tokens.rowHeight <= list.contentY + list.height;
  }

  onRestChanged: Qt.callLater(root.look)

  function look() {
    list.forceLayout();
    looks++;
  }

  // To the place that is out of view, or the top when both are.
  function lead() {
    if (!root.model.topInView) return list.positionViewAtBeginning();
    list.positionViewAtIndex(rest, ListView.Beginning);
    if (rest > 0) list.contentY -= Tokens.gap;
  }

  Connections {
    target: list
    function onCountChanged() { Qt.callLater(root.look); }
    function onHeightChanged() { Qt.callLater(root.look); }
  }

  Binding {
    target: root.model
    property: "topInView"
    value: list.atYBeginning
  }

  Binding {
    target: root.model
    property: "restInView"
    value: root.restInView
  }

  Connections {
    target: root.model
    function onUnreadAsked() { root.lead(); }
    function onExpandAsked(id) {
      const card = list.itemAtIndex(root.model.itemIds.indexOf(id)) as NotificationCard;
      if (card?.expandable) root.toggle(id);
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

  SelectionList {
    id: list
    objectName: "notices"
    selection: root.model
    anchors.top: tools.bottom
    anchors.bottom: parent.bottom
    width: parent.width
    model: root.entries

    delegate: NotificationCard {
      required property var modelData
      required property int index
      objectName: modelData.id
      width: list.width
      row: modelData
      now: root.now
      selected: root.model.focused && index === root.model.selectedIndex
      expanded: root.model.expanded.includes(modelData.id)
      onExpandToggled: root.toggle(modelData.id)
      onHeightChanged: if (modelData.id === root.toggled) Qt.callLater(root.reveal)
      onActivated: root.model.activated(modelData.id)
      onDismissed: root.model.dismissed(modelData.id)
      onPressed: (button) => root.model.pressed(modelData.id, button)
    }
  }

  ScrollMark { list: list }
}
