.pragma library
.import "Compose.js" as Compose
.import "Focus.js" as Focus

// What the "Now" panel lists for a typed line, and what it says about it. Pure, as Focus.js,
// which has the rules for the time itself; `state` is the same.

// ------------------------------------------------------------------ days in words

// Days from the day of `at` until "2026-12-24"; null without a date.
function daysUntil(day, at) {
  var parts = /^(\d{4})-(\d\d)-(\d\d)/.exec(day || "");
  if (!parts) return null;
  var today = new Date(at);
  return Math.round((Date.UTC(parts[1], parts[2] - 1, parts[3]) - Date.UTC(today.getFullYear(), today.getMonth(), today.getDate())) / Focus.DAY);
}

function dayText(day, at) {
  var days = daysUntil(day, at);
  if (days === null) return "";
  if (days < 0) return days === -1 ? "1 day late" : -days + " days late";
  if (days < 2) return days ? "tomorrow" : "today";
  if (days < 7) return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][new Date(day.slice(0, 10) + "T12:00").getDay()];
  return dayNumber(day);
}

// "31 Dec"
function dayNumber(day) {
  var date = new Date(day.slice(0, 10) + "T12:00");
  return date.getDate() + " " + ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][date.getMonth()];
}

// ------------------------------------------------------------------ time that has been

function between(one) {
  return Focus.clock(one.since) + " to " + Focus.clock(one.until);
}

// "13:00 to 14:00 \u00b7 1h", or how much of that is still free.
function freeText(span, parts, time) {
  if (!parts.length) return "there is something else then";
  return between(parts.length === 1 ? parts[0] : span) + " \u00b7 " + Focus.length(Focus.sum(parts), time) + (Focus.sum(parts) < Focus.minutesOf(span) ? ", the rest is taken" : "");
}

// All that a time can be for, once each: { name, id, path }.
function things(state) {
  return [state.now].concat(state.paused, Focus.order(state.tasks), state.closed || []).filter(Boolean).map(function (one) {
    return { name: one.title || one.name, id: one.id || "", path: one.path || "" };
  }).filter(function (one, i, all) { return all.findIndex(function (other) { return Focus.same(one, other); }) === i; });
}

// Time that has been, for each thing there is and for a new one.
function recordRows(it, state, at) {
  var parts = Focus.free(it.span, state, at), note = parts.length ? between(parts.length === 1 ? parts[0] : it.span) + " (" + Focus.length(Focus.sum(parts), state.settings.time) + ")" : "there is something else then", name = it.title.toLowerCase();
  function row(one, more) {
    var only = one.id || more && Focus.isForVault(it) ? "" : "time only";
    return Object.assign({ id: "record:" + (one.id || one.name), kind: "record", searched: one.name, label: parts.length ? "Add " + note + " to " + quoted(one.name) : "Not for " + quoted(one.name) + ", " + note,
      note: parts.length ? [only, Focus.sum(parts) < Focus.minutesOf(it.span) ? "the rest is taken" : ""].filter(Boolean).join(", ") : "", mark: "", it: it, parts: parts, order: true, task: more ? null : one }, more);
  }
  var out = things(state).map(function (one) { return row(one); });
  if (it.title && !out.some(function (one) { return one.searched.toLowerCase() === name; })) out.push(row({ name: it.title, id: "" }, { typed: true }));
  return out;
}

// What was tracked today, the newest first, and last night; and between that what was not
// (`gaps`: spans, utils/Focus.js), without a name.
function stretchRows(state, at, gaps) {
  function row(one) {
    var long = between(one) + " \u00b7 " + Focus.length(Focus.minutesOf(one), state.settings.time);
    if (one.gap) return { id: "gap:" + one.since, kind: "gap", label: "not tracked", faint: true, entry: one, mark: "", note: long };
    return { id: "stretch:" + one.since, kind: "stretch", label: one.name, entry: one, mark: one.done && !one.void ? "done" : "",
      note: one.void ? "removed \u00b7 " + between(one) : (Focus.isTimeOnly(one) ? "time only \u00b7 " : "") + long };
  }
  var holes = (gaps || []).map(function (one) { return { gap: true, name: "", id: "", since: one.since, until: one.until }; }), today = Focus.dayOf(at);
  function rows(list, isToday, section) {
    return list.concat(holes.filter(function (one) { return (Focus.dayOf(one.until) === today) === isToday; })).map(function (one, i) { return { one: one, i: i }; })
      .sort(function (a, b) { return b.one.since - a.one.since || b.i - a.i; }).map(function (entry, i) { return Object.assign(row(entry.one), { section: i ? "" : section }); });
  }
  return rows(state.log || [], true, "Today").concat(rows((state.before || []).filter(function (one) { return at - one.until < Focus.DAY / 2; }), false, "Yesterday"));
}

