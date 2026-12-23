import Quickshell
import Quickshell.Io
import qs.services

pragma ComponentBehavior: Bound

Scope {
  id: root

  required property var picker
  required property var calendar

  IpcHandler {
    target: "menus"

    function apps() { MenuRequests.toggle("apps"); }
    function calendar() { MenuRequests.toggle("calendar"); }
    function close() { MenuRequests.cancel(); }
    function state(): string {
      const m = root.picker.model;
      return JSON.stringify({ open: root.picker.opened, name: MenuRequests.current?.name ?? "", keyboard: m.keyboard || root.calendar.keyboard,
        text: m.text, count: m.matches.length, selected: m.selected, label: m.item?.label ?? "" });
    }
  }
}
