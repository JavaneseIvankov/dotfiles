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
  // An action: { key, label, run(row) }, where the key is one of Config.keys, and maybe
  // `stay` (the list remains) or `type(row)`, new text instead of something to do;
  // `says(row)`, what is typed after it, without the prefix; `step(row)`, something to change
  // or to answer first: { label, text, question }, and what the mode needs; `off` when it
  // cannot be done now, `unsaid` when no button should tell about it.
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
    property bool reads: false // it understands words in the text: `marks` which, `reading` how
    property string help: "" // what those can be, while there is no text
    property var day: null // what was done today: { log, at }
    property var step: null // the step that is open; Esc and every action in it go back to the list
    function reading(query) { return []; }
    function marks(query) { return []; }
    function opened() {}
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
        { key: Config.keys.bring, label: "bring here", run: (row) => Niri.bringWindow(row.window) },
        { key: Config.keys.remove, label: "close it", stay: true, run: (row) => Niri.closeWindow(row.window) }];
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
    more: [{ key: Config.keys.change, label: "rename", code: 11 }]
    // The switcher marks them; its windows have a mode of their own.
    function rows() {
      return (MenuRequests.borrowed?.items ?? []).map((item, i) => ({ id: `.b:${i}`, index: i, label: item[0].replace(/^\[\.t\]\s*/, ""), icon: item[1] || "", tab: item[0].startsWith("[.t]") }))
        .filter((row) => row.tab);
    }
  }

  // What you do now, and what you could do. Also a panel of its own (Super+T). What a line
  // means is in utils/Compose.js, what is listed for it in utils/Focus.js.
  readonly property Mode focus: Mode {
    key: ".t"
    name: "Now"
    about: "The one thing you do, and your tasks"
    hint: step ? "what is it called?" : Focus.now ? "another task, or + for more time" : "what are you doing?"
    empty: Focus.status === "ok" ? "No tasks. Type what you want to do" : Focus.status === "starting" ? "Looking for tasks…" : "The tasks cannot be read. Type what you want to do"
    keepOrder: true
    asks: true
    reads: true
    help: step ? "" : "50m   due fri 14:00   start tomorrow   +project   !   / to filter   > to the inbox"
    // Between two things: what is next, and what has waited meanwhile.
    readonly property bool between: Focus.now === null
    readonly property var log: Focus.log.filter((one) => !one.void)
    day: between && log.length && !step ? { log: log, at: Focus.at, length: Focus.length } : null
    property string unfolded: ""
    property real changed: 0 // when something was finished: Enter twice must not begin the next

    function opened() {
      unfolded = "";
      step = null;
      Focus.refresh();
    }

    function rows(filter, query) {
      if (step?.stretch) return Utils.Focus.mendRows(step.stretch, query, Focus.state, Focus.at);
      if (step) return step.found ? Utils.Focus.resetRows(step.found, Focus.settings.time) : Utils.Focus.editRows(step.task, step.text, query, Focus.state, Focus.at);
      const all = Utils.Focus.rows(Focus.state, query, Focus.at);
      if (!between || query.trim()) return all;
      const others = AiSessions.sessions.filter((s) => s.state === "needs" || Utils.Sessions.isNew(s))
        .map((s) => ({ id: `ai:${s.id}`, kind: "session", label: s.name, note: s.state === "needs" ? "needs you" : "finished", mark: s.state, fresh: true }))
        .concat(Notifications.latest.map((row) => ({ id: `notice:${row.id}`, kind: "notice", key: row.id, icon: row.item.icon || " ", letter: row.app[0], label: row.item.summary,
          note: row.count > 1 ? `${row.app} ${row.count}` : row.app })));
      return fold("next", all, unfolded === "next" ? all.length : 4, "Next", (left) => `${left} more`)
        .concat(fold("waited", others, unfolded === "waited" ? 6 : 0, "Waited for you",
          () => others.slice(0, 3).map((row) => row.kind === "notice" ? row.note : row.label).join(", ") + (others.length > 3 ? ` and ${others.length - 3} more` : "")));
    }

    // The first few, and one row for the others that shows them.
    function fold(id, all, most, section, others) {
      const shown = all.slice(0, most), left = all.length - shown.length;
      if (left) shown.push({ id: `fold:${id}`, kind: "fold", fold: id, label: others(left), note: "\u203a" });
      return shown.map((row, i) => i ? row : Object.assign({}, row, { section: section }));
    }

    function search(query) { return step ? step.found ? query : "" : Utils.Focus.wanted(query, Focus.state, Focus.at); }
    function reading(query) { return step?.stretch ? [] : !step ? Utils.Focus.reading(query, Focus.state, Focus.at) : step.found ? [] : Utils.Focus.editReading(step.task, step.text, query, Focus.state, Focus.at); }
    function marks(query) { return step?.stretch ? Utils.Focus.stretchMarks(step.stretch, query, Focus.at) : !step ? Utils.Focus.meaning(query, Focus.state, Focus.at).marks : step.found ? [] : Utils.Focus.changed(query, Focus.state, Focus.at).marks; }

    // The task as a line that can be changed.
    function editing(row) {
      const task = Utils.Focus.editable(row.task, Focus.state);
      return { label: "Edit", task: task, text: Utils.Focus.lineOf(task, Focus.state, Focus.at) };
    }

    // A stretch of the day, the same way.
    function mending(entry) {
      return { label: "Edit", stretch: entry, text: Utils.Focus.stretchLine(entry) };
    }

    function doubting(found) {
      return { label: `Reset \u201c${found.name}\u201d?`, question: true, found: found };
    }

    // Something changed: Enter twice must not begin what is there now.
    function settle(run) {
      run();
      changed = Date.now();
    }

    // What Enter does with a row of this kind.
    function enter(row) {
      const act = (label, run, more) => Object.assign({ key: "enter", label: label, run: run }, more);
      switch (row?.kind) {
      case "now": return act("pause", () => Focus.pause("", 0));
      case "paused": return act("go on", (one) => Focus.resume(one.task, one.it));
      case "task": return act("start", (one) => Focus.start(one.label, one.task, one.it));
      case "new": return act("start", (one) => Focus.start(one.label, null, one.it));
      case "add": return act("add to the vault", (one) => Focus.add(one.label, one.it));
      case "move": return act("move", (one) => Focus.move(one.task, one.it));
      case "more": return act("go on", (one) => Focus.extend(one.it.minutes));
      case "earlier": return act("move the start", (one) => Focus.sooner(one.it));
      case "limit": return act("set the limit", (one) => Focus.limit(one.it.minutes));
      case "break": return act(row.it.minutes ? "take a break" : "pause", (one) => Focus.pause(one.it.line, one.it.minutes, ended(one)));
      case "done": return act("done", (one) => finish(one), { stay: true, says: () => "" });
      case "drop": return act("cancel it", (one) => Focus.drop(one.label, one.task.id, ended(one)));
      case "record": return act("add the time", (one) => Focus.record(one.label, one.task, one.it, one.parts), { off: !row.parts.length });
      case "stretch": return row.entry.void ? act("put it back", (one) => putBack(one.entry), { stay: true, says: () => "log", off: !isFree(row.entry) })
        : act("edit", null, { step: (one) => mending(one.entry) });
      case "mend": return act("save", (one) => settle(() => Focus.mend(step.stretch, one.next)), { off: !row.next });
      case "quiet": return act("fine", (one) => Focus.hush(one.it.minutes));
      case "set": return act("set", (one) => Focus.set(one.it.name, one.it.value));
      case "park": return act("park", (one) => Focus.park(one.label));
      case "reset": return act("reset\u2026", null, { step: (one) => doubting(one.found) });
      case "yes": return act("reset", (one) => settle(() => Focus.reset(one.found)));
      case "no": return act("keep it", () => settle(() => {}));
      case "save": return act("save", (one) => settle(() => Focus.edit(step.task, one.found)), { off: !row.found.it.title });
      case "project":
      case "setting": return act("choose", () => {}, { stay: true, says: (one) => one.type });
      case "fold": return act("show", (one) => unfolded = one.fold, { stay: true });
      case "session": return act("go there", (one) => AiSessions.jump(one.id.slice(3)));
      case "notice": return act("open", (one) => Notifications.activate(one.key));
      }
      return null;
    }

    // When it was over, if that was said: "done -20m".
    function ended(row) {
      return row.it?.ended && Focus.now ? Math.max(Focus.now.began, Date.now() - row.it.ended * 60000) : 0;
    }

    function isFree(entry) {
      const parts = Utils.Focus.free(entry, Focus.state, Focus.at);
      return parts.length === 1 && parts[0].since === entry.since && parts[0].until === entry.until;
    }

    function putBack(entry) {
      Focus.mend(entry, { name: entry.name, id: entry.id, since: entry.since, until: entry.until });
    }

    function finish(row) {
      Focus.finish(row.label, row.task.id, ended(row));
      changed = Date.now();
    }

    function actions(row, query) {
      const first = enter(row), out = first ? [first] : [];
      if (step) return out;
      // The short answers to "Doing what?": Enter for the guess, and this one.
      const asked = !query.trim() && Utils.Focus.isAsked(Focus.state, Focus.at);
      const no = { key: Config.keys.no, label: "not working", always: true, run: () => Focus.hush(60) };
      if (first && ["now", "task", "paused"].includes(row.kind)) {
        const begin = first.run;
        first.run = (one) => {
          first.stay = Date.now() - changed < 500;
          if (!first.stay) begin(one);
        };
      }
      if (row?.kind === "stretch") return row.entry.void ? out : out.concat([
        { key: Config.keys.change, label: "", unsaid: true, step: (one) => mending(one.entry) },
        { key: Config.keys.remove, label: "remove", stay: true, says: () => "log", run: (one) => Focus.mend(one.entry, null) }]);
      if (row?.kind === "notice") return out.concat([{ key: Config.keys.remove, label: "close", stay: true, run: (one) => Notifications.dismiss(one.key) }]);
      if (row?.task && !["done", "drop", "move", "record"].includes(row.kind)) {
        const found = Utils.Focus.resetting(row.task, Focus.state, Focus.at);
        out.push({ key: Config.keys.done, label: "done", stay: true, says: () => /^\s*\//.test(query) ? query : "", run: (one) => finish(one) });
        if (row.task.path) out.push({ key: Config.keys.note, label: "open note", run: (one) => Focus.open(one.task.path) });
        if (asked) out.push(no);
        if (Utils.Focus.editable(row.task, Focus.state)) out.push({ key: Config.keys.change, label: "edit", unsaid: asked, step: (one) => editing(one) });
        if (found) out.push({ key: Config.keys.reset, label: "reset", unsaid: asked, step: () => doubting(found) });
        out.push({ key: Config.keys.remove, label: "cancel it", stay: true, run: (one) => Focus.drop(one.label, one.task.id) });
      }
      if (asked && !out.includes(no)) out.push(no);
      if (asked) return out;
      // Only for a name. The button is for something new: next to all that can be done with a
      // task there is no room for it.
      const it = Utils.Focus.meaning(query, Focus.state, Focus.at), off = it.kind !== "task" || !it.title || !!it.choices;
      if (!row || ["now", "task", "paused", "new", "add"].includes(row.kind)) out.push({ key: "ctrl+s", label: "only add", always: !off, off: off, unsaid: row?.kind === "add" || !!row?.task, run: () => Focus.add(it.title, it) });
      return out;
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
        { key: Config.keys.files, label: "files", run: (row) => Commands.launch(["yazi"], row.path, true) },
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

  FileView {
    id: choice
    path: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell/picker-modes`
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
  }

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

  function reload() {
    choice.reload();
  }
}
