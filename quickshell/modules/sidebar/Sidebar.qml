import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.modules.sidebar
import qs.services

pragma ComponentBehavior: Bound

// The right sidebar, over the focused output. Exists only while open.
Scope {
  id: root

  readonly property alias model: sidebarModel

  SidebarModel {
    id: sidebarModel
    sessions: AiSessions.sessions
    systemIds: SystemControls.ids
    onChosen: (id) => AiSessions.jump(id)
    notifIds: Notifications.ids
    follow: (id) => Notifications.follow(id)
    onActivated: (id) => {
      // Not in the way of what comes forward.
      if (tab === "system" ? SystemControls.activate(id) : Notifications.activate(id)) leave();
    }
    onDismissed: (id) => Notifications.dismiss(id)
    onPressed: (id, index) => { if (Notifications.press(id, index)) leave(); }
    onCleared: Notifications.clear()
    onQuietToggled: Notifications.toggleDoNotDisturb()
    onAdjusted: (id, direction) => SystemControls.adjust(id, direction)
    onMenuRequested: (id) => { if (SystemControls.menu(id)) leave(); }
    onBack: SystemControls.back()
    onTabChanged: SystemControls.closeMenu()
    onOpenedChanged: {
      // The list answers the message, so it need not stay.
      if (opened) AiSessions.dismiss();
      SystemControls.closeMenu();
    }
  }

  // Into a menu: at its top. Out of it: on the icon it belongs to.
  Connections {
    target: SystemControls
    function onMenusChanged() {
      if (sidebarModel.tab === "system") sidebarModel.select(SystemControls.menus.length ? "back" : SystemControls.menuOwner);
    }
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
    property: "listSeen"
    value: sidebarModel.opened && sidebarModel.tab === "notif" && sidebarModel.newestInView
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

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: sidebarModel.close()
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
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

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
        onHeldChanged: {
          sidebarModel.keyboard = held;
          if (!held) sidebarModel.focused = false;
        }
        Component.onDestruction: sidebarModel.keyboard = false
      }
    }
  }
}
