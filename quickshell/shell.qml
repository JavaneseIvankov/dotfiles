import Quickshell
import qs.modules
import qs.modules.leader
import qs.modules.notifications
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

  Popups {
    sidebar: sidePanel.model
  }

  Notice {
    centerBusy: leaderMenu.opened
  }

  // After the tools its buttons open.
  Variants {
    model: BarState.shown ? Quickshell.screens : []

    ScreenState {
      leader: leaderMenu
      sidebar: sidePanel.model
    }
  }

  ShellIpc {}
  BarIpc {}
  NotificationsIpc {}
  LeaderIpc { menu: leaderMenu }
  SidebarIpc { sidebar: sidePanel }
}
