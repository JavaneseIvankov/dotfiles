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
    // The launcher with this typed already: menus search ".a "
    function search(text: string) { MenuRequests.toggle("apps", text); }
    function modes() { Modes.reload(); }
    function calendar() { MenuRequests.toggle("calendar"); }
    function close() { MenuRequests.cancel(); }
    function state(): string {
      const m = root.picker.model;
      return JSON.stringify({ open: root.picker.opened, name: MenuRequests.current?.name ?? "", keyboard: m.keyboard || root.calendar.keyboard,
        due: root.picker.opened && m.due, text: m.text, count: m.matches.length, selected: m.selected, label: m.item?.label ?? "", mode: m.key, filter: m.filter,
        locked: m.locked, armed: m.armed !== "", note: m.item?.note ?? "", foot: m.foot?.text ?? "", style: Modes.style });
    }
  }
}
