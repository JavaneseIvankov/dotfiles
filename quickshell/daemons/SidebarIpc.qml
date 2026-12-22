import Quickshell
import Quickshell.Io
import qs.services

pragma ComponentBehavior: Bound

Scope {
  id: root

  required property var sidebar

  IpcHandler {
    target: "sidebar"

    // Shortcut: opens with the keyboard. Click: without.
    function key() { root.sidebar.model.toggleByKey(); }
    function click() { root.sidebar.model.toggleByClick(); }
    function system() { root.sidebar.model.toggleByClick("system"); }
    function notifications() { root.sidebar.model.toggleByKey("notif"); }
    function close() { root.sidebar.model.close(); }
    function state(): string {
      const m = root.sidebar.model;
      return JSON.stringify({ open: m.opened, tab: m.tab, focused: m.focused, pinned: m.pinned, keyboard: m.keyboard, selected: m.selectedIndex,
        ai: AiSessions.status, counts: AiSessions.counts, notice: AiSessions.notice ? AiSessions.notice.id : null });
    }
    function jumpToWaiting() { AiSessions.jumpToWaiting(); }
  }
}
