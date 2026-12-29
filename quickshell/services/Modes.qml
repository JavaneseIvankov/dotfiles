pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils as Utils

pragma ComponentBehavior: Bound

// What the app launcher can also search after a prefix: ".a" for AI sessions, ".w" for
// windows, "." alone for the list of them. An experiment, off until chosen:
//   scripts/menus.sh modes inline|chips|off
// The prefixes are listed in specs/keymaps.md, their rules are in utils/Modes.js.
Singleton {
  id: root

  // "inline": the prefix stays in the text. "chips": it becomes a label, and all modes
  // are listed below the text.
  readonly property string style: ["inline", "chips"].find((name) => name === choice.text().trim()) ?? "off"
  readonly property var all: style === "off" ? [] : [list, everything, agents, windows, tabs, clipboard, commands, system, folders, focus, park, processes, calculator]

  // The mode with this key is in use, or none is. Lists from elsewhere are fetched now.
  function enter(key) {
    MenuRequests.giveBack();
    const mode = Utils.Modes.find(all, key);
    if (mode?.borrows) MenuRequests.borrow(mode.borrows);
    if (mode === folders) visited.running = true;
    mode?.opened();
  }

  function copy(text) {
    Quickshell.execDetached(["wl-copy", "--", text]);
  }

  readonly property Mode list: Mode {
    key: "."
    name: "Modes"
    hint: "a letter, or search"
    function rows() {
      return root.all.filter((mode) => mode !== root.list).map((mode) => ({ id: mode.key, label: `${mode.key.padEnd(3)} ${mode.name}`, note: mode.about, others: [mode.about.toLowerCase()] }));
    }
    function actions() { return [{ key: "enter", label: "search it", type: (row) => row.id + (row.id[0] === "." ? " " : "") }]; }
  }

  readonly property Mode agents: Mode {
    key: ".a"
    name: "Agents"
    about: "AI sessions. .a! only those waiting"
    hint: "session, topic or question"
    empty: Utils.Sessions.emptyText(AiSessions.status)
    filters: ({ "!": "need you", ">": "working", "+": "finished" })
    keepOrder: true
    function rows(filter) { return Utils.Modes.agentRows(AiSessions.sessions, filter, (session) => Utils.Sessions.when(session, Time.date.getTime(), false)); }
    function actions() {
      return [{ key: "enter", label: "go there", run: (row) => AiSessions.jump(row.id) },
        { key: Config.keys.copy, label: "copy name", run: (row) => root.copy(row.label) }];
    }
  }

  readonly property Mode windows: Mode {
    key: ".w"
    name: "Windows"
    about: "Last used first, so Enter goes back"
    hint: "title, alias or app"
    function rows() {
      return Utils.Modes.windowRows(Niri.state.windows, Niri.state.workspaces, Utils.Modes.aliases(aliasFile.text(), "niri:" + Quickshell.env("NIRI_SOCKET")));
    }
    function actions() {
      return [{ key: "enter", label: "go there", run: (row) => Niri.focusWindow(row.window) },
        { key: Config.keys.move, label: "move here", run: (row) => Niri.bringWindow(row.window) },
        { key: Config.keys.remove, label: "close it", stay: true, once: true, run: (row) => Niri.closeWindow(row.window) }];
    }
  }

  // Its rows are a list of fuzzel-utils, which also does what is chosen.
  component Borrowed: Mode {
    id: borrowed
    property var more: [] // actions of the menu besides Enter: [{ key, label, code, typed }]
    property string verb: ""
    empty: MenuRequests.borrowState
    function rows() {
      return (MenuRequests.borrowed?.items ?? []).map((item, i) => ({ id: `${key}:${i}`, index: i, label: item[0], icon: item[1] || "" }));
    }
    function actions(row, query) {
      return [{ key: "enter", label: borrowed.verb, code: 0 }].concat(more).map((action) => Object.assign({
        always: !!action.typed && query !== "",
        run: (chosen) => MenuRequests.answerBorrowed(action.code, action.typed ? -1 : chosen.index, query)
      }, action));
    }
  }

  readonly property Mode clipboard: Borrowed {
    key: ".v"
    name: "Clipboard"
    about: "What was copied, also pictures"
    hint: "copied text"
    keepOrder: true
    borrows: "cliphist"
    verb: "copy again"
    more: [{ key: Config.keys.remove, label: "delete", code: 10 }]
  }

  readonly property Mode tabs: Borrowed {
    key: ".b"
    name: "Tabs"
    about: "Of the browser"
    hint: "title or site"
    borrows: "switch"
    verb: "go there"
    more: [{ key: Config.keys.edit, label: "rename", code: 11 }]
    // The switcher marks them; its windows have a mode of their own.
    function rows() {
      return (MenuRequests.borrowed?.items ?? []).map((item, i) => ({ id: `.b:${i}`, index: i, label: item[0].replace(/^\[\.t\]\s*/, ""), icon: item[1] || "", tab: item[0].startsWith("[.t]") }))
        .filter((row) => row.tab);
    }
  }

  readonly property Mode focus: FocusMode {}

  // Also the panel of Super+Shift+T. Enter after typing parks, whatever else is listed,
  // and without typing nothing is chosen, so Enter alone opens no note.
  readonly property Mode park: Mode {
    key: ".p"
    name: "Park"
    about: "A thought for later, and those kept"
    hint: "what is on your mind"
    empty: thoughts.running ? "Looking…" : "Nothing parked. Write the thought"
    asks: true
    keepOrder: true
    unpicked: true
    selectFirstOnEdit: true
    function opened() { thoughts.running = true; }
    function rows(filter, query) {
      const thought = query.trim();
      const kept = Utils.Modes.parkedRows(listed.text, thought, Qt.formatDate(Time.date, "yyyy-MM-dd"));
      return thought ? [{ id: "park", label: `Keep “${thought}” in the inbox`, thought: thought }].concat(kept) : kept;
    }
    function search() { return ""; }
    function actions(row) {
      if (!row) return [];
      return [row.thought ? { key: "enter", label: "keep for later", run: (chosen) => Focus.park(chosen.thought) }
        : { key: "enter", label: "open note", run: (chosen) => Focus.open(chosen.path) }];
    }
  }

  readonly property Mode processes: Borrowed {
    key: ".x"
    name: "Kill"
    about: "Processes. Asks first"
    hint: "process"
    borrows: "pkill"
    verb: "kill…"
  }

  readonly property Mode commands: Mode {
    key: ".e"
    name: "Commands"
    about: "All of Super+E, with their keys"
    hint: "what to do"
    function rows() {
      return Utils.Modes.commandRows(Config.leader.root, "super+e");
    }
    function actions() {
      return [{ key: "enter", label: "run", run: (row) => Commands.runWithout("shell-picker", row.command) }];
    }
  }

  readonly property Mode system: Mode {
    key: ".s"
    name: "System"
    about: "Sound, light, power. Also “volume 40”"
    hint: "a control, and a number to set it"
    asks: true
    function rows(filter, query) {
      const wanted = Utils.Modes.amount(query).number;
      return SystemControls.controls.concat(SystemControls.power).map((id) => {
        const row = SystemControls.row(id);
        const sets = wanted >= 0 && row.fraction >= 0;
        return { id: id, label: row.label, note: sets ? `${row.value} → ${wanted}%` : row.value, others: [id], sets: sets ? wanted : -1, verb: sets ? "set" : row.action ? row.verb : "" };
      });
    }
    function search(query) { return Utils.Modes.amount(query).words; }
    function actions(row) {
      if (!row?.verb) return [];
      return [{ key: "enter", label: row.verb, stay: true, run: (chosen) => chosen.sets >= 0 ? SystemControls.set(chosen.id, chosen.sets) : SystemControls.activate(chosen.id) }];
    }
  }

  readonly property Mode folders: Mode {
    key: ".f"
    name: "Folders"
    about: "Those you go to most (zoxide)"
    hint: "part of the path"
    empty: visited.running ? "Looking…" : "zoxide knows no folders"
    function rows() { return Utils.Modes.folderRows(found.text, Quickshell.env("HOME")); }
    function actions() {
      const terminal = Config.command("$TERMINAL").split(" ");
      return [{ key: "enter", label: "terminal", run: (row) => Commands.launch(terminal, row.path, false) },
        { key: Config.keys.go, label: "go to files", run: (row) => Commands.launch(["yazi"], row.path, true) },
        { key: Config.keys.copy, label: "copy path", run: (row) => root.copy(row.path) }];
    }
  }

  readonly property Mode calculator: Mode {
    key: "="
    name: "Calculate"
    about: "=80+10%  Enter copies"
    hint: "12*(3+4)"
    empty: "Not a sum yet"
    asks: true
    function rows(filter, query) {
      const result = Utils.Modes.calculate(query);
      return result === null ? [] : [{ id: "result", label: result }];
    }
    function search() { return ""; }
    function actions() { return [{ key: "enter", label: "copy", run: (row) => root.copy(row.label) }]; }
  }

  // Everything that is known without waiting, a few of each.
  readonly property Mode everything: Mode {
    key: ".."
    name: "Everything"
    about: "Sessions, windows, apps and commands"
    hint: "anything"
    most: 4
    function rows() {
      const from = (mode, all) => all.filter((row) => !row.danger).map((row) => Object.assign({}, row, { count: 0, from: mode, group: mode.name }));
      const apps = Apps.rows.slice().sort((a, b) => b.count - a.count);
      return [].concat(from(root.agents, root.agents.rows("")), from(root.windows, root.windows.rows()), from(root.apps, apps), from(root.commands, root.commands.rows()));
    }
    function actions(row, query) { return row ? row.from.actions(row, query) : []; }
  }

  readonly property Mode apps: Mode {
    name: "Apps"
    function actions() { return [{ key: "enter", label: "open", run: (row) => Apps.launch(row.id) }]; }
  }

  StateFile { id: choice; name: "picker-modes" }

  // Names given in the list of Super+W. fuzzel-utils writes them, this only reads.
  FileView {
    id: aliasFile
    path: root.style === "off" ? "" : `${Quickshell.env("HOME")}/.cache/window-aliases`
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
  }

  Process {
    id: visited
    command: ["zoxide", "query", "-ls"]
    stdout: StdioCollector { id: found }
  }

  Process {
    id: thoughts
    command: [Focus.control, "parked"]
    stdout: StdioCollector { id: listed }
  }

  function reload() {
    choice.reload();
  }
}
