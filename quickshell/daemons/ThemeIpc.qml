import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

Scope {
  IpcHandler {
    target: "theme"

    function reload() { Themes.reload(); }
    // Which file, and everything that is wrong with it.
    function state(): string {
      const colours = {};
      Utils.Theme.HUES.concat(Utils.Theme.MEANINGS).forEach((name) => colours[name] = Tokens[name].toString());
      return JSON.stringify({ file: Themes.file, problems: Themes.theme.problems.concat(Utils.Theme.hardToRead(colours)) });
    }
  }
}
