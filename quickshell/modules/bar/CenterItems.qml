import QtQuick
import qs.components
import qs.modules.sidebar
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The time, always in the very middle. Before it the date, or what you do now and for how
// long. After it the AI sessions: how many, or the one that needs you. Dictation takes their place until its text is typed. Fills the bar, but only its
// items take clicks.
Item {
  id: root

  required property var sidebar
  required property bool centerBusy
  required property real rightNeeds // what the right side cannot do without
  required property real leftNeeds // the same of the left side
  readonly property real leftEdge: task.visible ? task.x : clock.x
  readonly property real rightEdge: after.x + after.width
  readonly property bool noticed: AiSessions.notice !== null && !centerBusy && !Dictation.busy
  signal tipChanged(var button)

  component TipButton: BarButton {
    onTipShownChanged: root.tipChanged(this)
  }

  // The name gives way, the time does not.
  TipButton {
    id: task
    objectName: "task"
    visible: Focus.now !== null
    height: parent.height
    x: clock.x - width
    maximumTextWidth: Math.max(0, Math.min(Tokens.noticeNameWidth, clock.x - root.leftNeeds - noteWidth - Tokens.gap * 4))
    text: Focus.now?.name ?? ""
    strong: true
    note: Focus.spent
    alert: Focus.over
    active: MenuRequests.current?.name === "focus"
    tip: `${text}\n${[Focus.now ? Utils.Focus.until(Focus.now) : "", "Click: done, stop or something else (Super+T)"].filter(Boolean).join(". ")}`
    onClicked: MenuRequests.toggle("focus")
  }

  TipButton {
    id: clock
    height: parent.height
    // The time is its last part, and that is what stands in the middle.
    x: Math.round(parent.width / 2 - width + Tokens.gap + textWidth / 2)
    readonly property string date: Qt.locale("en_US").toString(Time.date, "ddd d MMM")
    label: task.visible ? "" : date
    text: Qt.locale("en_US").toString(Time.date, "HH:mm")
    title: true
    tip: `${task.visible ? date + "\n" : ""}Calendar (Super+E, u, c)`
    active: MenuRequests.current?.name === "calendar"
    onClicked: MenuRequests.toggle("calendar")
  }

  Row {
    id: after
    x: clock.x + clock.width + Tokens.gap
    height: parent.height

    Loader {
      active: root.noticed
      visible: active
      height: parent.height
      sourceComponent: NoticeView {
        maximumWidth: root.width - after.x - root.rightNeeds - Tokens.gap * 2
        session: AiSessions.notice
        onChosen: AiSessions.jump(session.id)
        onDismissed: AiSessions.dismiss()
      }
    }

    TipButton {
      visible: !root.noticed && !Dictation.busy
      marks: Utils.Sessions.marks(AiSessions.sessions)
      label: AiSessions.status === "failed" ? "AI ?" : marks.length ? "" : "AI"
      tip: AiSessions.status === "ok" ? `${Utils.Sessions.summary(AiSessions.sessions)}\nRight click: go to the one waiting longest`
        : Utils.Sessions.emptyText(AiSessions.status)
      active: root.sidebar.opened && root.sidebar.tab === "ai"
      onClicked: (button) => button === Qt.RightButton ? AiSessions.jumpToWaiting() : root.sidebar.toggleByClick("ai")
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
