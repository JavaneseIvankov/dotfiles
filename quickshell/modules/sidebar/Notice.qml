import Quickshell
import Quickshell.Wayland
import qs.modules.sidebar
import qs.services

pragma ComponentBehavior: Bound

// The "needs you" message at the top centre, for when there is no bar to show it in. Never takes the keyboard, and gives
// way to a tool that is using the centre.
Scope {
  id: root

  required property bool centerBusy

  LazyLoader {
    active: AiSessions.notice !== null && !root.centerBusy && !BarState.shown

    PanelWindow {
      anchors.top: true
      exclusiveZone: 0
      implicitWidth: view.implicitWidth
      implicitHeight: view.implicitHeight
      color: "transparent"
      WlrLayershell.namespace: "shell-notice"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      NoticeView {
        id: view
        anchors.fill: parent
        session: AiSessions.notice
        onChosen: AiSessions.jump(session.id)
        onDismissed: AiSessions.dismiss()
      }
    }
  }
}
