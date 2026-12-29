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
    if (command) Quickshell.execDetached(root.start(command));
  }

  signal hidden(string name)

  // First wait until niri has taken the shell's surface off the screen: closing it
  // here is not yet that. After a second it runs anyway.
  function runWithout(namespace, command) {
    if (!command) return;
    hidden(namespace); // modules/WarmWindow.qml stays when it is closed
    Quickshell.execDetached(["sh", "-c",
      'n=0; while [ $n -lt 50 ] && niri msg layers | grep -qF "\\"$1\\""; do sleep 0.02; n=$((n + 1)); done; shift; exec "$@"',
      "sh", namespace].concat(root.start(command)));
  }

  // An installed application: its own words, not a line for a shell.
  function launch(words, directory, inTerminal) {
    let all = Array.from(words);
    if (inTerminal) all = Config.command("$TERMINAL").split(" ").concat(["-e"], all);
    if (directory) all = ["sh", "-c", 'cd "$1"; shift; exec "$@"', "sh", directory].concat(all);
    Quickshell.execDetached(root.runner ? [root.runner, all.join(" ")] : ["niri", "msg", "action", "spawn", "--"].concat(all));
  }

  function start(command) {
    return root.runner ? [root.runner, command] : ["niri", "msg", "action", "spawn-sh", "--", command];
  }
}