// A time without a name gets it at the end, where it is typed.
function stretchLine(one) {
  if (one.gap) return Focus.clock(one.since) + "-" + Focus.clock(one.until) + " ";
  return one.name + " " + Focus.clock(one.since) + "-" + Focus.clock(one.until) + " ";
}

function stretchMarks(entry, typed, at) {
  var it = Compose.stretch(typed, at, entry);
  return it ? it.marks : [];
}

// What a changed line makes of an entry: itself, or the time of something else. A time that
// cannot have been is said, and then there is nothing to save.
function mendRows(entry, typed, state, at) {
  var it = Compose.stretch(typed, at, entry);
  var asks = { id: "mend", kind: "mend", label: !it ? "From when to when?" : entry.gap ? "What was it?" : "What is it called?", note: it && entry.gap ? "type it, or choose" : "13:00-14:00", mark: "", next: null };
  if (it && !it.span) return [Object.assign(asks, { label: it.title || "From when to when?", note: it.why, alert: true })];
  if (!it || !it.title && !entry.gap) return [asks];
  var parts = Focus.free(it.span, state, at, entry), part = parts.slice().sort(function (a, b) { return Focus.minutesOf(b) - Focus.minutesOf(a); })[0];
  // Only said when it is another day than it was.
  var day = !part || Focus.dayOf(part.since) === Focus.dayOf(entry.since) ? "" : Focus.dayOf(part.since) === Focus.dayOf(at) ? "today " : "yesterday ";
  var name = it.title.toLowerCase(), kept = !entry.gap && it.title === entry.name, all = kept ? [] : things(state);
  var exact = kept ? { name: entry.name, id: entry.id } : all.filter(function (one) { return one.name.toLowerCase() === name; })[0] || { name: it.title, id: "" };
  function row(one) {
    var next = part ? Object.assign({ name: one.name, id: one.id }, part) : null, nothing = next && one.name === entry.name && next.since === entry.since && next.until === entry.until;
    return { id: "mend:" + (one.id || one.name), kind: "mend", label: one.name, mark: "", next: nothing ? null : next,
      note: nothing ? "nothing changed" : (one.id === "" && part ? "time only \u00b7 " : "") + day + freeText(it.span, part ? [part] : [], state.settings.time) };
  }
  if (!it.title) return [asks].concat(all.slice(0, 6).map(row));
  return [row(exact)].concat(all.filter(function (one) { return one !== exact && one.name.toLowerCase().indexOf(name) >= 0; }).map(row));
}

// ------------------------------------------------------------------ reading the line

function known(state) {
  return { projects: state.projects, running: !!state.now };
}

function meaning(typed, state, at) {
  var slash = /^\s*\//.exec(typed);
  return slash ? finding(String(typed), slash[0].length, state, at) : Compose.compose(typed, at, known(state));
}

// "/thesis", "/+thesis !", "/late": only some of the tasks. What is after the slash is read
// like any other line, but it is about what is looked for (`only`), and never something new.
// What is left of it is searched in the names, projects and tags.
var WORDS = [["late", /(^|\s)(late|overdue)(?=\s|$)/i]].concat(["this week", "next week", "this month", "next month"].map(function (word) { return [word, new RegExp("(^|\\s)(" + word + ")(?=\\s|$)", "i")]; }));

// The first and the last day of it, from today. A week ends on Sunday, and what is late is
// also for this week and this month.
function daysOf(word, at) {
  var today = new Date(at), left = (7 - today.getDay()) % 7;
  function lastOf(month) { return Math.round((new Date(today.getFullYear(), today.getMonth() + month + 1, 0) - new Date(today.getFullYear(), today.getMonth(), today.getDate())) / Focus.DAY); }
  return { "late": [-Infinity, -1], "this week": [-Infinity, left], "next week": [left + 1, left + 7],
    "this month": [-Infinity, lastOf(0)], "next month": [lastOf(0) + 1, lastOf(1)] }[word];
}

