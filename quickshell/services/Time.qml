pragma Singleton

import Quickshell

Singleton {
  SystemClock {
    id: clock
    precision: SystemClock.Minutes
    enabled: true
  }

  readonly property var date: clock.date
}
