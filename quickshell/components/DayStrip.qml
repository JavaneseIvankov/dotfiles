import QtQuick
import qs.components
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The day so far: what was chosen as blocks, the time between as dots, one for five minutes.
// A task fills its block; what is no task, and only has its time, is a low one.
Item {
  id: root

  property var log: [] // [{ name, id, since, until, done }]
  property real at: 0
  property var length: Utils.Focus.length // how a time is written
  readonly property real hour: 3600000
  readonly property real band: Tokens.gap * 2
  readonly property real from: Math.floor((log[0]?.since ?? at) / hour) * hour
  readonly property int hours: Math.max(10, Math.ceil((at - from) / hour))
  readonly property real step: width / (hours * hour)
  readonly property var last: log[log.length - 1] ?? null
  property var pointed: null
  signal opened(entry: var)
  readonly property var told: pointed ?? last
  readonly property int chosen: log.reduce((sum, one) => sum + Utils.Focus.minutesOf(one), 0)
  readonly property var dots: {
    const out = [];
    log.forEach((one, i) => {
      const end = log[i + 1]?.since ?? at;
      for (let t = one.until + 150000; t < end - 100000; t += 300000) out.push(t);
    });
    return out;
  }
  implicitHeight: told ? head.height + root.band + Tokens.gapSmall + Tokens.fontSizeSmall + Tokens.gap * 2 : 0

  Item {
    id: head
    width: parent.width
    height: Tokens.rowHeight

    Mark {
      id: sign
      anchors.verticalCenter: parent.verticalCenter
      state: root.told?.done ? "done" : ""
      fresh: true
    }
    ShellText {
      id: name
      width: Math.min(implicitWidth, head.width - x - kind.width - time.width - Tokens.gap * 4)
      anchors.left: sign.right
      anchors.leftMargin: Tokens.gap * 2
      anchors.verticalCenter: parent.verticalCenter
      text: root.told?.name ?? ""
      title: true
    }
    ShellText {
      id: kind
      objectName: "kind"
      anchors.left: name.right
      anchors.leftMargin: Tokens.gap * 2
      anchors.baseline: name.baseline
      text: root.told && Utils.Focus.isTimeOnly(root.told) ? "time only" : ""
      small: true
      color: Tokens.tx3
    }
    ShellText {
      id: time
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: root.told ? root.length(Utils.Focus.minutesOf(root.told)) : ""
      title: true
    }
  }

  Item {
    id: blocks
    anchors.top: head.bottom
    width: parent.width
    height: root.band

    Repeater {
      model: root.dots
      Rectangle {
        required property real modelData
        x: (modelData - root.from) * root.step
        anchors.bottom: parent?.bottom
        anchors.bottomMargin: Tokens.trackHeight
        width: Tokens.trackHeight
        height: Tokens.trackHeight
        color: Tokens.tx3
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
        color: (root.pointed ? modelData.since === root.pointed.since : index === root.log.length - 1) ? Tokens.tx2 : Tokens.ui3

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

  Repeater {
    model: Math.floor(root.hours / 2) + 1
    ShellText {
      required property int index
      readonly property real place: index * 2 * root.hour * root.step
      visible: place < root.width - width
      x: place
      anchors.top: blocks.bottom
      anchors.topMargin: Tokens.gapSmall
      text: Qt.formatTime(new Date(root.from + index * 2 * root.hour), "HH")
      small: true
      color: Tokens.tx3
    }
  }
}