function finding(typed, from, state, at) {
  var line = typed.slice(from), word = "", marks = [[from - 1, from]];
  WORDS.forEach(function (one) {
    var found = word ? null : one[1].exec(line);
    if (!found) return;
    var start = found.index + found[1].length;
    word = one[0];
    marks.push([from + start, from + start + found[2].length]);
    line = line.slice(0, start) + Compose.blank(found[2].length, " ") + line.slice(start + found[2].length);
  });
  var it = Compose.compose(line, at, { projects: state.projects, task: true }), when = it.due || it.scheduled;
  if (it.choices) it.choices.from += from;
  return { kind: "find", title: it.choices ? "" : it.title, choices: it.choices, minutes: it.minutes, open: !line.trim() && !word, due: null, scheduled: null,
    marks: marks.concat(it.marks.map(function (mark) { return [mark[0] + from, mark[1] + from]; })),
    only: { projects: it.projects, tags: it.tags, contexts: it.contexts, priority: it.priority, word: word, day: when && !word ? when.day : null } };
}

// Today is also what should have been before.
function fits(task, only, at) {
  if (!task) return !only.projects.length && !only.tags.length && !only.contexts.length && !only.priority && !only.word && only.day === null;
  function has(name) { return only[name].every(function (value) { return (task[name] || []).some(function (other) { return other.toLowerCase() === value.toLowerCase(); }); }); }
  if (!has("projects") || !has("tags") || !has("contexts")) return false;
  if (only.priority && task.priority !== only.priority && !(only.priority === "high" && task.priority === "highest")) return false;
  var days = daysUntil(task.day, at);
  if (only.word) {
    var asked = daysOf(only.word, at);
    return days !== null && days >= asked[0] && days <= asked[1];
  }
  if (only.day === 0) return days !== null && days <= 0;
  return only.day === null || [task.day, task.due, task.scheduled].some(function (day) { return daysUntil(day, at) === only.day; });
}

// What there is to look for, with how many that are. Choosing one types it.
function ways(state, at) {
  return [["late", "late"], ["today", "today"], ["this week", "this week"], ["next week", "next week"], ["high priority", "!"]].concat(state.projects.map(function (name) { return [name, "+" + Compose.slug(name)]; }))
    .map(function (one) {
      var type = "/" + one[1] + " ", only = finding(type, 1, state, at).only, many = state.tasks.filter(function (task) { return fits(task, only, at); }).length;
      return { id: "find:" + one[1], kind: "project", label: one[0], note: many + (many === 1 ? " task" : " tasks"), mark: "", many: many, type: type };
    }).filter(function (row) { return row.many; });
}

// A line about a task that is there already.
function changed(typed, state, at) {
  return Compose.compose(typed, at, Object.assign({ task: true }, known(state)));
}

// What the rows are searched for: the name, or nothing when it is an order.
function wanted(typed, state, at) {
  var it = meaning(typed, state, at);
  return (it.kind === "task" || it.kind === "find") && !it.choices ? it.title : "";
}

// "tomorrow 14:00", of `it.due` or `it.scheduled`.
function dateText(when, at) {
  var stamp = Compose.stamp(when, at);
  return stamp ? dayText(stamp, at) + (when.time >= 0 ? " " + stamp.slice(11) : "") : "";
}

// "scheduled tomorrow, due Fri"
function datesText(it, at) {
  return [it.scheduled ? "scheduled " + dateText(it.scheduled, at) : "", it.due ? "due " + dateText(it.due, at) : ""].filter(Boolean).join(", ");
}

// What was read from the line besides the name, in words.
function reading(typed, state, at) {
  var it = meaning(typed, state, at), out = [];
  if (it.kind === "find") {
    var only = it.only, day = only.word || (only.day === null ? "" : only.day ? dateText({ day: only.day, time: -1 }, at) : "today");
    var looked = only.projects.concat(only.tags.map(function (name) { return "#" + name; }), only.contexts.map(function (name) { return "@" + name; }), only.priority ? only.priority + " priority" : "", day).filter(Boolean).join(", ");
    return (looked ? ["only " + looked] : []).concat(it.minutes ? Focus.told(it.minutes) : []);
  }
  if (it.kind !== "task") return out; // an order says it all itself
  var earlier = Compose.isLater(it, at) || it.span ? 0 : Focus.ago(it, state, at);
  if (earlier) out.push("since " + Focus.clock(at - earlier * Focus.MINUTE));
  if (it.minutes) out.push(Focus.told(it.minutes));
  if (it.every) {
    var first = it.scheduled;
    out.push(it.said + (first.day > 0 ? ", first " + dateText(first, at) : first.time >= 0 ? " " + dateText(first, at).split(" ").pop() : ""));
    if (it.due) out.push("due " + dateText(it.due, at));
  } else if (it.due || it.scheduled) out.push(datesText(it, at));
  it.projects.forEach(function (name) { out.push(name); });
  it.tags.forEach(function (name) { out.push("#" + name); });
  it.contexts.forEach(function (name) { out.push("@" + name); });
  if (it.priority) out.push(it.priority + " priority");
  return out;
}

