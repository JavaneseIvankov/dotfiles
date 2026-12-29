pragma Singleton

import Quickshell
import qs.utils as Utils

Singleton {
  SystemClock {
    id: clock
    precision: SystemClock.Minutes
    enabled: true
  }

  readonly property var date: clock.date

  // Never in the minute before the one the bar shows.
  function now() {
    return Utils.Format.struck(date.getTime(), Date.now());
  }
}
