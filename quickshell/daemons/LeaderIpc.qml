import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.leader

pragma ComponentBehavior: Bound

Scope {
  id: root

  required property var menu

  IpcHandler {
    target: "leader"

    function open() { root.menu.open(); }
    function close() { root.menu.close(); }
    function toggle() { root.menu.toggle(); }
    function state(): string { return root.menu.state(); }
    function press(key: string): string { return JSON.stringify(root.menu.pressKey(key)); }
  }
}