// ------------------------------------------------------------------ changing a task

// What can be changed: the task as the vault has it, or the name and limit of what is not
// in there. null when the vault does not list it (now).
function editable(one, state) {
  if (!one.id) return { id: "", title: one.name, minutes: one.minutes || 0 };
  var task = state.tasks.filter(function (other) { return other.id === one.id; })[0];
  return task && task.due !== undefined ? task : null;
}

function dayWords(stamp, at) {
  var days = daysUntil(stamp, at), text = days === 0 ? "today" : days === 1 ? "tomorrow" : days > 1 && days < 300 ? dayNumber(stamp).toLowerCase() : stamp.slice(0, 10);
  return text + (stamp.length > 10 ? " " + stamp.slice(11, 16) : "");
}

// The way it could have been typed. What cannot be said that way is left out, and stays as
// it is: only what differs from this line is changed.
function lineOf(task, state, at) {
  var every = /^every week on (\w+)$/.exec(task.every || ""), level = { highest: "!!", high: "!" }[task.priority];
  every = every ? "every " + every[1].toLowerCase() : task.every || "";
  if (every && changed("x " + every, state, at).every !== task.every) every = "";
  var details = [].concat((task.projects || []).map(function (name) { return "+" + Compose.slug(name); }),
    (task.tags || []).map(function (name) { return "#" + name; }), (task.contexts || []).filter(function (name) { return !/\s/.test(name); }).map(function (name) { return "@" + name; }),
    level || (task.priority && task.priority !== "none" ? task.priority + " priority" : ""), task.minutes ? Focus.length(task.minutes) : "", every,
    task.scheduled ? "scheduled " + dayWords(task.scheduled, at) : "", task.due ? "due " + dayWords(task.due, at) : "").filter(Boolean).join(" ");
  // A name with a day or a sign in it has to be quoted, and then has no quotes of its own.
  var names = [task.title, '"' + task.title + '"', '"' + task.title.replace(/"/g, "\u201d") + '"'];
  var lines = names.map(function (name) { return name + (details ? " " + details : "") + " "; });
  return lines.filter(function (line, i) { return changed(line, state, at).title === names[i].replace(/"/g, "").replace(/\s+/g, " ").trim(); })[0] || lines[2];
}

// What a changed line means for the task: { it, task (as it will be), flags (for
// scripts/tasks.sh), said (in words) }. `line` is what lineOf() made of it.
function changes(task, line, typed, state, at) {
  var before = changed(line, state, at), it = Focus.forTask(changed(typed, state, at), task), flags = [], said = [], next = Object.assign({}, task);
  var renamed = !!it.title && it.title !== before.title;
  if (renamed) { flags.push("--set-title=" + it.title); next.title = it.title; said.push("new name"); }
  [["scheduled", "--set-scheduled", "--clear-scheduled"], ["due", "--due", "--clear-due"]].forEach(function (one) {
    var name = one[0], to = Compose.stamp(it[name], at), from = Compose.stamp(before[name], at);
    if (to === from) return;
    // A day alone would keep the time it had.
    if (to) flags.push(one[1], to + (to.length === 10 && from.length > 10 ? "T" : ""));
    else flags.push(one[2]);
    next[name] = to;
    said.push(to ? name + " " + dateText(it[name], at) : "not " + name);
  });
  if (it.every !== before.every) {
    if (it.every) flags.push("--recurrence", it.every);
    else flags.push("--clear-recurrence");
    next.every = it.every;
    said.push(it.every ? it.said : "only once");
  }
  if (it.minutes !== before.minutes) {
    if (it.minutes) flags.push("--duration", String(it.minutes));
    else flags.push("--clear-duration");
    next.minutes = it.minutes;
    said.push(it.minutes ? Focus.told(it.minutes) : "no limit");
  }
  if (it.priority !== before.priority) {
    flags.push("--set-priority", it.priority || "none");
    next.priority = it.priority || "none";
    said.push((it.priority || "no") + " priority");
  }
  [["projects", "project", ""], ["tags", "tag", "#"], ["contexts", "context", "@"]].forEach(function (one) {
    var name = one[0], gone = before[name].filter(function (value) { return it[name].indexOf(value) < 0; }), fresh = it[name].filter(function (value) { return before[name].indexOf(value) < 0; });
    gone.forEach(function (value) { flags.push("--remove-" + one[1], value); said.push("not " + one[2] + value); });
    fresh.forEach(function (value) { flags.push("--add-" + one[1], value); said.push(one[2] + value); });
    if (gone.length || fresh.length) next[name] = (task[name] || []).filter(function (value) { return gone.indexOf(value) < 0; }).concat(fresh);
  });
  next.day = [next.due, next.scheduled].filter(Boolean).sort()[0] || "";
  next.day = next.day.slice(0, 10);
  if (!task.id && Focus.isForVault(it)) said.push("to the vault");
  return { it: it, task: next, flags: flags, said: said };
}

function editRows(task, line, typed, state, at) {
  var found = changes(task, line, typed, state, at);
  if (found.it.choices) return choices(found.it, typed);
  return [{ id: "save", kind: "save", label: found.it.title || "What is it called?", note: found.said.join(", ") || "nothing changed", mark: "", found: found }];
}

// The row below says what changes and the line what there is, but not a rhythm that cannot
// be typed.
function editReading(task, line, typed, state, at) {
  return task.every && !changed(line, state, at).every && !changed(typed, state, at).every ? [task.every] : [];
}

// "No" is first: Enter hit twice loses nothing.
function resetRows(found, time) {
  var note = [found.minutes ? Focus.length(found.minutes, time) + " \u2192 " + Focus.length(0, time) : "", found.status ? found.status + " \u2192 " + (found.id ? "open" : "waiting") : "", found.running ? "stops" : ""];
  return [{ id: "no", kind: "no", label: "No, keep it", note: "", mark: "" }, { id: "yes", kind: "yes", label: "Yes, reset it", note: note.filter(Boolean).join(", "), mark: "", found: found }];
}

// ------------------------------------------------------------------ the rows

// The projects a "+word" can mean; choosing one types it.
function choices(it, typed) {
  return it.choices.names.map(function (name) {
    return { id: "project:" + name, kind: "project", label: name, note: "project", mark: "", it: it, type: String(typed).slice(0, it.choices.from) + "+" + Compose.slug(name) + " " };
  });
}

// `type` and a value is how it is said in the line, `asks` what a value can be.
var SETTINGS = {
  every: { label: "Remind past the limit, every", type: "remind every ", asks: "a time like 10m, or off" },
  ask: { label: "Ask what you do, after", type: "ask after ", asks: "a time like 20m, or off" },
  away: { label: "Ask when you were away for", type: "away after ", asks: "a time like 15m, or off" },
  limit: { label: "The limit when none is said", type: "usually ", asks: "a time like 50m, or off" },
  time: { label: "How a time is written", type: "time format ", asks: "42m or 1:20" },
  watch: { label: "ActivityWatch", type: "activitywatch ", asks: "on or off" }
};

function setText(name, value) {
  if (name === "watch") return value ? "on" : "off";
  return name === "time" ? Focus.length(80, value) : value ? Focus.told(value) : "never";
}

// A sentence for each thing that can be set, with what it will be.
var SETTING = {
  every: function (value) { return value ? "Remind me every " + Focus.told(value) + " past the limit" : "Never remind me past the limit"; },
  ask: function (value) { return value ? "Ask what I do after " + Focus.told(value) : "Never ask what I do"; },
  away: function (value) { return value ? "Ask what to do with the time when I was away for " + Focus.told(value) : "Never ask about the time I was away"; },
  watch: function (value) { return value ? "Use ActivityWatch: when you were here, and it gets the times" : "Do not use ActivityWatch"; },
  limit: function (value) { return value ? "Use " + Focus.told(value) + " as the limit when none is said" : "Use no limit when none is said"; },
  time: function (value) { return "Write times as " + Focus.length(80, value); }
};

// What a value makes of one setting. Anything else is not read as something to do.
function setRows(name, typed, state, at) {
  var it = String(typed).trim() ? meaning(SETTINGS[name].type + String(typed).trim(), state, at) : {}, right = it.kind === "set" && it.name === name;
  return [{ id: "set", kind: "set", label: right ? SETTING[name](it.value) : "Type " + SETTINGS[name].asks, note: "now " + setText(name, state.settings[name]), wrong: !right, mark: "", it: it }];
}

function quoted(name) {
  return "\u201c" + name + "\u201d";
}

// "log", "settings" and "reset" are lists of their own: their name, or "".
function page(typed, state, at) {
  return { log: "Log", settings: "Settings", resets: "Reset" }[meaning(typed, state, at).kind] || "";
}

// What the panel lists. Either things that can be done, where Enter always starts the chosen
// one now, or orders (`order`): sentences that say what will happen, where Enter does it.
// `kind` says how (services/FocusMode.qml), `it` is what was read from the line, and
// `searched` the part of a sentence that is searched. `gaps` is for the log.
function rows(state, typed, at, gaps) {
  var it = meaning(typed, state, at), now = state.now, time = state.settings.time, ended = now && it.ended ? Math.max(now.began, at - it.ended * Focus.MINUTE) : 0, empty = !String(typed).trim(), out = [];
  function row(kind, label, note, more) {
    out.push(Object.assign({ id: kind, kind: kind, label: label, note: note || "", mark: "", it: it }, more || {}));
  }
  function order(kind, label, note, more) { row(kind, label, note, Object.assign({ order: true }, more)); }
  function isListed(one) { return state.paused.some(function (other) { return Focus.same(other, { id: one.id, name: one.title || one.name }); }) || now && Focus.same(now, { id: one.id, name: one.title || one.name }); }
  // What was done or cancelled, and is not there again.
  function closed() { return (state.closed || []).filter(function (one) { return !isListed(one) && !state.tasks.some(function (task) { return one.id && task.id === one.id; }); }); }
  function reset(one) {
    var found = Focus.resetting(one, state, at);
    if (found) row("reset", found.name, [found.status, found.minutes ? Focus.length(found.minutes, time) : ""].filter(Boolean).join(" \u00b7 "), { id: "reset:" + (found.id || found.name), mark: found.status === "done" ? "done" : "", found: found });
  }
  // Finished or cancelled: it goes on with the time it had.
  function again(one) {
    var spent = Focus.tracked(one, state, at);
    row("again", one.name, [one.how, spent ? Focus.length(spent, time) : ""].filter(Boolean).join(" \u00b7 "),
      { id: "again:" + (one.id || one.name), mark: one.how === "done" ? "done" : "", closed: one, found: Focus.resetting(one, state, at) });
  }
  // When it stops, if that was a while ago, and how long it was done then.
  function over() { return ended ? " at " + Focus.clock(ended) + ", with " + Focus.length(Focus.elapsed(now, ended), time) : ", with " + Focus.length(Focus.elapsed(now, at), time); }

  switch (it.kind) {
  case "more":
    order("more", "Give " + now.name + " " + Focus.told(it.minutes) + " more, until " + Focus.clock(at + (Math.max(0, now.minutes - Focus.elapsed(now, at)) + it.minutes) * Focus.MINUTE));
    return out;
  case "earlier":
    var moved = Focus.sooner(now, it, state, at);
    order("earlier", now.name + " began at " + Focus.clock(moved.began) + ", so it is " + Focus.length(Focus.elapsed(moved, at), time) + " now");
    return out;
  case "break":
    if (it.minutes) order("break", "Take a break for " + Focus.told(it.minutes) + (ended ? " since " + Focus.clock(ended) + ", and pause " + now.name + " at " + Focus.length(Focus.elapsed(now, ended), time) : ", until " + Focus.clock(at + it.minutes * Focus.MINUTE)), it.line ? "next: " + it.line : "");
    else if (now) order("break", "Pause " + now.name + over(), it.line ? "next: " + it.line : "");
    return out;
  case "resume":
    if (state.paused.length && !now) {
      var next = state.paused[0], earlier = Focus.agoOn(next, it, state, at);
      order("paused", "Go on with " + next.name + (earlier ? " since " + Focus.clock(at - earlier * Focus.MINUTE) : " from now") + (it.minutes ? ", until " + Focus.clock(at + it.minutes * Focus.MINUTE) : ""), next.line, { task: next });
    }
    return out;
  case "done":
    if (now) order("done", "Finish " + now.name + over(), "", { task: now });
    return out;
  case "drop":
    if (now) order("drop", "Cancel " + now.name, now.id ? "its note stays" : "", { task: now });
    return out;
  case "quiet":
    order("quiet", "Ask nothing until " + Focus.clock(at + it.minutes * Focus.MINUTE));
    return out;
  case "set":
    order("set", SETTING[it.name](it.value), "now " + setText(it.name, state.settings[it.name]));
    return out;
  case "settings":
    Object.keys(SETTINGS).forEach(function (name) {
      row("setting", SETTINGS[name].label, setText(name, state.settings[name]), { id: "setting:" + name, name: name,
        value: name === "watch" ? (state.settings.watch ? "off" : "on") : name === "time" ? (state.settings.time === "clock" ? "42m" : "1:20") : state.settings[name] ? Focus.length(state.settings[name]) : "off" });
    });
    return out;
  case "log":
    return stretchRows(state, at, gaps);
  case "resets":
    [now].concat(state.paused, state.tasks.filter(function (one) { return one.status === "in_progress" && !isListed(one); }), closed()).filter(Boolean).forEach(reset);
    return out;
  case "park":
    order("park", "Keep " + quoted(it.title) + " in the inbox");
    return out;
  }

  if (it.choices) return choices(it, typed);
  if (it.open) return ways(state, at);
  if (it.span) return recordRows(it, state, at);

  // Only a time was typed: that is about what runs.
  if (now && !it.title && it.minutes && it.kind === "task") {
    order("limit", "End " + now.name + " at " + Focus.clock(at + it.minutes * Focus.MINUTE) + ", " + Focus.told(it.minutes) + " from now", "", { task: now });
    return out;
  }

  var later = Compose.isLater(it, at), first = empty && Focus.isAsked(state, at) ? Focus.guess(state) : null;
  var ends = it.minutes ? "until " + Focus.clock(at + it.minutes * Focus.MINUTE) : "";

  function paused(one) {
    row("paused", one.name, [one.line, "paused", Focus.isTimeOnly(one) ? "time only" : "", Focus.length(one.spent, time)].filter(Boolean).join(" \u00b7 "), { id: "paused:" + (one.id || one.name), task: one });
  }
  function task(one, note) {
    var more = { id: "task:" + one.id, task: one, others: it.only ? (one.projects || []).concat(one.tags || []).map(function (name) { return name.toLowerCase(); }) : [] };
    if (later) {
      var to = Focus.forTask(it, one), both = to.due && to.scheduled;
      order("move", "Move " + quoted(one.title) + " to " + (both ? datesText(to, at) : dateText(to.due || to.scheduled, at)), both ? "" : to.due ? "due" : "scheduled", Object.assign({ searched: one.title }, more));
    } else row("task", one.title, note || ends || dayText(one.day, at), Object.assign({ mark: daysUntil(one.day, at) < 0 && !!one.day ? "needs" : "" }, more));
  }

  // A new day is for what is in the vault, and a rhythm for something new.
  function shown(one) { return !it.only || fits(state.tasks.filter(function (task) { return task.id === one.id; })[0], it.only, at); }
  if (!later) {
    if (first && first.spent !== undefined) paused(first);
    state.paused.filter(function (one) { return one !== first && shown(one); }).forEach(paused);
  }
  if (!it.every) {
    if (first && first.spent === undefined) task(first, "in front of you");
    Focus.order(state.tasks).forEach(function (one) { if (one !== first && (later || !isListed(one)) && shown(one)) task(one); });
  }

  if (it.only) return out;
  var name = it.title.toLowerCase();
  // It runs already, so there is nothing to start; only its end can be said.
  if (now && it.title && !later) row("here", now.name, ends || "running", { mark: "working", task: now });
  if (it.title && !out.some(function (one) { return (one.searched || one.label).toLowerCase() === name; })) {
    if (later) order("add", "Add " + quoted(it.title) + " as a new task, " + (it.every ? it.said : datesText(it, at)), "", { searched: it.title, typed: true });
    // A last day does not say when to begin.
    if (later && !it.scheduled) order("new", "Add " + quoted(it.title) + " and start it now", "", { searched: it.title, typed: true });
    else if (!later) row("new", it.title, [Focus.isForVault(it) ? "new task" : "time only", ends].filter(Boolean).join(", "), { typed: true });
  }
  if (it.title && !later) closed().forEach(again);
  return out;
}
