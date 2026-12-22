import Quickshell
import Quickshell.Io
import qs.services

pragma ComponentBehavior: Bound

Scope {
  required property var sidebar

  IpcHandler {
    target: "sidebar"

    // Shortcut: opens with the keyboard. Click: without.
    function key() { sidebar.model.toggleByKey(); }
    function click() { sidebar.model.toggleByClick(); }
    function system() { sidebar.model.toggleByClick("system"); }
    function notifications() { sidebar.model.toggleByKey("notif"); }
    function close() { sidebar.model.close(); }
    function state(): string {
      const m = sidebar.model;
      return JSON.stringify({ open: m.opened, tab: m.tab, focused: m.focused, pinned: m.pinned, keyboard: m.keyboard, selected: m.selectedIndex,
        counts: AiSessions.counts, notice: AiSessions.notice ? AiSessions.notice.id : null });
    }
    function jumpToWaiting() { AiSessions.jumpToWaiting(); }
  }
}
