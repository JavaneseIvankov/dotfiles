import Quickshell
import Quickshell.Io
import qs.services

Scope {
  IpcHandler {
    target: "notifications"

    function reload() { Notifications.reload(); }
    function quiet() { Notifications.toggleDoNotDisturb(); }
    function clear() { Notifications.clear(); }
    function state(): string {
      return JSON.stringify({ enabled: Notifications.enabled, quiet: Notifications.doNotDisturb, unread: Notifications.unread,
        popups: Notifications.popups.map((item) => item.summary), ids: Notifications.ids });
    }
  }
}
