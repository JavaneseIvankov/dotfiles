import QtQuick
import qs.components
import qs.modules.notifications
import qs.modules.sidebar

pragma ComponentBehavior: Bound

// The Now tab: what matters at this moment from the other tabs (utils/Overview.js).
// Each row does here what it does there.
Item {
  id: root

  required property var model // SidebarModel
  required property var controls // SystemControls
  required property var entries // its rows as a view model
  required property real now

  Component.onCompleted: Qt.callLater(root.look)
  Component.onDestruction: root.model.noticesInView = []

  // Which notifications are on screen as a whole: those have been read.
  function look() {
    list.forceLayout();
    const seen = [];
    for (let i = 0; i < list.count; i++) {
      const row = list.itemAtIndex(i) as NowRow;
      if (row?.modelData.kind === "notice" && row.y >= list.contentY && row.y + row.height <= list.contentY + list.height) seen.push(row.modelData.id);
    }
    if (seen.join() !== root.model.noticesInView.join()) root.model.noticesInView = seen;
  }

  component NowRow: Item {
    id: row
    required property var modelData
    required property int index
    readonly property bool selected: root.model.focused && index === root.model.selectedIndex
    objectName: `now-${modelData.id}`
    width: ListView.view?.width ?? 0
    height: body.y + body.height

    ShellText {
      id: heading
      objectName: "heading"
      visible: text !== ""
      x: Tokens.gap + Tokens.mark
      height: visible ? Tokens.rowHeight : 0
      verticalAlignment: Text.AlignBottom
      bottomPadding: Tokens.gapTiny
      text: row.modelData.section
      small: true
      color: Tokens.tx2
    }

    Loader {
      id: body
      y: heading.height
      width: parent.width
      sourceComponent: ({ session: sessionCard, notice: noticeCard, system: control, more: rest })[row.modelData.kind]
    }

    Component {
      id: sessionCard
      SessionCard {
        session: row.modelData.data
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

    Component {
      id: control
      SystemRow {
        row: root.controls.row(row.modelData.id)
        selected: row.selected
        onActivated: root.model.activated(row.modelData.id)
        onMenuRequested: root.model.menuRequested(row.modelData.id)
        onAdjusted: (direction) => root.model.adjusted(row.modelData.id, direction)
        onLevelChosen: (fraction) => root.controls.set(row.modelData.id, Math.round(fraction * 100))
      }
    }

    Component {
      id: rest
      SystemRow {
        row: ({ label: row.modelData.data.label, value: "›", fraction: -1, icon: "", action: true })
        selected: row.selected
        onActivated: root.model.use(row.modelData.id)
      }
    }
  }

  SelectionList {
    id: list
    objectName: "now"
    selection: root.model
    anchors.fill: parent
    model: root.entries
    delegate: NowRow {}

    onContentYChanged: Qt.callLater(root.look)
    onContentHeightChanged: Qt.callLater(root.look)
    onHeightChanged: Qt.callLater(root.look)
    onCountChanged: Qt.callLater(root.look)
  }

  ScrollMark { list: list }
}
