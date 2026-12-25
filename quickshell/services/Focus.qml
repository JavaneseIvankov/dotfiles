pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.utils as Utils

// The one thing you do now, what is paused, and the tasks of the vault. It is kept in files,
// so that it is still there when the shell starts again. Tasks are read and written by
// scripts/tasks.sh; the rules are in utils/Focus.js, what can be typed in utils/Compose.js.
Singleton {
  id: root

  // Tests replace the program behind it.
  readonly property string control: Quickshell.env("SHELL_TASKS") || `${Quickshell.env("HOME")}/scripts/tasks.sh`

  // { name, id and path (of a task), since, began, minutes (0: no limit), vault (it is being
  // added there, and gets its id when that is done) }
  property var now: null
  property var paused: [] // { name, id, path, spent, minutes, line, at }, the newest first
  property var closed: [] // { name, id, how: "done" or "cancelled", at }, for when that was a mistake
  property var rest: null // a break of so long: { since, minutes }
  property real quiet: 0 // no questions until then
  property var settings: Utils.Focus.DEFAULTS
  readonly property real at: Time.date.getTime()
  readonly property int elapsed: now ? Utils.Focus.elapsed(now, at) : 0
  readonly property string spent: now ? Utils.Focus.spent(now, at, settings.time) : ""
  readonly property bool over: now !== null && Utils.Focus.isOver(now, at)

  property var log: [] // of today: { name, since, until, done, void (it was reset) }
  readonly property var last: log[log.length - 1] ?? null
  // How long nothing has been chosen; -1 when that is no pause (any more), such as after a night.
  readonly property int between: !now && last ? Utils.Focus.pause(last.until, at) : -1

  // A time as it is wanted: "42m" or "0:42".
  function length(minutes) {
    return Utils.Focus.length(minutes, settings.time);
  }

  property string front: "" // the title of the window in use, looked at now and then
  // For the rules.
  readonly property var state: ({ now: now, paused: paused, closed: closed, log: log, rest: rest, quiet: quiet, settings: settings, tasks: tasks, projects: projects,
    last: last, present: Presence.away ? 0 : Presence.since, front: front })

  // Until when the time is known to be right: the laptop may have slept since.
  property real seen: Date.now()

  function note(done, until) {
    if (!now) return;
    const from = Math.max(now.began, last?.until ?? 0);
    if (until > from) log = log.concat([{ name: now.name, since: from, until: until, done: done }]);
    book.setText(JSON.stringify(log) + "\n");
  }

  function keep(next) {
    now = next;
    file.setText(next ? JSON.stringify(next) + "\n" : "");
    if (next) pulse.setText(`${Date.now()}\n`);
  }

  function keepRest() {
    aside.setText(JSON.stringify({ paused: paused, closed: closed, rest: rest, quiet: quiet, settings: settings }) + "\n");
  }

  // `it` is what was read from the line, if anything was typed.
  function start(name, task, it) {
    const t = Date.now(), next = Utils.Focus.begin(name, task, it || {}, state, t);
    if (now) pause("", 0, t);
    if (it && !task && Utils.Focus.isForVault(it)) {
      next.vault = true;
      add(name, it);
    }
    paused = paused.filter((one) => !Utils.Focus.same(one, next));
    rest = null;
    quiet = 0;
    keep(next);
    keepRest();
  }

  // Its time stays, and so does a line about how to go on. `minutes`: how long the break is.
  function pause(line, minutes, at) {
    const t = at || Date.now();
    if (now) {
      note(false, t);
      paused = Utils.Focus.pausing(now, line, paused, t);
      keep(null);
    }
    rest = minutes ? { since: t, minutes: minutes } : null;
    keepRest();
  }

  function resume(one, it) {
    const next = Utils.Focus.goOn(one, it, state, Date.now());
    if (now) pause("", 0);
    paused = paused.filter((other) => !Utils.Focus.same(other, one));
    rest = null;
    quiet = 0;
    keep(next);
    keepRest();
  }

  // Out of the way, whether it is what runs, paused or only a task.
  function leave(name, id, done) {
    const one = { name: name, id: id || "" };
    if (now && Utils.Focus.same(now, one)) {
      note(done, Date.now());
      keep(null);
    }
    paused = paused.filter((other) => !Utils.Focus.same(other, one));
    // One that comes back is only done for this time.
    if (!done || !listed.find((task) => task.id === id)?.every) closed = Utils.Focus.closing(one, done ? "done" : "cancelled", closed, Date.now());
    keepRest();
    if (!id) return;
    gone = gone.concat([id]);
    ask([done ? "done" : "drop", id, name]);
  }

  function finish(name, id) {
    leave(name, id, true);
  }

  // It will not be done after all.
  function drop(name, id) {
    leave(name, id, false);
  }

  // As if it had never begun. `found` is what utils/Focus.js says that changes.
  function reset(found) {
    const one = { name: found.name, id: found.id };
    if (found.running) {
      note(false, Date.now()); // the time has passed, but not for this
      keep(null);
      rest = null;
    }
    log = log.map((entry) => entry.name === one.name ? Object.assign({}, entry, { void: true }) : entry);
    book.setText(JSON.stringify(log) + "\n");
    paused = paused.filter((other) => !Utils.Focus.same(other, one));
    // Nothing else knows what is not in the vault.
    if (!one.id) {
      paused = Utils.Focus.pausing({ name: one.name, id: "", path: "", since: Date.now(), minutes: found.limit }, "", paused, Date.now());
      closed = closed.filter((other) => !Utils.Focus.same(other, one));
    }
    gone = gone.filter((id) => id !== one.id);
    keepRest();
    if (one.id && found.status) ask(["reset", one.id, one.name]);
  }

  // `found` is what utils/Focus.js made of the changed line.
  function edit(task, found) {
    const old = { id: task.id, name: task.title }, name = found.task.title, vault = !task.id && Utils.Focus.isForVault(found.it);
    const more = Object.assign({ name: name }, found.task.minutes !== task.minutes ? { minutes: found.task.minutes } : {}, vault ? { vault: true } : {});
    const renew = (one) => Utils.Focus.same(one, old) ? Object.assign({}, one, more) : one;
    if (now) keep(renew(now));
    paused = paused.map(renew);
    keepRest();
    if (name !== old.name) {
      log = log.map((entry) => entry.name === old.name ? Object.assign({}, entry, { name: name }) : entry);
      book.setText(JSON.stringify(log) + "\n");
    }
    if (vault) add(name, found.it);
    else if (task.id && found.flags.length) {
      edited = Object.assign({}, edited, { [task.id]: found.task });
      ask(["edit", task.id, old.name].concat(found.flags));
    }
  }

  function extend(minutes) {
    if (now) keep(Utils.Focus.extended(now, minutes, Date.now()));
  }

  // This long from now on.
  function limit(minutes) {
    keep(Object.assign({}, now, { minutes: Utils.Focus.elapsed(now, Date.now()) + minutes }));
  }

  function hush(minutes) {
    quiet = Date.now() + minutes * 60000;
    rest = null;
    keepRest();
  }

  function set(name, value) {
    settings = Object.assign({}, settings, { [name]: value });
    keepRest();
  }

  function add(title, it) {
    ask(["add", title].concat(it ? Utils.Focus.details(it, Date.now()) : []));
  }

  function move(task, it) {
    ask(["edit", task.id, task.title].concat(Utils.Focus.moving(task, it, Date.now())));
  }

  function park(text) {
    Quickshell.execDetached([control, "park", text]);
  }

  function open(path) {
    Commands.launch([control, "open", path], "", false);
  }

  // ------------------------------------------------------------------ the small card

  // What the card below the bar says for a minute, or null: utils/Focus.js.
  property var card: null
  property var told: ({ moment: "", at: 0 })

  // The same moment is only said once. During a call, or while something else is open, it
  // waits until that is over.
  function consider() {
    const t = Date.now(), found = Presence.away ? null : Utils.Focus.due(state, t), open = MenuRequests.current;
    const moment = found ? `${found.kind} ${found.moment}` : "";
    if (found && open?.name === "focus") told = { moment: moment, at: 0 }; // it is all in there
    else if (found && told.moment !== moment && !open && !Audio.micUsed) told = { moment: moment, at: t };
    if (!found || told.moment !== moment || open || Audio.micUsed || t - told.at >= 55000) {
      card = null;
      return;
    }
    if (found.kind === "ask") look();
    card = Utils.Focus.card(found.kind, state, t);
  }

  function act(name) {
    told = { moment: told.moment, at: 0 };
    card = null;
    if (name === "more") extend(10);
    else if (name === "break") pause("", 0);
    else if (name === "resume") resume(paused[0], null);
    else if (name === "rest") {
      rest = { since: rest.since, minutes: Utils.Focus.elapsed(rest, Date.now()) + 5 };
      keepRest();
    } else if (name === "quiet") hush(60);
    else if (name === "guess") {
      const one = Utils.Focus.guess(state);
      if (one.spent === undefined) start(one.title, one, null);
      else resume(one, null);
    } else if (name === "open") MenuRequests.toggle("focus");
  }

  function look() {
    const here = Niri.state.workspaces.find((one) => one.is_focused);
    front = Niri.state.windows.find((one) => one.id === here?.active_window_id)?.title ?? "";
  }

  // Each minute. When more than that has passed the laptop slept, or the clock was wrong:
  // that was no work.
  function tick() {
    const t = Date.now(), passed = t - seen, before = seen;
    seen = t;
    if (passed > 180000) {
      if (now) pause("", 0, before);
      Presence.reset();
    } else if (passed < -60000) {
      if (now) keep(Object.assign({}, now, { since: now.since + passed, began: now.began + passed }));
      log = log.map((one) => Object.assign({}, one, { since: one.since + passed, until: one.until + passed }));
      rest = null;
      quiet = 0;
      Presence.reset();
    }
    if (now) pulse.setText(`${t}\n`);
    consider();
  }

  onAtChanged: tick()
  onStateChanged: Qt.callLater(consider)
  Connections {
    target: Audio
    function onMicUsedChanged() { root.consider(); }
  }
  // The windows may be known only after the question is there. Once one is, the guess stays:
  // on the way to the card the pointer may bring another window forward.
  Connections {
    target: Niri
    function onStateChanged() { if (root.card?.kind === "ask" && !root.front) root.consider(); }
  }
  Connections {
    target: MenuRequests
    function onCurrentChanged() { root.consider(); }
  }

  // ------------------------------------------------------------------ the vault

  property var listed: [] // as the vault says
  property var gone: [] // done or dropped here, and the vault does not know yet
  property var edited: ({}) // by id, the same
  readonly property var tasks: listed.filter((task) => !gone.includes(task.id)).map((task) => edited[task.id] ?? task)
  property var projects: []
  property string status: "starting" // "ok", "failed"
  property var waiting: [] // for the one at work
  property bool answered: false

  // The list shown meanwhile is the one from last time.
  function refresh() {
    look();
    if (!worker.running) ask(["list"]);
  }

  function ask(words) {
    waiting = waiting.concat([words]);
    work();
  }

  function work() {
    if (worker.running || !waiting.length) return;
    worker.command = [control, "--projects"].concat(waiting[0]);
    waiting = waiting.slice(1);
    answered = false;
    worker.running = true;
  }

  // The vault knows best what a task is called and where its note is.
  function follow(found) {
    const renew = (one) => {
      const task = found.find((other) => one.vault ? other.title === one.name : one.id && other.id === one.id);
      if (!task || waiting.length && !one.vault || task.id === one.id && task.title === one.name && task.path === one.path) return one;
      return Object.assign({}, one, { name: task.title, id: task.id, path: task.path, vault: false });
    };
    const next = now ? renew(now) : null, others = paused.map(renew);
    const open = closed.filter((one) => !one.id || gone.includes(one.id) || !found.some((task) => task.id === one.id));
    if (next !== now) keep(next);
    if (others.every((one, i) => one === paused[i]) && open.length === closed.length) return;
    paused = others;
    closed = open;
    keepRest();
  }

  Process {
    id: worker
    stdout: StdioCollector { id: answer }
    onExited: (code) => {
      root.answered = true;
      const found = code === 0 ? Utils.Focus.parseVault(answer.text) : null;
      if (found) {
        root.listed = found.tasks;
        root.projects = found.projects;
        root.follow(found.tasks);
      }
      root.status = found ? "ok" : "failed";
    }
    // Also when it could not be started at all, which `exited` does not tell.
    onRunningChanged: {
      if (running) return;
      if (!root.answered) root.status = "failed";
      if (root.waiting.length) Qt.callLater(root.work);
      else {
        root.gone = [];
        root.edited = {};
      }
    }
  }

  component Kept: FileView {
    blockLoading: true
    printErrors: false
  }

  readonly property string folder: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/dotfiles-shell`
  Kept { id: file; path: `${root.folder}/now.json` }
  Kept { id: aside; path: `${root.folder}/focus.json` }
  Kept { id: book; path: `${root.folder}/day.json` }
  Kept { id: pulse; path: `${root.folder}/now.seen` } // until when it surely went on

  Component.onCompleted: {
    const t = Date.now(), others = Utils.Focus.readRest(aside.text(), t), alive = Number(pulse.text().trim());
    log = Utils.Focus.readLog(book.text(), t);
    paused = others.paused;
    closed = others.closed;
    rest = others.rest;
    quiet = others.quiet;
    settings = others.settings;
    now = Utils.Focus.read(file.text());
    // Switched off meanwhile.
    if (now && alive >= now.began && t - alive > 180000) pause("", 0, alive);
    refresh();
  }
}
