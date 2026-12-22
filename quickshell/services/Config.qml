pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils 1.0 as Utils

Singleton {
  id: root

  readonly property string leaderPath: `${Quickshell.shellDir}/generated/leader.json`
  readonly property string rolesPath: `${Quickshell.shellDir}/generated/roles.json`
  readonly property var leader: leaderState.value
  readonly property var roles: rolesState.value

  // The command a role stands for, from specs/keymaps.md.
  function command(token) {
    return roles.tokens[token]?.provider ?? "";
  }

  QtObject {
    id: leaderState
    property var value: Utils.ShellConfig.emptyLeader()
  }

  QtObject {
    id: rolesState
    property var value: Utils.ShellConfig.emptyRoles()
  }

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

  Component.onCompleted: {
    try {
      leaderState.value = Utils.ShellConfig.parseLeader(leaderFile.text());
    } catch (error) {
      console.warn("config: failed to parse generated/leader.json: " + error);
    }
    try {
      rolesState.value = Utils.ShellConfig.parseRoles(rolesFile.text());
    } catch (error) {
      console.warn("config: failed to parse generated/roles.json: " + error);
    }
  }
}
