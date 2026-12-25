import QtQuick
import qs.components
import qs.modules.sidebar
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The time, always in the very middle. Before it what you do now and for how long, after it
// the date; dictation takes that place until its text is typed. Fills the bar, but only its
// items take clicks.
Item {
  id: root

  required property var sidebar
  required property bool centerBusy
  required property real rightNeeds // what the right side cannot do without
  required property real leftNeeds // the same of the left side
  readonly property real leftEdge: task.visible ? task.x : clock.x
  readonly property real rightEdge: after.x + after.width
  signal tipChanged(var button)

  component TipButton: BarButton {
    onTipShownChanged: root.tipChanged(this)
  }

  // What you do now; in a pause what waits for you, with the line you left yourself. The
  // name gives way, the time does not.
  TipButton {
    id: task
    objectName: "task"
    readonly property bool idle: Focus.now === null
    readonly property var paused: idle && Focus.between >= 0 ? Focus.paused[0] ?? null : null
    height: parent.height
    x: clock.x - width
    maximumTextWidth: Math.max(0, Math.min(Tokens.noticeNameWidth * 1.5, clock.x - root.leftNeeds - noteWidth - Tokens.gap * 4))
    text: Focus.now?.name ?? (paused ? [paused.name, paused.line].filter(Boolean).join(" · ") : "")
    label: text ? "" : "what now?"
    title: !idle
    tone: idle ? Tokens.tx2 : Tokens.tx
    note: idle ? paused ? `break ${Utils.Focus.length(Focus.between)}` : "" : Utils.Focus.length(Focus.elapsed)
    alert: Focus.over
    marked: false // the line below the bar says it
    active: MenuRequests.current?.name === "focus"
    tip: (idle ? [paused ? `Paused at ${Utils.Focus.length(paused.spent)}. Click to go on (Super+T)` : "Choose the one thing you do now (Super+T)"]
      : [text, [Utils.Focus.until(Focus.now), "Click: pause, done or something else (Super+T)"].filter(Boolean).join(". ")]).join("\n")
    onClicked: MenuRequests.toggle("focus")
  }

  TipButton {
    id: clock
    height: parent.height
    // The time is its last part, and that is what stands in the middle.
    x: Math.round(parent.width / 2 - width + Tokens.gap + textWidth / 2)
    readonly property string date: Qt.locale("en_US").toString(Time.date, "ddd d MMM")
    text: Qt.locale("en_US").toString(Time.date, "HH:mm")
    title: true
    tip: "Calendar (Super+E, u, c)"
    active: MenuRequests.current?.name === "calendar"
    onClicked: MenuRequests.toggle("calendar")
  }

  Row {
    id: after
    x: clock.x + clock.width + Tokens.gap
    height: parent.height

    // What day it is; nothing here moves when something is started.
    TipButton {
      visible: !Dictation.busy
      label: clock.date
      tip: "Calendar (Super+E, u, c)"
      onClicked: MenuRequests.toggle("calendar")
    }

    TipButton {
      visible: Dictation.recording
      icon: "●"
      text: `${Dictation.language}  ${Utils.Format.clock(Dictation.seconds)}`
      iconTone: Tokens.recording
      tip: "Dictation: click when you are done"
      onClicked: Dictation.toggle(Dictation.state)
    }

    TextButton {
      visible: Dictation.recording
      anchors.verticalCenter: parent.verticalCenter
      text: "done"
      strong: true
      onClicked: Dictation.toggle(Dictation.state)
    }

    TextButton {
      visible: Dictation.recording
      anchors.verticalCenter: parent.verticalCenter
      filled: false
      text: "discard"
      onClicked: Dictation.cancel()
    }

    TipButton {
      visible: Dictation.transcribing
      marks: [{ state: "working", count: "Transcribing" }]
      tip: "Dictation: the text is typed when it is ready"
    }
  }
}
