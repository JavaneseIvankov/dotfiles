import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.modules.sidebar
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

// The right sidebar, over the focused output. Exists only while open.
Scope {
  id: root

  readonly property alias model: sidebarModel

  SidebarModel {
    id: sidebarModel
    sessions: AiSessions.sessions
    systemIds: SystemControls.ids
    passive: SystemControls.passive
    systemHeads: SystemControls.ids.filter((id) => SystemControls.heading(id) !== "")
    updateRows: Utils.Overview.rows({ sessions: AiSessions.sessions, status: AiSessions.status,
      notices: Notifications.enabled ? Notifications.latest : null, allNotices: Notifications.rows, unfolded: sidebarModel.unfolded })
    onChosen: (id) => AiSessions.jump(id)
    notifIds: Notifications.ids
    follow: (id) => Notifications.follow(id)
    onActivated: (id) => {
      // What it holds is shown on its own tab.
      if (tab === "updates" && SystemControls.holds(id)) {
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
    value: sidebarModel.opened && ["updates", "system"].includes(sidebarModel.tab)
  }

  Binding {
    target: Brightness
    property: "watched"
    value: sidebarModel.opened && ["updates", "system"].includes(sidebarModel.tab)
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
  LazyLoader {
    active: sidebarModel.opened && !sidebarModel.pinned

    PanelWindow {
      anchors.top: true
      anchors.bottom: true
      anchors.left: true
      anchors.right: true
      exclusiveZone: 0
      color: "transparent"
      WlrLayershell.namespace: "shell-sidebar-outside"
      WlrLayershell.layer: WlrLayer.Top

      ClickArea {
        anchors.fill: parent
        cursorShape: Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onChosen: sidebarModel.close()
      }
    }
  }

  LazyLoader {
    active: sidebarModel.opened

    PanelWindow {
      id: window

      anchors.top: true
      anchors.bottom: true
      anchors.right: true
      implicitWidth: Tokens.sidebarWidth
      // Pinned: windows make room for it.
      exclusiveZone: sidebarModel.pinned ? Tokens.sidebarWidth : 0
      color: "transparent"
      WlrLayershell.namespace: "shell-sidebar"
      WlrLayershell.layer: WlrLayer.Overlay
      // Clicking here takes no keyboard, but does not take it away either.
      WlrLayershell.keyboardFocus: sidebarModel.focused ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

      SidebarKeys {
        model: sidebarModel
        property bool held: Window.active
        onHeldChanged: root.viewHeld = held
        Component.onDestruction: root.viewHeld = false
      }

      SidebarView {
        id: view
        width: parent.width
        height: parent.height
        model: sidebarModel
        now: Time.date.getTime()
        controls: SystemControls
        sessionRows: ScriptModel { values: AiSessions.sessions; objectProp: "id" }
        aiStatus: AiSessions.status
        systemRows: ScriptModel { values: SystemControls.ids }
        updateRows: ScriptModel { values: sidebarModel.updateRows.filter((row) => row.kind !== "system"); objectProp: "id" }
        dockRows: ScriptModel { values: [] }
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
  // sidebar itself could only get it by being closed and opened again.
  LazyLoader {
    active: sidebarModel.focused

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
