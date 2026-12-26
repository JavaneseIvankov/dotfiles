import QtQuick
import qs.components
import qs.modules.sidebar
import qs.utils as Utils

pragma ComponentBehavior: Bound

// What the sidebar looks like and how it reacts to clicks.
Item {
  id: root

  required property var model
  property real now: Date.now()
  // What the System tab shows: row(id), set(id, percent), heading(id).
  property var controls: null
  property var notifications: null // enabled, doNotDisturb
  // The rows of both tabs, as view models.
  property var waitingRows: model.waitingRows
  property var systemRows: model.systemIds
  readonly property bool elsewhere: notifications?.enabled === false

  // What the keys do to the selected row. The arrows do the same as hjkl.
  readonly property var hints: {
    const id = model.itemIds[model.selectedIndex];
    if (id === undefined) return [];
    const kind = model.kindOf(id);
    if (kind === "session") return [["enter", "go there"]];
    if (!kind || kind === "note") return [];
    if (kind !== "system") {
      const row = model.waitingRows.find((one) => one.id === id);
      if (kind === "more") return [["enter", row.data.open ? "less" : "show"]];
      return Utils.Notices.hint(row.data).concat(model.expandable.includes(id) ? [["space", model.expanded.includes(id) ? "less" : "more"]] : []);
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
      color: Tokens.ui3
    }
  }

  Item {
    id: header
    width: parent.width
    height: Tokens.headHeight

    ShellText {
      objectName: "name"
      x: Tokens.margin
      anchors.verticalCenter: parent.verticalCenter
      text: root.model.tab === "system" ? "System" : "Waiting"
      title: true
    }

    Row {
      anchors.right: parent.right
      anchors.rightMargin: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter
      spacing: Tokens.gap

      KeyButton {
        objectName: "pin"
        key: "p"
        label: root.model.pinned ? "unpin" : "pin"
        active: root.model.pinned
        onClicked: root.model.togglePin()
      }

      KeyButton {
        objectName: "close"
        key: root.model.pinned ? "super+q" : "esc" // there Esc only gives the keyboard back
        onClicked: root.model.close()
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
        objectName: "other"
        key: "tab"
        label: root.model.tab === "system" ? "waiting" : "system"
        onClicked: root.model.switchTab(1)
      }
    }

    Row {
      id: local
      readonly property real room: general.x - x
      x: Tokens.margin - Tokens.gapSmall
      anchors.verticalCenter: parent.verticalCenter

      Row {
        id: tools
        visible: root.model.tab === "waiting" && !!root.notifications && !root.elsewhere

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
    visible: root.model.tab === "waiting" && root.model.waitingRows.length === 0
    x: Tokens.textEdge
    width: parent.width - x - Tokens.margin
    anchors.top: header.bottom
    anchors.topMargin: Tokens.cardPadding
    wrapMode: Text.Wrap
    text: root.elsewhere ? "No session is waiting for you. swaync has the notifications: Super+E, n." : "Nobody is waiting for you"
  }

  component Tab: Loader {
    x: Tokens.border
    anchors.top: header.bottom
    anchors.bottom: footer.top
    width: parent?.width - x
  }

  Tab {
    active: root.model.tab === "waiting"

    sourceComponent: WaitingList {
      model: root.model
      entries: root.waitingRows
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
