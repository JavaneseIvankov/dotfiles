pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
  id: root

  readonly property string leaderPath: `${Quickshell.shellDir}/generated/leader.json`
  readonly property string rolesPath: `${Quickshell.shellDir}/generated/roles.json`
  property var leader: ({ root: { kind: "submenu", key: null, label: "Leader", children: [] } })
  property var roles: ({ order: [], tokens: ({}) })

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
      root.leader = JSON.parse(leaderFile.text());
    } catch (error) {
      console.warn("config: failed to parse generated/leader.json: " + error);
    }
    try {
      root.roles = JSON.parse(rolesFile.text());
    } catch (error) {
      console.warn("config: failed to parse generated/roles.json: " + error);
    }
  }
}
