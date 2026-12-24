import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.password
import qs.services

pragma ComponentBehavior: Bound

// The window that asks for a password when a program needs an administrator. Exists
// only while polkit waits for an answer.
Scope {
  id: root

  required property var leader
  readonly property bool opened: Authorization.flow !== null
  property bool keyboard: false

  function state(): string {
    const flow = Authorization.flow;
    return JSON.stringify({ chosen: Authorization.chosen, registered: Authorization.registered, open: opened, keyboard: keyboard, waiting: flow?.isResponseRequired ?? false, failed: flow?.failed ?? false });
  }

  // The centre belongs to one tool at a time, and this one cannot wait.
  onOpenedChanged: {
    if (!opened) return;
    MenuRequests.cancel();
    leader.close();
  }

  LazyLoader {
    active: root.opened

    PanelWindow {
      anchors.top: true
      anchors.bottom: true
      anchors.left: true
      anchors.right: true
      exclusiveZone: 0
      color: "transparent"
      WlrLayershell.namespace: "shell-password"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      PasswordView {
        anchors.fill: parent
        flow: Authorization.flow
        property bool held: Window.active
        onHeldChanged: root.keyboard = held
        Component.onDestruction: root.keyboard = false
      }
    }
  }
}
