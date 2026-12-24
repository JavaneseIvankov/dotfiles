import QtQuick
import qs.components
import qs.modules.notifications
import qs.modules.sidebar

pragma ComponentBehavior: Bound

// The Updates tab: what matters at this moment from the other tabs (utils/Overview.js).
// Each row does here what it does there. What is changed often stays at the bottom, so
// that the hand finds it whatever arrives above.
Item {
  id: root

  required property var model // SidebarModel
  required property var controls // SystemControls
  required property var entries // the rows above as a view model
  required property var dock // the ids of those at the bottom, as a view model
  required property real now
  readonly property int above: model.updateRows.filter((row) => row.kind !== "system").length

  Component.onCompleted: Qt.callLater(root.look)
  Component.onDestruction: root.model.noticesInView = []

  // Which notifications are on screen as a whole: those have been read.
  function look() {
    list.forceLayout();
    const seen = [];
    for (let i = 0; i < list.count; i++) {
      const row = list.itemAtIndex(i) as UpdateRow;
      if (row?.modelData.kind === "notice" && row.y >= list.contentY && row.y + row.height <= list.contentY + list.height) seen.push(row.modelData.id);
    }
    if (seen.join() !== root.model.noticesInView.join()) root.model.noticesInView = seen;
  }

  // The part of the selection that is in the list.
  QtObject {
    id: upper
    readonly property var itemIds: root.model.updateRows.filter((row) => row.kind !== "system").map((row) => row.id)
    readonly property int selectedIndex: root.model.selectedIndex < itemIds.length ? root.model.selectedIndex : -1
    readonly property bool focused: root.model.focused
    signal moved()
  }

  Connections {
    target: root.model
    function onMoved() { upper.moved(); }
  }

  component UpdateRow: Item {
    id: row
    required property var modelData
    required property int index
    readonly property bool selected: root.model.focused && index === root.model.selectedIndex
    objectName: `update-${modelData.id}`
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
        key: "C"
        label: "clear"
        onClicked: root.model.cleared()
      }
    }

    Loader {
      id: body
      y: heading.height
      width: parent.width
      sourceComponent: ({ session: sessionCard, notice: noticeCard, more: rest })[row.modelData.kind]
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
        onActivated: root.model.use(row.modelData.id)
        onDismissed: root.model.dismissed(row.modelData.id)
        onPressed: (button) => root.model.pressed(row.modelData.id, button)
      }
    }

    // "3 finished ›": the rest is on its own tab.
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
    readonly property real room: bottom.y - list.contentHeight - Tokens.margin
    active: Tokens.dots && Tokens.picture !== "" && room >= 200
    anchors.bottom: bottom.top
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
    objectName: "updates"
    selection: upper
    anchors.top: parent.top
    anchors.bottom: bottom.top
    width: parent.width
    model: root.entries
    delegate: UpdateRow {}

    onContentYChanged: Qt.callLater(root.look)
    onContentHeightChanged: Qt.callLater(root.look)
    onHeightChanged: Qt.callLater(root.look)
    onCountChanged: Qt.callLater(root.look)
  }

  ScrollMark { list: list }

  // Only while there is more above than can be seen.
  Rectangle {
    visible: !list.atYEnd
    anchors.top: bottom.top
    width: parent.width
    height: Tokens.border
    color: Tokens.ui3
  }

  Column {
    id: bottom
    objectName: "dock"
    anchors.bottom: parent.bottom
    width: parent.width
    topPadding: Tokens.gap

    Repeater {
      model: root.dock

      SystemRow {
        required property string modelData
        required property int index
        objectName: `update-${modelData}`
        width: bottom.width
        row: root.controls.row(modelData)
        selected: root.model.focused && root.above + index === root.model.selectedIndex
        onActivated: root.model.activated(modelData)
        onMenuRequested: root.model.menuRequested(modelData)
        onAdjusted: (direction) => root.model.adjusted(modelData, direction)
        onLevelChosen: (fraction) => root.controls.set(modelData, Math.round(fraction * 100))
      }
    }
  }
}
