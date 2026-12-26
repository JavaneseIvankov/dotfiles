import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The day so far as a line, with what was chosen as blocks on it. What was not tracked is only
// the line, and says so when it is pointed at. A task fills its block; what is no task, and only has its time, is a low one. Above it is
// what runs, or else the last one, and what can be done with that.
Item {
  id: root

  property var log: [] // [{ name, id, since, until, done }]
  property var gaps: [] // [{ since, until }], what was not tracked and can be filled in
  property real at: 0
  property var length: Utils.Focus.length // how a time is written
  property var now: null // what runs: { name, since, text, over, alone (no task) }
  property var buttons: [] // [{ key, label, action }]
  property bool brief: false // without the line
  signal pressed(action: string)
  readonly property real hour: 3600000
  readonly property real band: Tokens.gap * 2
  // Both at once: hours counted from a start that is still 0 would be all since 1970.
  readonly property var span: {
    const from = Math.floor((log[0]?.since ?? now?.since ?? at) / hour) * hour;
    return { from: from, hours: Math.max(10, Math.ceil((at - from) / hour)) };
  }
  readonly property real from: span.from
  readonly property real first: Math.min(log[0]?.since ?? at, now?.since ?? at) // the line begins there
  readonly property int hours: span.hours
  readonly property real step: width / (hours * hour)
  readonly property var last: log[log.length - 1] ?? null
  property var pointed: null
  signal opened(entry: var)
  readonly property var running: now && !pointed ? now : null
  readonly property var told: pointed ?? last
  readonly property int blockHead: head.height + (keys.visible ? keys.height : 0)
  implicitHeight: brief ? blockHead + Tokens.gap : told || now ? blockHead + root.band + Tokens.gapSmall + Tokens.fontSizeSmall + Tokens.gap * 2 : 0

  Item {
    id: head
    width: parent.width
    height: Tokens.rowHeight

    Mark {
      id: sign
      anchors.verticalCenter: parent.verticalCenter
      state: root.running ? "working" : root.told?.done ? "done" : ""
      fresh: true
    }
    ShellText {
      id: name
      objectName: "name"
      width: Math.min(implicitWidth, head.width - x - kind.width - time.width - Tokens.gap * 4)
      anchors.left: sign.right
      anchors.leftMargin: Tokens.gap * 2
      anchors.verticalCenter: parent.verticalCenter
      text: root.running?.name ?? root.told?.name ?? ""
      title: true
      color: root.pointed?.gap ? Tokens.tx3 : Tokens.tx
    }
    ShellText {
      id: kind
      objectName: "kind"
      anchors.left: name.right
      anchors.leftMargin: Tokens.gap * 2
      anchors.baseline: name.baseline
      text: root.running ? root.running.alone ? "time only" : "" : root.told && !root.told.gap && Utils.Focus.isTimeOnly(root.told) ? "time only" : ""
      small: true
      color: Tokens.tx3
    }
    ShellText {
      id: time
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      objectName: "time"
      text: root.running?.text ?? (root.told ? root.length(Utils.Focus.minutesOf(root.told)) : "")
      small: true
      color: root.running?.over ? Tokens.attention : Tokens.tx2
    }
  }

  Row {
    id: keys
    anchors.top: head.bottom
    x: name.x - Tokens.gapSmall
    visible: root.buttons.length > 0
    height: Tokens.controlHeight
    spacing: Tokens.gap

    Repeater {
      model: root.buttons
      KeyButton {
        required property var modelData
        required property int index
        objectName: "above-" + modelData.action
        again: index > 0 && [modelData.key, root.buttons[index - 1]?.key ?? ""].every((key) => key.startsWith("super+"))
        key: modelData.key
        label: modelData.label
        quiet: true
        onClicked: root.pressed(modelData.action)
      }
    }
  }

  Item {
    id: blocks
    visible: !root.brief
    y: root.blockHead
    width: parent.width
    height: root.band

    Rectangle {
      objectName: "line"
      x: (root.first - root.from) * root.step
      width: Math.max(0, (root.at - root.first) * root.step)
      height: Tokens.border
      anchors.bottom: parent.bottom
      color: Tokens.ui2
    }

    Repeater {
      model: root.gaps.filter((one) => one.since >= root.first)
      Rectangle {
        id: gap
        required property var modelData
        required property int index
        objectName: "gap" + index
        x: (modelData.since - root.from) * root.step
        width: (modelData.until - modelData.since) * root.step
        height: Tokens.border
        anchors.bottom: parent?.bottom
        color: over.containsMouse ? Tokens.tx2 : "transparent"

        MouseArea {
          id: over
          readonly property var entry: Object.assign({ gap: true, name: "not tracked" }, gap.modelData)
          anchors.bottom: parent.bottom
          width: parent.width
          height: root.band
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onContainsMouseChanged: root.pointed = containsMouse ? entry : null
          onClicked: root.opened(entry)
        }
      }
    }

    Repeater {
      model: root.log
      Rectangle {
        required property var modelData
        required property int index
        objectName: "block" + index
        x: (modelData.since - root.from) * root.step
        width: Math.max(Tokens.trackHeight, (modelData.until - modelData.since) * root.step)
        height: (parent?.height ?? 0) / (Utils.Focus.isTimeOnly(modelData) ? 3 : 1)
        anchors.bottom: parent?.bottom
        color: (root.pointed ? modelData.since === root.pointed.since : !root.now && index === root.log.length - 1) ? Tokens.tx2 : Tokens.ui3

        // A low one is as easy to hit.
        MouseArea {
          anchors.bottom: parent.bottom
          width: parent.width
          height: root.band
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onContainsMouseChanged: root.pointed = containsMouse ? parent.modelData : null
          onClicked: root.opened(parent.modelData)
        }
      }
    }
  }

  Rectangle {
    objectName: "running"
    visible: root.now !== null && !root.brief
    x: ((root.now?.since ?? root.from) - root.from) * root.step
    y: root.blockHead + root.band - height
    width: Math.max(Tokens.trackHeight, (root.at - (root.now?.since ?? root.at)) * root.step)
    height: root.band / (root.now?.alone ? 3 : 1)
    color: root.pointed ? Tokens.ui3 : Tokens.tx2
  }

  Repeater {
    model: Math.floor(root.hours / 2) + 1
    ShellText {
      required property int index
      readonly property real place: index * 2 * root.hour * root.step
      visible: !root.brief && place < root.width - width
      x: place
      anchors.top: blocks.bottom
      anchors.topMargin: Tokens.gapSmall
      text: Qt.formatTime(new Date(root.from + index * 2 * root.hour), "HH")
      small: true
      color: Tokens.tx3
    }
  }
}
