import QtQuick
import Quickshell
import qs.modules.bar
import qs.components
import qs.services
import qs.daemons

pragma ComponentBehavior: Bound

// Quickshell port of waybar/config.niri.jsonc + waybar/style.css.
//   left : niri/workspaces, niri/window
//   right: mpd, |, idle_inhibitor, |, pulseaudio, |, power-profiles-daemon, |,
//          cpu, |, memory, |, temperature, |, battery, clock, tray
PanelWindow {
  id: bar

  required property var modelData
  required property string output
  readonly property var panelWindow: bar

  screen: modelData
  anchors.top: true
  anchors.left: true
  anchors.right: true
  implicitHeight: 30
  // window#waybar { background: rgba(0,0,0,1); border-bottom: 3px solid rgba(100,114,125,0.5) }
  color: "black"

  Item {
    id: content
    anchors.fill: parent
    anchors.bottomMargin: 3

    Row {
      id: leftRow
      anchors.left: parent.left
      anchors.leftMargin: 4
      anchors.right: rightRow.left
      anchors.rightMargin: 4
      anchors.verticalCenter: parent.verticalCenter
      spacing: 4
      clip: true

      ModuleWorkspaces {
        id: workspacesModule
        niri: Niri
        output: bar.output
      }
      ModuleWindow {
        niri: Niri
        // Truncate the focused title rather than colliding with the right side.
        maxTextWidth: Math.max(0, leftRow.width - workspacesModule.width - 4)
      }
    }

    Row {
      id: rightRow
      anchors.right: parent.right
      anchors.rightMargin: 4
      anchors.verticalCenter: parent.verticalCenter
      spacing: 4

      ModuleMpd {}
      BarSeparator {}
      ModuleIdleInhibitor {}
      BarSeparator {}
      ModulePulseAudio {}
      BarSeparator {}
      ModulePowerProfiles {}
      BarSeparator {}
      ModuleCpu {}
      BarSeparator {}
      ModuleMemory {}
      BarSeparator {}
      ModuleTemperature {}
      BarSeparator {}
      ModuleBattery {}
      ModuleClock {}
      ModuleTray {}
    }
  }

  IdleBinding {
    window: bar.panelWindow
    enabled: Idle.isActive
  }

  // window#waybar border-bottom: 3px solid rgba(100,114,125,0.5)
  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: 3
    color: Qt.rgba(100 / 255, 114 / 255, 125 / 255, 0.5)
  }
}
