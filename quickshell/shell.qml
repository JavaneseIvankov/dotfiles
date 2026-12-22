import Quickshell
import qs.modules
import qs.modules.leader
import qs.modules.sidebar
import qs.services
import qs.daemons

ShellRoot {
  Variants {
    model: ShellState.barScreens

    ScreenState {}
  }

  LeaderMenu {
    id: leaderMenu
  }

  Sidebar {
    id: sidebar
  }

  Notice {
    centerBusy: leaderMenu.opened
  }

  ShellIpc {}
  LeaderIpc { menu: leaderMenu }
  SidebarIpc { sidebar: sidebar }
}
