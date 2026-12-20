import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.bar
import qs.modules.leader

ShellRoot {
  IpcHandler {
    target: "shell"

    function ping(): string {
      return "pong";
    }

    function status(): string {
      return "ok";
    }
  }

  Variants {
    model: Quickshell.screens

    Bar {
      screen: modelData
    }
  }

  LeaderMenu {}
}
