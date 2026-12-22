import Quickshell
import Quickshell.Io
import qs.services

Scope {
  id: root

  required property var picker

  IpcHandler {
    target: "menus"

    function apps() { MenuRequests.toggleApps(); }
    function close() { MenuRequests.cancel(); }
    function state(): string {
      const m = root.picker.model;
      return JSON.stringify({ open: root.picker.opened, name: MenuRequests.current?.name ?? "", keyboard: m.keyboard,
        text: m.text, count: m.matches.length, selected: m.selected, label: m.item?.label ?? "" });
    }
  }
}
