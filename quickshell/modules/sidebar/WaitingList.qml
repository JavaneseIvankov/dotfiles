import QtQuick
import qs.components
import qs.modules.notifications
import qs.modules.sidebar

pragma ComponentBehavior: Bound

// The Waiting tab: everyone who waits for the user, in one list (utils/Waiting.js).
Item {
  id: root

  required property var model // SidebarModel
  required property var entries // its rows as a view model
  required property real now
  property string toggled: "" // until its card has its new height

  Component.onCompleted: {
    root.model.scrollInside = scrollInside;
    Qt.callLater(root.look);
  }
  Component.onDestruction: {
    root.model.scrollInside = () => false;
    root.model.noticesInView = [];
    root.model.expandable = [];
  }

  // All of a long text, or only its start again.
  function reveal() {
    list.forceLayout();
    list.positionViewAtIndex(root.model.itemIds.indexOf(toggled), ListView.Contain);
    toggled = "";
  }

  // Through a text that is longer than the list, before going on to the next row.
  function scrollInside(step) {
    const row = list.itemAtIndex(root.model.selectedIndex);
    if (!row || row.height <= list.height) return false;
    const most = step > 0 ? row.y + row.height - list.height - list.contentY : list.contentY - row.y;
    if (most <= 0) return false;
    list.contentY += step * Math.min(most, Tokens.rowHeight * 2);
    return true;
  }

  // Which notifications are on screen as a whole: those have been read.
  function look() {
    list.forceLayout();
    const seen = [];
    for (let i = 0; i < list.count; i++) {
      const row = list.itemAtIndex(i) as Entry;
      if (row?.modelData.kind === "notice" && row.y >= list.contentY && row.y + row.height <= list.contentY + list.height) seen.push(row.modelData.id);
    }
    if (seen.join() !== root.model.noticesInView.join()) root.model.noticesInView = seen;
  }

  component Entry: Item {
    id: row
    required property var modelData
    required property int index
    readonly property bool selected: root.model.focused && index === root.model.selectedIndex
    objectName: `row-${modelData.id}`
    width: ListView.view?.width ?? 0
    height: body.y + body.height

    Heading {
      id: heading
      width: parent.width
      text: row.modelData.section
      first: row.index === 0

      KeyButton {
        visible: row.modelData.section === "Notifications"
        anchors.right: parent.right
        anchors.rightMargin: Tokens.margin - Tokens.gapSmall
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.mark
        objectName: "clear"
        key: "C"
        label: "clear"
        onClicked: root.model.cleared()
      }
    }

    Loader {
      id: body
      y: heading.height
      width: parent.width
      sourceComponent: ({ session: sessionCard, notice: noticeCard, more: rest, note: note })[row.modelData.kind]
    }

    Component {
      id: sessionCard
      SessionCard {
        session: row.modelData.data
        grouped: true
        now: root.now
        selected: row.selected
        onClicked: root.model.choose(row.modelData.id)
      }
    }

    Component {
      id: noticeCard
      NotificationCard {
        row: row.modelData.data
        now: root.now
        selected: row.selected
        brief: true
        expanded: root.model.expanded.includes(row.modelData.id)
        onExpandableChanged: root.model.setExpandable(row.modelData.id, expandable)
        onExpandedChanged: root.toggled = row.modelData.id
        onHeightChanged: if (root.toggled === row.modelData.id) Qt.callLater(root.reveal)
        onExpandToggled: root.model.toggleExpanded(row.modelData.id)
        onActivated: root.model.use(row.modelData.id)
        onDismissed: root.model.dismissed(row.modelData.id)
        onPressed: (button) => root.model.pressed(row.modelData.id, button)
      }
    }

    Component {
      id: note
      ShellText {
        leftPadding: Tokens.textEdge
        rightPadding: Tokens.margin
        topPadding: Tokens.gapSmall
        bottomPadding: Tokens.gapSmall
        wrapMode: Text.Wrap
        text: row.modelData.data.label
        color: Tokens.attention
      }
    }

    // "3 finished ›": opens them right below.
    Component {
      id: rest
      Ground {
        id: ground
        implicitHeight: Tokens.controlHeight
        selected: row.selected
        hovered: pointer.containsMouse
        Accessible.role: Accessible.Button
        Accessible.name: row.modelData.data.label
        Accessible.onPressAction: root.model.use(row.modelData.id)

        ShellText {
          x: Tokens.textEdge
          anchors.verticalCenter: parent.verticalCenter
          text: row.modelData.data.label
          small: true
          color: ground.selected || ground.hovered ? Tokens.tx : Tokens.tx2
        }

        ShellText {
          anchors.right: parent.right
          anchors.rightMargin: Tokens.margin
          anchors.verticalCenter: parent.verticalCenter
          text: "›"
          rotation: row.modelData.data.open ? 90 : 0
          color: Tokens.tx2
        }

        ClickArea {
          id: pointer
          anchors.fill: parent
          hoverEnabled: true
          onChosen: root.model.use(row.modelData.id)
        }
      }
    }
  }

  // Where nothing is listed, never behind it. In two sizes, so that it does not grow and
  // shrink with every row.
  Loader {
    readonly property real room: root.height - list.contentHeight - Tokens.margin
    active: Tokens.dots && Tokens.picture !== "" && room >= 200
    anchors.bottom: parent.bottom
    width: parent.width
    height: room >= 300 ? 300 : 200

    sourceComponent: DotPicture {
      objectName: "picture"
      source: Tokens.picture
      area: Qt.rect(Tokens.pictureArea[0], Tokens.pictureArea[1], Tokens.pictureArea[2], Tokens.pictureArea[3])
    }
  }

  SelectionList {
    id: list
    objectName: "waiting"
    selection: root.model
    anchors.fill: parent
    model: root.entries
    delegate: Entry {}

    onContentYChanged: Qt.callLater(root.look)
    onContentHeightChanged: Qt.callLater(root.look)
    onHeightChanged: Qt.callLater(root.look)
    onCountChanged: Qt.callLater(root.look)
  }

  Connections {
    target: root.model
    function onGathered(from, to) { list.show(from, to); }
  }

  ScrollMark { list: list }
}
