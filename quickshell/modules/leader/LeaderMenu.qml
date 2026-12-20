import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.leader

// Leader menu surface: renders the generated Section 5 tree and turns key
// presses into actions resolved by the model. The SSOT -> shell contract is
// quickshell/generated/{leader,roles}.json; no key or label is hardcoded here.
Scope {
  id: root

  readonly property alias opened: leaderModel.opened
  readonly property alias model: leaderModel
  readonly property alias executor: leaderExecutor

  // Relative URLs only: resolved from this file's own location.
  readonly property string leaderPath: Qt.resolvedUrl("../generated/leader.json").toString().replace(/^file:\/\//, "")
  readonly property string rolesPath: Qt.resolvedUrl("../generated/roles.json").toString().replace(/^file:\/\//, "")

  FileView {
    id: leaderFile
    path: root.leaderPath
    blockLoading: true
  }

  FileView {
    id: rolesFile
    path: root.rolesPath
    blockLoading: true
  }

  LeaderModel {
    id: leaderModel
  }

  LeaderExecutor {
    id: leaderExecutor
  }

  Component.onCompleted: {
    var leaderData = null;
    var rolesData = null;
    try {
      leaderData = JSON.parse(leaderFile.text());
    } catch (e) {
      console.warn("leader: failed to parse generated/leader.json: " + e);
    }
    try {
      rolesData = JSON.parse(rolesFile.text());
    } catch (e2) {
      console.warn("leader: failed to parse generated/roles.json: " + e2);
    }
    leaderModel.setModels(leaderData, rolesData);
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

  // Key press -> model resolution; leaf actions go through the executor seam.
  function pressKey(key) {
    var hit = leaderModel.handleKey(key);
    if (hit) executor.execute(hit.action, hit.command);
    return hit;
  }

  function state(): string {
    return leaderModel.stateJson();
  }

  IpcHandler {
    target: "leader"

    function open() { root.open(); }
    function close() { root.close(); }
    function toggle() { root.toggle(); }
    function state(): string { return root.state(); }
    function press(key: string): string { return JSON.stringify(root.pressKey(key)); }
  }
}
