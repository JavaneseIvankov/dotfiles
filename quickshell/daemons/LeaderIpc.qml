import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.leader

pragma ComponentBehavior: Bound

Scope {
  required property var menu

  IpcHandler {
    target: "leader"

    function open() { menu.open(); }
    function close() { menu.close(); }
    function toggle() { menu.toggle(); }
    function state(): string { return menu.state(); }
    function press(key: string): string { return JSON.stringify(menu.pressKey(key)); }
  }
}
