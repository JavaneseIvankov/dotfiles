import QtQuick
import qs.components
import qs.modules.sidebar
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

// Clock and AI sessions. Dictation takes the place of the clock while it records,
// and a session that needs you takes both, unless a tool is using the centre.
Row {
  id: root

  required property var sidebar
  required property bool centerBusy
  required property real room
  readonly property bool noticed: AiSessions.notice !== null && !centerBusy && !Dictation.recording
  signal tipChanged(var button)

  component TipButton: BarButton {
    onTipShownChanged: root.tipChanged(this)
  }

  Loader {
    active: root.noticed
    visible: active
    height: parent.height
    sourceComponent: NoticeView {
      maximumWidth: root.room
      session: AiSessions.notice
      onChosen: AiSessions.jump(session.id)
      onDismissed: AiSessions.dismiss()
    }
  }

  TipButton {
    visible: !root.noticed && !Dictation.recording
    text: Qt.locale("en_US").toString(Time.date, "ddd d MMM  HH:mm")
    tip: "Calendar (Super+E, u, c)"
    active: MenuRequests.current?.name === "calendar"
    onClicked: MenuRequests.toggle("calendar")
  }

  Row {
    visible: Dictation.recording
    height: parent.height
    spacing: Tokens.gapSmall

    TipButton {
      icon: "\u{f05cb}"
      text: `${Dictation.language}  ${Utils.Format.clock(Dictation.seconds)}`
      tone: Tokens.recording
      tip: "Dictation: click when you are done"
      onClicked: Dictation.toggle(Dictation.state)
    }

    TextButton {
      height: parent.height
      text: "done"
      strong: true
      onClicked: Dictation.toggle(Dictation.state)
    }

    TextButton {
      height: parent.height
      text: "discard"
      onClicked: Dictation.cancel()
    }
  }

  TipButton {
    visible: !root.noticed
    markup: true
    text: Utils.Sessions.marker(AiSessions.sessions, Tokens.attention, Tokens.success, AiSessions.status === "failed")
    tip: AiSessions.status === "ok" ? `${Utils.Sessions.summary(AiSessions.sessions)}\nRight click: go to the one waiting longest`
      : Utils.Sessions.emptyText(AiSessions.status)
    active: root.sidebar.opened && root.sidebar.tab === "ai"
    onClicked: (button) => button === Qt.RightButton ? AiSessions.jumpToWaiting() : root.sidebar.toggleByClick("ai")
  }
}
