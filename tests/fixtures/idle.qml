import QtQuick
import Quickshell
import Quickshell.Wayland

// Says whether the compositor thinks nobody is there, as a screen locker would ask.
ShellRoot {
  IdleMonitor {
    timeout: 1
    onIsIdleChanged: console.warn(`idle: ${isIdle}`)
    Component.onCompleted: console.warn(`idle: ${isIdle}`)
  }
}
