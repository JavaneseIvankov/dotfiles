import Quickshell
import Quickshell.Io
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

Scope {
  IpcHandler {
    target: "focus"

    // What is shown in the bar, what waits, the small card, and how the list of tasks is doing.
    function state(): string {
      return JSON.stringify({ name: Focus.now?.name ?? "", spent: Focus.spent, over: Focus.over, tasks: Focus.status,
        paused: Focus.paused.map((one) => [one.name, Utils.Focus.length(one.spent), one.line].filter(Boolean).join(", ")), card: Focus.card?.text ?? "" });
    }
  }
}
