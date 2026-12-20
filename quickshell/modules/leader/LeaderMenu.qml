import QtQuick
import Quickshell
import qs.modules.leader
import qs.services

pragma ComponentBehavior: Bound

// Leader menu surface: renders generated Section 5 model and executes resolved leaves.
// Generated models and external file reads are owned by services.Config.
Scope {
  id: root

  readonly property alias opened: leaderModel.opened
  readonly property alias model: leaderModel
  readonly property alias executor: leaderExecutor

  LeaderModel {
    id: leaderModel
    Component.onCompleted: setModels(Config.leader, Config.roles)
  }

  LeaderExecutor {
    id: leaderExecutor
  }

  function open() {
    leaderModel.open();
  }

  function close() {
    leaderModel.close();
  }

  function toggle() {
    leaderModel.toggle();
  }

  function pressKey(key) {
    var hit = leaderModel.handleKey(key);
    if (hit) leaderExecutor.execute(hit.action, hit.command);
    return hit;
  }

  function state(): string {
    return leaderModel.stateJson();
  }
}
