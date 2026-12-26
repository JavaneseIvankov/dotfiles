import Quickshell
import Quickshell.Io
import qs.services

// Used by scripts/polkit.sh and the tests. Only says whether something is asked: it
// can neither show nor give an answer.
Scope {
  id: root

  required property var password

  IpcHandler {
    target: "password"

    function reload(): void { Authorization.reload(); }
    function state(): string { return root.password.state(); }
  }
}
