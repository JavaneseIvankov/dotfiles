import QtQuick
import Quickshell
import qs.components
import qs.modules
import qs.modules.calendar
import qs.modules.focus
import qs.modules.leader
import qs.modules.notifications
import qs.modules.password
import qs.modules.picker
import qs.modules.sidebar
import qs.services
import qs.daemons

ShellRoot {
  Binding {
    target: Tokens
    property: "reducedMotion"
    value: Quickshell.env("SHELL_REDUCED_MOTION") === "1"
  }

  Binding {
    target: Tokens
    property: "theme"
    value: Themes.theme.values
  }

  LeaderMenu {
    id: leaderMenu
  }

  Sidebar {
    id: sidePanel
  }

  Picker {
    id: pickMenu
    leader: leaderMenu
    sidebar: sidePanel.model
  }

  Calendar {
    id: monthView
  }

  Password {
    id: passwordWindow
    leader: leaderMenu
  }

  Popups {
    sidebar: sidePanel.model
  }

  Binding {
    target: AiSessions
    property: "busy"
    value: leaderMenu.opened || MenuRequests.current !== null
  }

  Notice {}

  FocusNotice {}

  // After the tools its buttons open.
  Variants {
    model: BarState.shown ? Quickshell.screens : []

    ScreenState {
      leader: leaderMenu
      picker: pickMenu
      sidebar: sidePanel.model
    }
  }

  KeepAwake {}
  BatteryWarning {}

  ShellIpc {}
  ThemeIpc {}
  FocusIpc {}
  BarIpc {}
  NotificationsIpc {}
  LeaderIpc { menu: leaderMenu }
  SidebarIpc { sidebar: sidePanel }
  PasswordIpc { password: passwordWindow }
  MenusIpc { picker: pickMenu; calendar: monthView }
}
