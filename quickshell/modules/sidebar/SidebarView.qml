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
  // What the System tab shows: row(id), set(id, percent), heading(id).
  property var controls: null
  // What the Notif tab shows: rows, doNotDisturb, unread; and its rows as a view model.
  property var notifications: null
  property var notificationRows: notifications?.rows ?? []
  property var systemRows: model.systemIds
  // The Now tab: its list and what stays at the bottom, as view models.
  property var nowRows: model.nowRows.filter((row) => row.kind !== "system")
  property var dockRows: model.nowRows.filter((row) => row.kind === "system").map((row) => row.id)

  readonly property var counts: Utils.Sessions.counts(model.sessions)
  // What the keys do to the selected row, two at most. The arrows do the same as hjkl.
  readonly property var hints: {
    const id = model.itemIds[model.selectedIndex];
    if (id === undefined) return [["HL", "other tab"]];
    const kind = model.kindOf(id);
    if (kind === "session") return [["jk", "choose"], ["enter", "go there"]];
    if (kind === "more") return [["jk", "choose"], ["enter", "show all"]];
    if (kind === "notice") {
      const rows = model.tab === "now" ? model.nowRows.map((row) => row.data) : notifications?.rows;
      return Utils.Notices.hint(rows?.find((row) => row?.id === id));
    }
    const row = controls?.row(id);
    return [row?.steps ? ["hl", "change"] : null, row?.verb ? ["enter", row.verb] : null, row?.level ? ["h", "back"] : null, row?.more ? ["m", row.more] : null, ["JK", "group"]].filter(Boolean);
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

  Row {
    id: header
    x: Tokens.margin - Tokens.gap - Tokens.gapTiny // the words themselves start at the margin
    height: Tokens.headHeight

    Repeater {
      model: root.model.tabs

      TabButton {
        required property string modelData
        objectName: `tab-${modelData}`
        anchors.verticalCenter: parent?.verticalCenter
        text: ({ now: "Now", ai: "AI", notif: "Notif", system: "System" })[modelData]
        note: modelData === "ai" ? (root.counts.needs ? `${root.counts.needs}!` : root.counts.fresh ? `✓${root.counts.fresh}` : "")
          : modelData === "notif" && root.notifications?.unread ? String(root.notifications.unread) : ""
        noteColor: modelData !== "ai" ? Tokens.tx2 : root.counts.needs ? Tokens.attention : Tokens.success
        active: root.model.tab === modelData
        onClicked: root.model.tab = modelData
      }
    }
  }

  // The keys, as far as they do something now; those with a click of their own always.
  Item {
    id: footer
    anchors.bottom: parent.bottom
    width: parent.width
    height: Tokens.footHeight

    Row {
      id: general
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter

      KeyButton {
        objectName: "pin"
        key: "p"
        label: root.model.pinned ? "unpin" : "pin"
        active: root.model.pinned
        onClicked: root.model.togglePin()
      }

      KeyButton {
        objectName: "close"
        key: "esc"
        onClicked: root.model.close()
      }
    }

    Row {
      id: local
      readonly property real room: general.x - x
      x: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter

      Row {
        id: tools
        visible: root.model.tab === "notif" && !!root.notifications && root.notifications.enabled !== false

        KeyButton {
          objectName: "clear"
          visible: (root.notifications?.rows.length ?? 0) > 0
          key: "C"
          label: "clear all"
          onClicked: root.model.cleared()
        }

        KeyButton {
          objectName: "quiet"
          key: "D"
          label: root.notifications?.doNotDisturb ? "quiet on" : "quiet"
          active: !!root.notifications?.doNotDisturb
          onClicked: root.model.quietToggled()
        }
      }

      Repeater {
        model: root.model.focused ? root.hints : []

        KeyButton {
          required property var modelData
          objectName: "hint"
          clickable: false
          visible: x + implicitWidth <= local.room
          key: modelData[0]
          label: modelData[1]
        }
      }
    }
  }

  ShellText {
    objectName: "empty"
    visible: root.model.tab === "ai" && root.model.sessions.length === 0
    x: Tokens.textEdge
    width: parent.width - x - Tokens.margin
    anchors.top: header.bottom
    anchors.topMargin: Tokens.cardPadding
    wrapMode: Text.Wrap
    text: Utils.Sessions.emptyText(root.aiStatus)
    color: root.aiStatus === "failed" ? Tokens.attention : Tokens.body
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

    delegate: Column {
      id: entry
      required property var modelData
      required property int index
      width: list.width

      Heading {
        width: parent.width
        first: entry.index === 0
        text: root.model.sessions[entry.index - 1]?.state === entry.modelData.state ? "" : ({ needs: "Needs you", working: "Working", done: "Finished" })[entry.modelData.state]
      }

      SessionCard {
        objectName: `card-${entry.modelData.id}`
        width: parent.width
        session: entry.modelData
        now: root.now
        grouped: true
        selected: root.model.focused && entry.index === root.model.selectedIndex
        onClicked: root.model.choose(entry.modelData.id)
      }
    }
  }

  ScrollMark { list: list }

  component Tab: Loader {
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: footer.top
    width: parent?.width - x
  }

  Tab {
    active: root.model.tab === "now"

    sourceComponent: NowList {
      model: root.model
      controls: root.controls
      entries: root.nowRows
      dock: root.dockRows
      now: root.now
    }
  }

  Tab {
    active: root.model.tab === "notif"

    sourceComponent: NotificationList {
      model: root.model
      controls: root.notifications
      entries: root.notificationRows
      now: root.now
    }
  }

  Tab {
    active: root.model.tab === "system"

    sourceComponent: Item {
      SelectionList {
        id: system
        selection: root.model
        anchors.fill: parent
        objectName: "system"
        model: root.systemRows

        Connections {
          target: root.model
          function onGathered(from, to) { system.show(from, to); }
        }

        delegate: Column {
          id: control
          required property string modelData
          required property int index
          readonly property var row: root.controls.row(modelData)
          width: system.width

          Heading {
            width: parent.width
            first: control.index === 0
            text: root.controls.heading(control.modelData)
          }

          Item {
            visible: !!control.row.apart
            width: parent.width
            height: visible ? Tokens.cardPadding : 0
          }

          Loader {
            width: parent.width
            sourceComponent: control.row.numbers ? load : one
          }

          Component {
            id: load
            LoadRow { numbers: control.row.numbers }
          }

          Component {
            id: one
            SystemRow {
              objectName: `row-${control.modelData}`
              row: control.row
              selected: root.model.focused && control.index === root.model.selectedIndex
              onActivated: root.model.activated(control.modelData)
              onMenuRequested: root.model.menuRequested(control.modelData)
              onAdjusted: (direction) => root.model.adjusted(control.modelData, direction)
              onLevelChosen: (fraction) => root.controls.set(control.modelData, Math.round(fraction * 100))
            }
          }
        }
      }

      ScrollMark { list: system }
    }
  }
}
