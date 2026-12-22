import Quickshell
import qs.modules
import qs.modules.leader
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
  LeaderIpc { menu: leaderMenu }
  SidebarIpc { sidebar: sidePanel }
}
