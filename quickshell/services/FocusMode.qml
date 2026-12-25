import QtQuick
import qs.services
import qs.utils as Utils

// What you do now, and what you could do. Also a panel of its own (Super+T). What a line
// means is in utils/Compose.js, what is listed for it in utils/FocusPanel.js.
Mode {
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
  property var taken: ({ at: 0, text: "" }) // the last one that Alt+D or Alt+W took away
  property real changed: 0 // when something was finished: Enter twice must not begin the next

  function opened() {
    unfolded = "";
    step = null;
    Focus.refresh();
  }

  function rows(filter, query) {
    if (step?.stretch) return Utils.FocusPanel.mendRows(step.stretch, query, Focus.state, Focus.at);
    if (step) return step.found ? Utils.FocusPanel.resetRows(step.found, Focus.settings.time) : Utils.FocusPanel.editRows(step.task, step.text, query, Focus.state, Focus.at);
    const all = Utils.FocusPanel.rows(Focus.state, query, Focus.at);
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

  function search(query) { return step ? step.found ? query : "" : Utils.FocusPanel.wanted(query, Focus.state, Focus.at); }
  function reading(query) { return step?.stretch ? [] : !step ? Utils.FocusPanel.reading(query, Focus.state, Focus.at) : step.found ? [] : Utils.FocusPanel.editReading(step.task, step.text, query, Focus.state, Focus.at); }
  function marks(query) { return step?.stretch ? Utils.FocusPanel.stretchMarks(step.stretch, query, Focus.at) : !step ? Utils.FocusPanel.meaning(query, Focus.state, Focus.at).marks : step.found ? [] : Utils.FocusPanel.changed(query, Focus.state, Focus.at).marks; }

  // The task as a line that can be changed.
  function editing(row) {
    const task = Utils.FocusPanel.editable(row.task, Focus.state);
    return { label: "Edit", task: task, text: Utils.FocusPanel.lineOf(task, Focus.state, Focus.at) };
  }

  // A stretch of the day, the same way.
  function mending(entry) {
    return { label: "Edit", stretch: entry, text: Utils.FocusPanel.stretchLine(entry) };
  }

  function doubting(found) {
    return { label: `Reset \u201c${found.name}\u201d?`, question: true, found: found };
  }

  // Something changed: Enter twice must not begin what is there now.
  function settle(run) {
    run();
    changed = Date.now();
  }

  // The next one takes the place of what is gone: a key that was hit twice is not about that,
  // unless something was typed between. `left` is the text when it is done.
  function once(run, text, left) {
    if (Date.now() - taken.at < 500 && taken.text === text) return;
    settle(run);
    taken = { at: changed, text: left };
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
    case "again": return act("open again", (one) => settle(() => Focus.reopen(one.closed)), { stay: true, says: () => "", shows: (one) => `paused:${one.closed.id || one.closed.name}` });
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
    if (row?.kind === "again") return row.found ? out.concat([{ key: Config.keys.reset, label: "reset", step: () => doubting(row.found) }]) : out;
    if (row?.kind === "notice") return out.concat([{ key: Config.keys.remove, label: "close", stay: true, run: (one) => Notifications.dismiss(one.key) }]);
    if (row?.task && !["done", "drop", "move", "record"].includes(row.kind)) {
      const found = Utils.Focus.resetting(row.task, Focus.state, Focus.at), left = /^\s*\//.test(query) ? query : ""; // a filter stays
      out.push({ key: Config.keys.done, label: "done", stay: true, says: () => left, run: (one) => once(() => finish(one), query, left) });
      if (row.task.path) out.push({ key: Config.keys.note, label: "open note", run: (one) => Focus.open(one.task.path) });
      if (asked) out.push(no);
      if (Utils.FocusPanel.editable(row.task, Focus.state)) out.push({ key: Config.keys.change, label: "edit", unsaid: asked, step: (one) => editing(one) });
      if (found) out.push({ key: Config.keys.reset, label: "reset", unsaid: asked, step: () => doubting(found) });
      out.push({ key: Config.keys.remove, label: "cancel it", stay: true, run: (one) => once(() => Focus.drop(one.label, one.task.id), query, query) });
    }
    if (asked && !out.includes(no)) out.push(no);
    if (asked) return out;
    // Only for a name. The button is for something new: next to all that can be done with a
    // task there is no room for it.
    const it = Utils.FocusPanel.meaning(query, Focus.state, Focus.at), off = it.kind !== "task" || !it.title || !!it.choices;
    if (!row || ["now", "task", "paused", "new", "add"].includes(row.kind)) out.push({ key: "ctrl+s", label: "only add", always: !off, off: off, unsaid: row?.kind === "add" || !!row?.task, run: () => Focus.add(it.title, it) });
    return out;
  }
}
