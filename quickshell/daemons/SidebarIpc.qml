import Quickshell
import Quickshell.Io
import qs.services

pragma ComponentBehavior: Bound

Scope {
  id: root

  required property var sidebar

  IpcHandler {
    target: "sidebar"

    // A shortcut opens it with the keyboard, a click without.
    function key() { root.sidebar.model.toggleByKey(); }
    function systemKey() { root.sidebar.model.toggleByKey("system"); }
    function click() { root.sidebar.model.toggleByClick("waiting"); }
    function system() { root.sidebar.model.toggleByClick("system"); }
    function notifications() { root.sidebar.model.toggleByKey(); } // from scripts/notifications.sh
    function close() { root.sidebar.model.close(); }
    function state(): string {
      const m = root.sidebar.model;
      return JSON.stringify({ open: m.opened, tab: m.tab, focused: m.focused, pinned: m.pinned, keyboard: m.keyboard, selected: m.selectedIndex, row: m.selectedId, value: m.tab === "system" ? SystemControls.row(m.selectedId)?.value ?? "" : "",
        ai: AiSessions.status, counts: AiSessions.counts, notice: AiSessions.notice ? AiSessions.notice.id : null });
    }
    function jumpToWaiting() { AiSessions.jumpToWaiting(); }
  }
}
