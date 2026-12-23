import Quickshell
import Quickshell.Io
import qs.services

pragma ComponentBehavior: Bound

Scope {
  IpcHandler {
    target: "bar"

    function toggle() { BarState.toggle(); }
    function reload() { BarState.reload(); }
    function reveal() { BarState.hidden = false; }
    function state(): string {
      return JSON.stringify({ enabled: BarState.enabled, shown: BarState.shown, floating: BarState.floating, dictation: Dictation.state });
    }
  }
}
