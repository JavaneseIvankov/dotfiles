import Quickshell
import qs.modules
import qs.modules.leader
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

  ShellIpc {}
  LeaderIpc { menu: leaderMenu }
}
