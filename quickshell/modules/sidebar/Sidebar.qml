import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.modules
import qs.modules.sidebar
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The right sidebar, over the focused output.
Scope {
  id: root

  readonly property alias model: sidebarModel

  SidebarModel {
    id: sidebarModel
    sessions: AiSessions.sessions
    systemIds: SystemControls.ids
    passive: SystemControls.passive
    systemHeads: SystemControls.ids.filter((id) => SystemControls.heading(id) !== "")
    nowRows: Utils.Overview.rows({ sessions: AiSessions.sessions, status: AiSessions.status,
      notices: Notifications.enabled ? Notifications.latest : null, system: SystemControls.nowIds })
    onChosen: (id) => AiSessions.jump(id)
    notifIds: Notifications.ids
    follow: (id) => Notifications.follow(id)
    onActivated: (id) => {
      // What it holds is shown on its own tab.
      if (tab === "now" && SystemControls.holds(id)) {
        tab = "system";
        return SystemControls.open(id);
      }
      // Not in the way of what comes forward.
      if (kindOf(id) === "system" ? SystemControls.activate(id) : Notifications.activate(id)) leave();
    }
    onGroupAsked: (id) => Notifications.open(id)
    onDismissed: (id) => Notifications.dismiss(id)
    onPressed: (id, index) => { if (Notifications.press(id, index)) leave(); }
    onCleared: Notifications.clear()
    onQuietToggled: Notifications.toggleDoNotDisturb()
    onAdjusted: (id, direction) => SystemControls.adjust(id, direction)
    onMenuRequested: (id) => { if (SystemControls.menu(id)) leave(); }
    onBacked: (id) => SystemControls.close(id)
    onTabChanged: SystemControls.closeMenu()
    onOpenedChanged: {
      // The list answers the message, so it need not stay.
      if (opened) AiSessions.dismiss();
      SystemControls.closeMenu();
    }
  }

  // Which of the two windows below has the keyboard. It may go from one to the other;
  // when neither has it, something else was clicked.
  property bool keysHeld: false
  property bool viewHeld: false
  onKeysHeldChanged: Qt.callLater(root.followKeyboard)
  onViewHeldChanged: Qt.callLater(root.followKeyboard)

  function followKeyboard() {
    if (sidebarModel.keyboard && !keysHeld && !viewHeld) {
      sidebarModel.focused = false;
      // On a busy machine a whole click can be over before this runs.
      if (Date.now() - sidebarModel.barPressed > Tokens.blurDelay * 10) blurred.restart();
    }
    sidebarModel.keyboard = keysHeld || viewHeld;
  }

  // The press on the bar may come just after the keyboard has gone.
  SequentialAnimation {
    id: blurred
    PauseAnimation { duration: Tokens.blurDelay }
    ScriptAction { script: sidebarModel.blur() }
  }

  Connections {
    target: sidebarModel
    function onBarPressedChanged() { blurred.stop(); }
    function onFocusedChanged() { if (sidebarModel.focused) blurred.stop(); }
  }

  // Opened with a click it has no keyboard to lose: then it goes when another window
  // gets the focus, or none does, such as for the drop-down terminal. Not when the
  // focus only returns to the window that had it.
  property var lastWindow: null
  readonly property var focusedWindow: Niri.state.focusedWindowId ?? null
  onFocusedWindowChanged: {
    if (focusedWindow === null || focusedWindow !== lastWindow) sidebarModel.blur();
    if (focusedWindow !== null) lastWindow = focusedWindow;
  }

  Connections {
    target: MenuRequests
    function onSidebarAsked() { sidebarModel.toggleByKey(); }
    function onWaitingAsked() { AiSessions.jumpToWaiting(); }
  }

  // Into what was opened, and out of it again.
  Connections {
    target: SystemControls
    function onWent(id, from, to) {
      if (sidebarModel.tab !== "system") return;
      sidebarModel.select(id);
      sidebarModel.gathered(from, to);
    }
  }

  Binding {
    target: SystemControls
    property: "watched"
    value: sidebarModel.opened && sidebarModel.tab === "system"
  }

  Binding {
    target: Stats
    property: "watched"
    value: sidebarModel.opened && ["now", "system"].includes(sidebarModel.tab)
  }

  Binding {
    target: Brightness
    property: "watched"
    value: sidebarModel.opened && ["now", "system"].includes(sidebarModel.tab)
  }

  Binding {
    target: Notifications
    property: "glimpsed"
    value: sidebarModel.noticesInView
  }

  Binding {
    target: Notifications
    property: "topSeen"
    value: sidebarModel.opened && sidebarModel.tab === "notif" && sidebarModel.topInView
  }

  Binding {
    target: Notifications
    property: "restSeen"
    value: sidebarModel.opened && sidebarModel.tab === "notif" && sidebarModel.restInView
  }

  // Not pinned: a click anywhere else closes it.
  WarmWindow {
    name: "shell-sidebar-outside"
    turn: 4
    opened: sidebarModel.opened && !sidebarModel.pinned
    layer: WlrLayer.Top
    keyboardFocus: WlrKeyboardFocus.None

    content: ClickArea {
      cursorShape: Qt.ArrowCursor
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      onChosen: sidebarModel.close()
    }
  }

  WarmWindow {
    id: view
    name: "shell-sidebar"
    turn: 3
    opened: sidebarModel.opened
    breadth: Tokens.sidebarWidth
    reserved: sidebarModel.pinned ? Tokens.sidebarWidth : 0 // windows make room for it
    // Clicking here takes no keyboard, but does not take it away either.
    keyboardFocus: sidebarModel.focused ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    onKeyboardChanged: root.viewHeld = keyboard
    keepsContent: false

    content: FocusScope {
      focus: true

      SidebarKeys { model: sidebarModel }

      SidebarView {
        width: parent.width
        height: parent.height
        model: sidebarModel
        now: Time.date.getTime()
        controls: SystemControls
        sessionRows: ScriptModel { values: AiSessions.sessions; objectProp: "id" }
        aiStatus: AiSessions.status
        systemRows: ScriptModel { values: SystemControls.ids }
        nowRows: ScriptModel { values: sidebarModel.nowRows.filter((row) => row.kind !== "system"); objectProp: "id" }
        dockRows: ScriptModel { values: SystemControls.nowIds }
        notifications: Notifications
        notificationRows: ScriptModel { values: Notifications.rows; objectProp: "id" }

        NumberAnimation on x {
          from: Tokens.sidebarWidth
          to: 0
          duration: Tokens.motionNormal
          easing.type: Easing.OutCubic
        }
      }
    }
  }

  // Holds the keyboard while the sidebar has it. niri gives the keyboard to a new
  // on-demand surface, and takes it back when something else is clicked; the
  // sidebar itself is not new. This one is each time, so it waits for the first picture,
  // which it would hold up.
  LazyLoader {
    active: sidebarModel.focused && view.seen

    PanelWindow {
      anchors.top: true
      anchors.right: true
      implicitWidth: 1
      implicitHeight: 1
      exclusiveZone: 0
      color: "transparent"
      mask: Region {}
      WlrLayershell.namespace: "shell-sidebar-keys"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

      SidebarKeys {
        model: sidebarModel
        property bool held: Window.active
        onHeldChanged: root.keysHeld = held
        Component.onDestruction: root.keysHeld = false
      }
    }
  }
}
