pragma Singleton

import Quickshell

// The only place that runs a shell command chosen from a menu.
Singleton {
  id: root

  // Tests point this at a script that records the command instead of running it.
  readonly property string runner: Quickshell.env("SHELL_COMMAND_RUNNER") || ""

  // niri starts it, exactly as for a shortcut: apps get the variables from its
  // `environment` block and keep running when the shell restarts.
  function run(command) {
    if (!command) return;
    Quickshell.execDetached(root.runner
      ? [root.runner, command]
      : ["niri", "msg", "action", "spawn-sh", "--", command]);
  }
}
