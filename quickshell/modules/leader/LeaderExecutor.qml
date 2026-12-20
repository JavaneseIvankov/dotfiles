import QtQuick

// The single execution seam for leader leaf actions. Nothing here spawns a
// process: it records the resolved command and emits it, so tests can assert
// exactly what would run while the real shell decides how to run it.
QtObject {
  id: root

  property var lastAction: null
  property string lastCommand: ""

  signal executed(var action, string resolvedCommand)

  function execute(action, resolvedCommand) {
    lastAction = action;
    lastCommand = resolvedCommand;
    executed(action, resolvedCommand);
  }
}
