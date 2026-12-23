import QtQuick
import qs.components
import qs.modules.notifications
import qs.modules.sidebar
import qs.utils as Utils

pragma ComponentBehavior: Bound

// What the sidebar looks like and how it reacts to clicks.
Item {
  id: root

  required property var model
  property real now: Date.now()
  // The sessions as a view model, and what their helper is doing.
  property var sessionRows: model.sessions
  property string aiStatus: "ok"
  // What the System tab shows: row(id), set(id, percent).
  property var controls: null
  // What the Notif tab shows: rows, doNotDisturb; and its rows as a view model.
  property var notifications: null
  property var notificationRows: notifications?.rows ?? []
  property var systemRows: model.systemIds
  property var nowRows: model.nowRows

  // What the keys do to the selected row. The arrows do the same as hjkl, Tab as L.
  readonly property string hint: {
    const id = model.itemIds[model.selectedIndex];
    if (id === undefined) return "HL other tab";
    const kind = model.kindOf(id);
    if (kind === "session") return "jk choose   enter go there   HL other tab";
    if (kind === "more") return "jk choose   enter show all   HL other tab";
    if (kind === "notice") {
      const rows = model.tab === "now" ? model.nowRows.map((row) => row.data) : notifications?.rows;
      return `jk choose   ${Utils.Notices.hint(rows?.find((row) => row?.id === id))}`;
    }
    if (model.inMenu) return "jk choose   l use   h back";
    const row = controls?.row(id);
    return ["jk choose", row?.steps ? "hl change" : "", row?.action ? "enter use" : "", row?.more ? `m ${row.more}` : ""].filter(Boolean).join("   ");
  }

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
          framed: false
          text: ({ now: "Now", ai: "AI", notif: "Notif", system: "System" })[modelData]
          active: root.model.tab === modelData
          onClicked: root.model.tab = modelData
        }
      }
    }

    Row {
      anchors.right: parent.right

      TextButton {
        objectName: "pin"
        small: true
        text: root.model.pinned ? "p unpin" : "p pin"
        active: root.model.pinned
        onClicked: root.model.togglePin()
      }

      TextButton {
        objectName: "close"
        small: true
        text: "esc ×"
        onClicked: root.model.close()
      }
    }

    Divider { anchors.bottom: parent.bottom }
  }

  // The keys that have no button to be written on. Only while typing gets here.
  Item {
    id: footer
    anchors.bottom: parent.bottom
    x: Tokens.border
    width: parent.width - x
    height: visible ? Tokens.rowHeight : 0
    visible: root.model.focused

    Divider {}

    ShellText {
      objectName: "hint"
      anchors.fill: parent
      anchors.leftMargin: Tokens.gap
      anchors.rightMargin: Tokens.gap
      verticalAlignment: Text.AlignVCenter
      small: true
      color: Tokens.tx2
      text: root.hint
    }
  }

  ShellText {
    objectName: "empty"
    visible: root.model.tab === "ai" && root.model.sessions.length === 0
    x: Tokens.gap + Tokens.mark
    width: parent.width - x * 2
    anchors.top: header.bottom
    anchors.topMargin: Tokens.gap
    wrapMode: Text.Wrap
    text: Utils.Sessions.emptyText(root.aiStatus)
    color: root.aiStatus === "failed" ? Tokens.attention : Tokens.tx2
  }

  SelectionList {
    id: list
    selection: root.model
    objectName: "list"
    visible: root.model.tab === "ai"
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: footer.top
    width: parent.width - x
    model: root.sessionRows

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

  ScrollMark { list: list }

  Loader {
    active: root.model.tab === "now"
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: footer.top
    width: parent.width - x

    sourceComponent: NowList {
      model: root.model
      controls: root.controls
      entries: root.nowRows
      now: root.now
    }
  }

  Loader {
    active: root.model.tab === "notif"
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: footer.top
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
    anchors.bottom: footer.top
    width: parent.width - x

    sourceComponent: Item {
      SelectionList {
        id: system
        selection: root.model
        anchors.fill: parent
        objectName: "system"
        model: root.systemRows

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

      ScrollMark { list: system }
    }
  }
}
