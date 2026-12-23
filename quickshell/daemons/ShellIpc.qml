import Quickshell
import Quickshell.Io

Scope {
  IpcHandler {
    target: "shell"

    function ping(): string {
      return "pong";
    }

    function status(): string {
      return "ok";
    }
  }
}
