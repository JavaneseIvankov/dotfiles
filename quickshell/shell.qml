import Quickshell
import qs.modules
import qs.modules.leader
import qs.modules.notifications
import qs.modules.picker
import qs.modules.sidebar
import qs.services
import qs.daemons

ShellRoot {
  LeaderMenu {
    id: leaderMenu
  }

  Sidebar {
    id: sidePanel
  }

  Picker {
    id: pickMenu
    leader: leaderMenu
  }

  Popups {
    sidebar: sidePanel.model
  }

  Notice {
    centerBusy: leaderMenu.opened || pickMenu.opened
  }

  // After the tools its buttons open.
  Variants {
    model: BarState.shown ? Quickshell.screens : []

    ScreenState {
      leader: leaderMenu
      picker: pickMenu
      sidebar: sidePanel.model
    }
  }

  ShellIpc {}
  BarIpc {}
  NotificationsIpc {}
  LeaderIpc { menu: leaderMenu }
  SidebarIpc { sidebar: sidePanel }
  MenusIpc { picker: pickMenu }
}
