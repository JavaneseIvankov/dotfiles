pragma Singleton

import Quickshell
import qs.services

Singleton {
  readonly property var screens: Screens.screens
  // The new bar is not ready to replace Waybar, so it only shows when asked for.
  readonly property var barScreens: Quickshell.env("SHELL_BAR") === "1" ? screens : []

  function isExcluded(screen) {
    return screens.indexOf(screen) < 0;
  }
}
