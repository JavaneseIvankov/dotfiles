import QtQuick
import qs.components
import qs.modules.sidebar
import qs.services
import qs.utils 1.0 as Utils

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

  component Item: BarButton {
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

  Item {
    visible: !root.noticed && !Dictation.recording
    text: Qt.locale("en_US").toString(Time.date, "ddd d MMM  HH:mm")
    tip: Utils.Format.monthText(Time.date.getFullYear(), Time.date.getMonth(), Time.date.getDate())
  }

  Row {
    visible: Dictation.recording
    height: parent.height

    Item {
      icon: "\u{f05cb}"
      text: `${Dictation.language}  ${Utils.Format.clock(Dictation.seconds)}`
      tone: Tokens.recording
      tip: "Stop dictation"
      onClicked: Dictation.toggle(Dictation.state)
    }

    TextButton {
      height: parent.height
      text: "stop"
      onClicked: Dictation.toggle(Dictation.state)
    }

    TextButton {
      height: parent.height
      text: "cancel"
      onClicked: Dictation.cancel()
    }
  }

  Item {
    visible: !root.noticed
    markup: true
    text: Utils.Sessions.marker(AiSessions.sessions, Tokens.attention, Tokens.success)
    tip: `${Utils.Sessions.summary(AiSessions.sessions)}\nRight click: go to the one waiting longest`
    active: root.sidebar.opened && root.sidebar.tab === "ai"
    onClicked: (button) => button === Qt.RightButton ? AiSessions.jumpToWaiting() : root.sidebar.toggleByClick("ai")
  }
}
