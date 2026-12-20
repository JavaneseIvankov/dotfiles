pragma Singleton

import Quickshell
import qs.services

Singleton {
  readonly property var screens: Screens.screens

  function isExcluded(screen) {
    return screens.indexOf(screen) < 0;
  }
}
