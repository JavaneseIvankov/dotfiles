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
    systemIds: SystemControls.ids
    passive: SystemControls.passive
    letters: SystemControls.letters
    systemHeads: SystemControls.ids.filter((id) => SystemControls.heading(id) !== "")
    waitingRows: Utils.Waiting.rows({ sessions: AiSessions.sessions, status: AiSessions.status, notices: Notifications.rows, unfolded: sidebarModel.unfolded })
    onChosen: (id) => AiSessions.jump(id)
    follow: (id) => Notifications.follow(id)
    caller: () => AiSessions.caller()
    onActivated: (id) => {
      // Not in the way of what comes forward.
      if (kindOf(id) === "system" ? SystemControls.activate(id) : Notifications.activate(id)) leave();
    }
    onLeft: (does, what) => {
      if (does === "open") MenuRequests.shortcut(what);
      else if (does === "start") Commands.run(Config.command(what));
      else Niri.act(what);
    }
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
      if (opened) {
        AiSessions.dismiss();
        Notifications.lookedAt = Date.now();
      } else Notifications.openedApps = [];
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
    function onSidebarAsked(tab) { sidebarModel.toggleByKey(tab); }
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
    value: sidebarModel.opened && sidebarModel.tab === "system"
  }

  Binding {
    target: Brightness
    property: "watched"
    value: sidebarModel.opened && sidebarModel.tab === "system"
  }

  Binding {
    target: Notifications
    property: "glimpsed"
    value: sidebarModel.noticesInView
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
    onEscaped: sidebarModel.handleKey("Escape")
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
        systemRows: ScriptModel { values: SystemControls.ids }
        waitingRows: ScriptModel { values: sidebarModel.waitingRows; objectProp: "id" }
        notifications: Notifications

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
      id: catcher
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

      HoldsSuper {
        window: catcher
        onEscaped: sidebarModel.handleKey("Escape")
      }

      SidebarKeys {
        model: sidebarModel
        property bool held: Window.active
        onHeldChanged: root.keysHeld = held
        // The first key can arrive before Qt calls this window active: see WarmWindow.
        readonly property var place: Window.window
        onPlaceChanged: if (place) forceActiveFocus()
        Component.onDestruction: root.keysHeld = false
      }
    }
  }
}
