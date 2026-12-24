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
  readonly property var all: style === "off" ? [] : [list, everything, agents, windows, tabs, clipboard, commands, system, folders, focus, processes, calculator]
  readonly property string menus: Quickshell.env("SHELL_MENUS") || `${Quickshell.env("HOME")}/scripts/menus.sh`

  // One thing to search. `rows` is only asked while the mode is in use, and again when
  // what it reads changes. A row: { id, label } and maybe icon, mark, note, others
  // (also searched), count (more is higher), preview, danger (needs Enter twice), typed
  // (it is the text itself, so nothing in it was found).
  // An action: { key, label, run(row) } and maybe `stay` (the list remains) or
  // `type(row)`, new text instead of something to do; `off` when it cannot be done now.
  component Mode: QtObject {
    property string key
    property string name
    property string about // for the list of modes
    property string hint // what to type, once in it
    property string empty: "Nothing here"
    property var filters: ({}) // one more character after the prefix: { "!": "waiting" }
    property bool keepOrder: false
    property bool asks: false // its rows depend on what is typed
    property int most: 0 // of each group, where rows have one
    property string borrows: "" // this menu of fuzzel-utils
    function rows(filter, query) { return []; }
    function search(query) { return query; }
    function actions(row, query) { return []; }
  }

  // The mode with this key is in use, or none is. Lists from elsewhere are fetched now.
  function enter(key) {
    MenuRequests.giveBack();
    const mode = Utils.Modes.find(all, key);
    if (mode?.borrows) MenuRequests.borrow(mode.borrows);
    if (mode === folders) visited.running = true;
    if (mode === focus) Focus.refresh();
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
        { key: "alt+1", label: "copy name", run: (row) => root.copy(row.label) }];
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
        { key: "alt+1", label: "bring here", run: (row) => Niri.bringWindow(row.window) },
        { key: "alt+2", label: "close it", stay: true, run: (row) => Niri.closeWindow(row.window) }];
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
    more: [{ key: "alt+1", label: "delete", code: 10 }]
  }

  readonly property Mode tabs: Borrowed {
    key: ".b"
    name: "Tabs"
    about: "Of the browser"
    hint: "title or site"
    borrows: "switch"
    verb: "go there"
    more: [{ key: "alt+2", label: "rename", code: 11 }]
    // The switcher marks them; its windows have a mode of their own.
    function rows() {
      return (MenuRequests.borrowed?.items ?? []).map((item, i) => ({ id: `.b:${i}`, index: i, label: item[0].replace(/^\[\.t\]\s*/, ""), icon: item[1] || "", tab: item[0].startsWith("[.t]") }))
        .filter((row) => row.tab);
    }
  }

  // What you do now, and what you could do. Also a panel of its own (Super+T).
  readonly property Mode focus: Mode {
    key: ".t"
    name: "Now"
    about: "The one thing you do, and your tasks"
    hint: Focus.now ? "a task, or anything else" : "what is next?"
    empty: Focus.status === "ok" ? "No tasks. Type what you want to do" : Focus.status === "starting" ? "Looking for tasks…" : "The tasks cannot be read. Type what you want to do"
    keepOrder: true
    asks: true
    // Between two things: what is next, and what has waited meanwhile.
    readonly property bool between: Focus.now === null
    function rows(filter, query) {
      const all = Utils.Focus.rows(Focus.now, Focus.tasks, query, Focus.at);
      if (!between || query) return all;
      const others = AiSessions.sessions.filter((s) => s.state === "needs" || Utils.Sessions.isNew(s))
        .map((s) => ({ id: `ai:${s.id}`, kind: "session", label: s.name, note: s.state === "needs" ? "needs you" : "finished", mark: s.state, fresh: true }))
        .concat(Notifications.latest.map((row) => ({ id: `notice:${row.id}`, kind: "notice", key: row.id, icon: row.item.icon || " ", letter: row.app[0], label: row.item.summary,
          note: row.count > 1 ? `${row.app} ${row.count}` : row.app })));
      const next = all.slice(0, 4), waited = others.slice(0, 4);
      if (next.length) next[0].section = all.length > 4 ? `Next, ${all.length - 4} more when you type` : "Next";
      if (waited.length) waited[0].section = others.length > 4 ? `Waited for you, ${others.length - 4} more in Waiting (Super+A)` : "Waited for you";
      return next.concat(waited);
    }
    function search(query) { return Utils.Focus.parse(query).name; }
    function actions(row, query) {
      if (row?.kind === "session") return [{ key: "enter", label: "go there", run: (chosen) => AiSessions.jump(chosen.id.slice(3)) }];
      if (row?.kind === "notice") return [{ key: "enter", label: "open", run: (chosen) => Notifications.activate(chosen.key) }, { key: "alt+1", label: "close", stay: true, run: (chosen) => Notifications.dismiss(chosen.key) }];
      const note = { key: "alt+2", label: "open note", run: (chosen) => Focus.open(chosen.task.path) };
      if (row?.kind === "now") {
        // "25m" and Enter is about the time: it must not finish anything.
        return [row.minutes ? { key: "enter", label: "set limit", run: (chosen) => Focus.limit(chosen.minutes) }
          : { key: "enter", label: "done", stay: true, run: (chosen) => Focus.finish(chosen.label, chosen.task.id) }]
          .concat(row.task.path ? [note] : [], [{ key: "alt+3", label: "stop, not done", run: () => Focus.stop() }]);
      }
      return [{ key: "enter", label: "start", run: (chosen) => Focus.start(chosen.label, chosen.task, chosen.minutes) }]
        .concat(row?.kind === "task" ? [{ key: "alt+1", label: "done", stay: true, run: (chosen) => Focus.finish(chosen.label, chosen.task.id) }, note] : [],
          [{ key: "ctrl+s", label: "add to vault", always: query.trim() !== "", off: query.trim() === "", run: () => Focus.add(query.trim()) }]);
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
        { key: "alt+1", label: "files", run: (row) => Commands.launch(["yazi"], row.path, true) },
        { key: "alt+2", label: "copy path", run: (row) => root.copy(row.path) }];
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

  FileView {
    id: choice
    path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell/picker-modes`
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
  }

  // Names given with Super+W, Alt+2. fuzzel-utils writes them, this only reads.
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

  function reload() {
    choice.reload();
  }
}
