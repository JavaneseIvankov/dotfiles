.pragma library
.import "Compose.js" as Compose

// The one thing you do now, what waits for you to go on with it, and the tasks to choose
// from. Pure: the time is always given. `state` in here is what services/Focus.qml knows:
// { now, paused, closed, rest, quiet, settings, tasks, projects, log, last, present, front }.
var MINUTE = 60000;
var DAY = 1440 * MINUTE;
var PRIORITIES = ["highest", "high", "medium", "none", "low", "lowest"];
// In minutes: a reminder past the limit, the question what you do, and the limit when none
// was said. 0 is never. `time` is how a time is written: "words" (1h 20m) or "clock" (1:20).
var DEFAULTS = { every: 10, ask: 20, limit: 50, time: "words" };

function two(number) {
  return (number < 10 ? "0" : "") + number;
}

function clock(at) {
  var date = new Date(at);
  return two(date.getHours()) + ":" + two(date.getMinutes());
}

function length(minutes, time) {
  var hours = Math.floor(minutes / 60), rest = minutes % 60;
  if (time === "clock") return hours + ":" + two(rest);
  return [hours ? hours + "h" : "", rest || !hours ? rest + "m" : ""].filter(Boolean).join(" ");
}

// Whole minutes on the clock, so that 18:20 to 18:22 is always two.
function elapsed(now, at) {
  return Math.max(0, Math.floor(at / MINUTE) - Math.floor(now.since / MINUTE));
}

function isOver(now, at) {
  return now.minutes > 0 && elapsed(now, at) >= now.minutes;
}

// "42m", and from the limit on "1h 52m of 1h 30m".
function spent(now, at, time) {
  return length(elapsed(now, at), time) + (isOver(now, at) ? " of " + length(now.minutes, time) : "");
}

function minutesOf(one) {
  return Math.max(0, Math.floor(one.until / MINUTE) - Math.floor(one.since / MINUTE));
}

// Minutes since then, as long as it is a pause: two hours at most, and then -1.
function pause(since, at) {
  var minutes = elapsed({ since: since }, at);
  return minutes <= 120 ? minutes : -1;
}

// "2026-12-24", the file of that day. What goes past midnight is with the day it ended.
function dayOf(at) {
  var date = new Date(at);
  return date.getFullYear() + "-" + two(date.getMonth() + 1) + "-" + two(date.getDate());
}

function dayBefore(day) {
  var parts = day.split("-");
  return dayOf(new Date(parts[0], parts[1] - 1, parts[2] - 1, 12).getTime());
}

// What was done on a day, from its file.
function readLog(text) {
  try {
    return JSON.parse(text).filter(function (one) { return one && one.name && one.since > 0 && one.until >= one.since; });
  } catch (error) {
    return [];
  }
}

// No task of the vault, nor about to be one: only its time is kept.
function isTimeOnly(one) {
  return one.id === "" && !one.vault;
}

function until(now) {
  return now.minutes ? "until " + clock(now.since + now.minutes * MINUTE) : "";
}

function numbers(list) {
  return (Array.isArray(list) ? list : []).filter(function (one) { return typeof one === "number" && one > 0; });
}

// What was kept in a file, or null when it is not something to do. `since` is moved on by
// every pause, so that the time goes on where it was; `began` is when this stretch started,
// and `parts` when the ones before it did.
function read(text) {
  try {
    var kept = JSON.parse(text);
    if (!kept || typeof kept.name !== "string" || !kept.name || !(kept.since > 0)) return null;
    return { name: kept.name, id: String(kept.id || ""), path: String(kept.path || ""), since: kept.since,
      began: kept.began >= kept.since ? kept.began : kept.since, minutes: kept.minutes > 0 ? kept.minutes : 0, vault: !!kept.vault, parts: numbers(kept.parts) };
  } catch (error) {
    return null;
  }
}

// Everything else that is kept: what is paused or closed, the break, and the settings.
function readRest(text, at) {
  var kept = {};
  try { kept = JSON.parse(text) || {}; } catch (error) { }
  var settings = {};
  for (var name in DEFAULTS) {
    var given = (kept.settings || {})[name];
    if (name === "time") settings.time = given === "clock" ? "clock" : DEFAULTS.time;
    else settings[name] = typeof given === "number" && given >= 0 && given <= 1440 ? Math.round(given) : DEFAULTS[name];
  }
  return {
    paused: (Array.isArray(kept.paused) ? kept.paused : []).filter(function (one) { return one && typeof one.name === "string" && one.name && one.at > at - 7 * DAY; })
      .map(function (one) { return { name: one.name, id: String(one.id || ""), path: String(one.path || ""), spent: Math.max(0, one.spent | 0), minutes: Math.max(0, one.minutes | 0), line: String(one.line || ""), at: one.at, vault: !!one.vault, parts: numbers(one.parts) }; }),
    closed: (Array.isArray(kept.closed) ? kept.closed : []).filter(function (one) { return one && typeof one.name === "string" && one.name && one.at > at - 7 * DAY; })
      .map(function (one) { return { name: one.name, id: String(one.id || ""), how: one.how === "cancelled" ? "cancelled" : "done", at: one.at }; }),
    rest: kept.rest && kept.rest.since > 0 && kept.rest.minutes > 0 ? { since: kept.rest.since, minutes: kept.rest.minutes } : null,
    quiet: kept.quiet > at && kept.quiet < at + DAY ? kept.quiet : 0,
    settings: settings,
    owed: (Array.isArray(kept.owed) ? kept.owed : []).filter(function (one) { return one && one.id && typeof one.id === "string"; })
      .map(function (one) { return { id: one.id, add: (Array.isArray(one.add) ? one.add : []).filter(function (pair) { return numbers(pair).length === 2; }), drop: numbers(one.drop) }; })
  };
}

// Days from the day of `at` until "2026-12-24"; null without a date.
function daysUntil(day, at) {
  var parts = /^(\d{4})-(\d\d)-(\d\d)/.exec(day || "");
  if (!parts) return null;
  var today = new Date(at);
  return Math.round((Date.UTC(parts[1], parts[2] - 1, parts[3]) - Date.UTC(today.getFullYear(), today.getMonth(), today.getDate())) / DAY);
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

// { tasks, projects }, or null when it is not that.
function parseVault(text) {
  try {
    var found = JSON.parse(text);
    return !found || !Array.isArray(found.tasks) ? null
      : { tasks: found.tasks.filter(function (task) { return task && task.id && task.title; }), projects: (found.projects || []).filter(function (name) { return typeof name === "string" && name; }) };
  } catch (error) {
    return null;
  }
}

// The day first, those without one last, and between equals the priority.
function order(tasks) {
  function rank(task) { var at = PRIORITIES.indexOf(task.priority); return at < 0 ? PRIORITIES.indexOf("none") : at; }
  return tasks.map(function (task, i) { return { task: task, i: i }; }).sort(function (a, b) {
    var one = a.task.day || "9999", other = b.task.day || "9999";
    return one < other ? -1 : one > other ? 1 : rank(a.task) - rank(b.task) || a.i - b.i;
  }).map(function (entry) { return entry.task; });
}

// ------------------------------------------------------------------ beginning and pausing

function same(one, other) {
  return one.id && other.id ? one.id === other.id : one.name.toLowerCase() === (other.name || other.title || "").toLowerCase();
}

// Since when you are here without having said what for: after what was done last and the
// break that was planned, and not while no question was wanted. In minutes.
function unnamed(state, at) {
  if (state.now || !state.present) return 0;
  var rested = state.rest ? state.rest.since + state.rest.minutes * MINUTE : 0;
  return elapsed({ since: Math.max(state.present, state.last ? state.last.until : 0, rested, state.quiet || 0) }, at);
}

// Long enough to be asked, so what starts now most likely began back then.
function isAsked(state, at) {
  return state.settings.ask > 0 && unnamed(state, at) >= state.settings.ask;
}

// How long ago it began: as said, or since when you are here.
function ago(it, state, at) {
  return it.ago || (it.fresh || !isAsked(state, at) ? 0 : Math.min(180, unnamed(state, at)));
}

// A limit that leaves some time to work, also for what has run for a while.
function limit(wanted, spent, state) {
  return !wanted ? 0 : wanted - spent >= 10 ? wanted : spent + (state.settings.limit || wanted);
}

function begin(name, task, it, state, at) {
  var earlier = ago(it, state, at);
  var minutes = it.minutes ? earlier + it.minutes : limit(task && task.minutes || state.settings.limit, earlier, state);
  return { name: name, id: task ? task.id : "", path: task ? task.path : "", since: at - earlier * MINUTE, began: at - earlier * MINUTE, minutes: minutes, vault: false, parts: [] };
}

// The same for what was paused, and never from before that: this time it has already.
function agoOn(paused, it, state, at) {
  return Math.min(ago(it || {}, state, at), elapsed({ since: paused.at }, at));
}

function goOn(paused, it, state, at) {
  var earlier = agoOn(paused, it, state, at), spent = paused.spent + earlier;
  return { name: paused.name, id: paused.id, path: paused.path, since: at - spent * MINUTE, began: at - earlier * MINUTE,
    minutes: it && it.minutes ? spent + it.minutes : limit(paused.minutes, spent, state), vault: !!paused.vault, parts: paused.parts || [] };
}

// The newest first; the same one never twice, and no more than can be kept in mind. `from`:
// when the stretch that ends began, as it was noted.
function pausing(now, line, paused, at, from) {
  var one = { name: now.name, id: now.id, path: now.path, spent: elapsed(now, at), minutes: now.minutes, line: line || "", at: at, vault: !!now.vault,
    parts: (now.parts || []).concat(from || []).slice(-50) };
  return [one].concat(paused.filter(function (other) { return !same(other, one); })).slice(0, 5);
}

// `minutes` more than was planned, or than now when that is over.
function extended(now, minutes, at) {
  return Object.assign({}, now, { minutes: Math.max(now.minutes, elapsed(now, at)) + minutes });
}

// It began earlier than when it was started here, or at another time that is said. Never within
// what was noted before.
function sooner(now, it, state, at) {
  var wanted = it.minutes ? now.began - it.minutes * MINUTE : at - it.ago * MINUTE;
  var began = wanted > now.began ? wanted : Math.min(now.began, Math.max(wanted, state.last ? state.last.until : 0));
  return Object.assign({}, now, { began: began, since: now.since + began - now.began });
}

// Done or cancelled lately, the newest first, so that it can be opened again.
function closing(one, how, closed, at) {
  return [{ name: one.name, id: one.id || "", how: how, at: at }].concat(closed.filter(function (other) { return !same(other, one); })).slice(0, 20);
}

// Whether a stretch of the day was for this: by its id, or by name when neither is a task.
function isOf(entry, one) {
  return entry.id === undefined || !entry.id && !one.id ? entry.name === one.name : entry.id === one.id;
}

// ------------------------------------------------------------------ correcting the day

function isEntry(one, other) {
  return !!other && one.since === other.since && one.until === other.until;
}

// What of `span` nothing else was done in, as spans of a minute or more. `except` is the
// entry that is being changed.
function free(span, state, at, except) {
  var taken = (state.before || []).concat(state.log || []).filter(function (one) { return !one.void && !isEntry(one, except); })
    .concat(state.now ? [{ since: state.now.began, until: at }] : []);
  return taken.reduce(function (parts, one) {
    return parts.reduce(function (out, part) {
      return out.concat([{ since: part.since, until: Math.min(part.until, one.since) }, { since: Math.max(part.since, one.until), until: part.until }]
        .filter(function (left) { return left.until > left.since; }));
    }, []);
  }, [span]).filter(function (part) { return part.until - part.since >= MINUTE; });
}

function sum(parts) {
  return parts.reduce(function (minutes, one) { return minutes + minutesOf(one); }, 0);
}

function between(one) {
  return clock(one.since) + " to " + clock(one.until);
}

// "13:00 to 14:00 \u00b7 1h", or how much of that is still free.
function freeText(span, parts, time) {
  if (!parts.length) return "there is something else then";
  return between(parts.length === 1 ? parts[0] : span) + " \u00b7 " + length(sum(parts), time) + (sum(parts) < minutesOf(span) ? ", the rest is taken" : "");
}

// All that a time can be for, once each: { name, id, path }.
function things(state) {
  return [state.now].concat(state.paused, order(state.tasks), state.closed || []).filter(Boolean).map(function (one) {
    return { name: one.title || one.name, id: one.id || "", path: one.path || "" };
  }).filter(function (one, i, all) { return all.findIndex(function (other) { return same(one, other); }) === i; });
}

// Time that has been, for each thing there is and for a new one.
function recordRows(it, state, at) {
  var parts = free(it.span, state, at), note = freeText(it.span, parts, state.settings.time), name = it.title.toLowerCase();
  function row(one, more) {
    return Object.assign({ id: "record:" + (one.id || one.name), kind: "record", label: one.name, note: (one.id || more && isForVault(it) || !parts.length ? "" : "time only \u00b7 ") + note, mark: "", it: it, parts: parts,
      task: more ? null : one }, more);
  }
  var out = things(state).map(function (one) { return row(one); });
  if (it.title && !out.some(function (one) { return one.label.toLowerCase() === name; })) out.push(row({ name: it.title, id: "" }, { typed: true }));
  return out;
}

// What was tracked today, the newest first, and last night.
function stretchRows(state, at) {
  function rows(list, section) {
    return list.slice().reverse().map(function (one, i) {
      return { id: "stretch:" + one.since, kind: "stretch", label: one.name, entry: one, section: i ? "" : section, mark: one.done && !one.void ? "done" : "",
        note: one.void ? "removed \u00b7 " + between(one) : (isTimeOnly(one) ? "time only \u00b7 " : "") + between(one) + " \u00b7 " + length(minutesOf(one), state.settings.time) };
    });
  }
  return rows(state.log || [], "Today").concat(rows((state.before || []).filter(function (one) { return at - one.until < DAY / 2; }), "Yesterday"));
}

function stretchLine(one) {
  return one.name + " " + clock(one.since) + "-" + clock(one.until) + " ";
}

function stretchMarks(entry, typed, at) {
  var it = Compose.stretch(typed, at, entry);
  return it ? it.marks : [];
}

// What a changed line makes of an entry: itself, or the time of something else.
function mendRows(entry, typed, state, at) {
  var it = Compose.stretch(typed, at, entry);
  if (!it || !it.title) return [{ id: "mend", kind: "mend", label: it ? "What is it called?" : "From when to when?", note: "13:00-14:00", mark: "", next: null }];
  var parts = free(it.span, state, at, entry), part = parts.slice().sort(function (a, b) { return minutesOf(b) - minutesOf(a); })[0];
  var name = it.title.toLowerCase(), kept = it.title === entry.name, all = kept ? [] : things(state);
  var exact = kept ? { name: entry.name, id: entry.id } : all.filter(function (one) { return one.name.toLowerCase() === name; })[0] || { name: it.title, id: "" };
  function row(one) {
    var next = part ? Object.assign({ name: one.name, id: one.id }, part) : null, nothing = next && one.name === entry.name && next.since === entry.since && next.until === entry.until;
    return { id: "mend:" + (one.id || one.name), kind: "mend", label: one.name, mark: "", next: nothing ? null : next,
      note: nothing ? "nothing changed" : (one.id === "" && part ? "time only \u00b7 " : "") + freeText(it.span, part ? [part] : [], state.settings.time) };
  }
  return [row(exact)].concat(all.filter(function (one) { return one !== exact && one.name.toLowerCase().indexOf(name) >= 0; }).map(row));
}

// The entry as it was is replaced by `next`, taken away without one, or is new. Answers both
// days, by when their entries ended.
function mended(state, entry, next) {
  var all = (state.before || []).concat(state.log || []).filter(function (one) { return !isEntry(one, entry) || !next; })
    .map(function (one) { return isEntry(one, entry) ? Object.assign({}, one, { void: true }) : one; }).concat(next || []);
  return all.sort(function (a, b) { return a.since - b.since; });
}

// What runs or is paused knows how long it was done, and when each stretch began.
function counted(one, minutes, less, more) {
  var parts = (one.parts || []).filter(function (since) { return since !== less; }).concat(more || []);
  if (one.spent !== undefined) return Object.assign({}, one, { spent: Math.max(0, one.spent + minutes), parts: parts });
  return Object.assign({}, one, { since: Math.min(one.began, one.since - minutes * MINUTE), parts: parts });
}

// ------------------------------------------------------------------ the time in the vault

// The note of a task has the time as well (`timeEntries`). What it does not know yet is
// { id, add: [[since, until]], drop: [since] } for each task: it is kept until it is written,
// and writing it twice changes nothing. Less than a minute is a slip.
function owe(owed, id, add, drop) {
  var one = owed.filter(function (other) { return other.id === id; })[0] || { id: id, add: [], drop: [] };
  // What is taken back and written again has changed.
  var more = one.add.filter(function (pair) { return drop.indexOf(pair[0]) < 0; }).concat(add.filter(function (pair) { return pair[1] - pair[0] >= MINUTE; }));
  var less = one.drop.concat(drop.filter(function (since) { return one.drop.indexOf(since) < 0; }));
  return owed.filter(function (other) { return other !== one; }).concat(more.length || less.length ? [{ id: id, add: more, drop: less }] : []);
}

// After `sent` was written; something may have come meanwhile.
function paid(owed, sent) {
  return owed.map(function (one) {
    if (one.id !== sent.id) return one;
    var add = one.add.filter(function (pair) { return !sent.add.some(function (other) { return other[0] === pair[0] && other[1] === pair[1]; }); });
    return { id: one.id, add: add, drop: one.drop.filter(function (since) { return sent.drop.indexOf(since) < 0 || add.some(function (pair) { return pair[0] === since; }); }) };
  }).filter(function (one) { return one.add.length + one.drop.length > 0; });
}

// The same for scripts/tasks.sh.
function owedWords(one) {
  function iso(at) { return new Date(at).toISOString(); }
  return one.drop.reduce(function (out, since) { return out.concat("drop", iso(since)); }, [])
    .concat(one.add.reduce(function (out, pair) { return out.concat("add", iso(pair[0]), iso(pair[1])); }, []));
}

// Each stretch of what is reset: today's, and those of a pause that lasted longer.
function stretches(one, state) {
  var going = [state.now].concat(state.paused).filter(function (other) { return other && same(other, one); });
  return going.reduce(function (out, other) { return out.concat(other.parts || []); }, [])
    .concat((state.log || []).filter(function (entry) { return !entry.void && isOf(entry, one); }).map(function (entry) { return entry.since; }))
    .filter(function (since, i, all) { return all.indexOf(since) === i; });
}

// How long it was done: as it runs, as it waits, or what today says.
function tracked(one, state, at) {
  if (state.now && same(state.now, one)) return elapsed(state.now, at);
  var waits = state.paused.filter(function (other) { return same(other, one); })[0];
  return waits ? waits.spent : (state.log || []).filter(function (entry) { return !entry.void && isOf(entry, one); })
    .reduce(function (sum, entry) { return sum + minutesOf(entry); }, 0);
}

// What going back to the start would change: { name, id, minutes, limit, status, running },
// or null when it is there already. `one` has a name and maybe an id.
function resetting(one, state, at) {
  var about = { name: one.name || one.title, id: one.id || "" };
  function find(list) { return (list || []).filter(function (other) { return same(other, { id: about.id, name: about.name }); })[0]; }
  var task = about.id ? state.tasks.filter(function (other) { return other.id === about.id; })[0] : null, over = task ? null : find(state.closed);
  var running = !!state.now && same(state.now, about), waits = find(state.paused), minutes = tracked(about, state, at);
  var status = over ? over.how : task && task.status === "in_progress" ? "in progress" : "";
  if (!minutes && !status && !running && !(waits && about.id)) return null;
  return { name: about.name, id: about.id, minutes: minutes, limit: running ? state.now.minutes : waits ? waits.minutes : 0, status: status, running: running };
}

// ------------------------------------------------------------------ reminders

// What there is to say now, and which minute it is about: { kind, moment }, or null. The
// same minute is only said once, so nothing has to be counted.
function due(state, at) {
  var minute = Math.floor(at / MINUTE), settings = state.settings;
  function every(kind, passed, step) { return passed < 0 ? null : { kind: kind, moment: minute - (step ? passed % step : passed) }; }
  if (state.now) return settings.every && state.now.minutes ? every("over", elapsed(state.now, at) - state.now.minutes, settings.every) : null;
  if (!state.present || state.quiet > at) return null;
  if (state.rest && settings.every) {
    var passed = elapsed(state.rest, at) - state.rest.minutes;
    if (passed < 60) return every("back", passed, settings.every);
  }
  return settings.ask ? every("ask", unnamed(state, at) - settings.ask, settings.ask) : null;
}

// The task whose name is in the title of the window in front, or null.
function guess(state) {
  var front = " " + String(state.front || "").toLowerCase().replace(/[^a-z0-9\u00c0-\uffff]+/g, " ") + " ", best = null, most = 0;
  state.paused.concat(order(state.tasks)).forEach(function (one) {
    var words = (one.title || one.name).toLowerCase().split(/[^a-z0-9\u00c0-\uffff]+/).filter(function (word) { return word.length > 3; });
    var found = words.filter(function (word) { return front.indexOf(" " + word + " ") >= 0; }).length;
    if (found > most && (found > 1 || words.length === 1) && found * 2 >= words.length) { best = one; most = found; }
  });
  return best;
}

// The small card below the bar: { kind, text, actions: [{ label, act }] }. The time is in the
// bar already. All of it can be clicked; the keyboard answers in the panel.
function card(kind, state, at) {
  if (kind === "over") {
    var over = elapsed(state.now, at) - state.now.minutes;
    return { kind: kind, text: over ? told(over) + " over" : "Time is up", actions: [{ label: "+10 min", act: "more" }, { label: "break", act: "break" }] };
  }
  if (kind === "back") {
    var next = state.paused[0];
    return { kind: kind, text: "Break is over", actions: (next ? [{ label: "go on", act: "resume" }] : []).concat([{ label: "+5 min", act: "rest" }]) };
  }
  var maybe = guess(state);
  return { kind: kind, text: maybe ? (maybe.title || maybe.name) + "?" : "Doing what?",
    actions: (maybe ? [{ label: "yes", act: "guess" }] : []).concat([{ label: "not working", act: "quiet" }]) };
}

// ------------------------------------------------------------------ the panel

function told(minutes) {
  return minutes < 60 ? minutes + " min" : length(minutes);
}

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
function span(word, at) {
  var today = new Date(at), left = (7 - today.getDay()) % 7;
  function lastOf(month) { return Math.round((new Date(today.getFullYear(), today.getMonth() + month + 1, 0) - new Date(today.getFullYear(), today.getMonth(), today.getDate())) / DAY); }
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
    var asked = span(only.word, at);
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

// The same for a task that is there already.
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

// A day without a word moves the day a task has; with both or none it is the last one.
function forTask(it, task) {
  return it.loose && task.scheduled && !task.due ? Object.assign({}, it, { scheduled: it.due, due: null }) : it;
}

// What was read from the line besides the name, in words.
function reading(typed, state, at) {
  var it = meaning(typed, state, at), out = [];
  if (it.kind === "find") {
    var only = it.only, day = only.word || (only.day === null ? "" : only.day ? dateText({ day: only.day, time: -1 }, at) : "today");
    var looked = only.projects.concat(only.tags.map(function (name) { return "#" + name; }), only.contexts.map(function (name) { return "@" + name; }), only.priority ? only.priority + " priority" : "", day).filter(Boolean).join(", ");
    return (looked ? ["only " + looked] : []).concat(it.minutes ? told(it.minutes) : []);
  }
  var goes = it.kind === "resume" && !state.now && state.paused[0];
  if (it.kind !== "task" && !goes) return out;
  var later = !goes && Compose.isLater(it, at), earlier = goes ? agoOn(goes, it, state, at) : later || it.span ? 0 : ago(it, state, at);
  if (earlier) out.push("since " + clock(at - earlier * MINUTE));
  if (it.minutes) out.push(told(it.minutes));
  if (goes) return out;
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

// The same for scripts/tasks.sh.
function details(it, at) {
  var out = [];
  function add(flag, value) { out.push(flag, String(value)); }
  if (it.due) add("--due", Compose.stamp(it.due, at));
  if (it.scheduled) add("--scheduled", Compose.stamp(it.scheduled, at));
  if (it.every) add("--recurrence", it.every);
  it.projects.forEach(function (name) { add("--project", name); });
  it.tags.forEach(function (name) { add("--tag", name); });
  it.contexts.forEach(function (name) { add("--context", name); });
  if (it.priority) add("--priority", it.priority);
  if (it.minutes) add("--duration", it.minutes);
  return out;
}

// More than a name and a time was said, so it is worth keeping.
function isForVault(it) {
  return !!it.due || !!it.scheduled || !!it.every || !!it.priority || it.projects.length + it.tags.length + it.contexts.length > 0;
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
    level || (task.priority && task.priority !== "none" ? task.priority + " priority" : ""), task.minutes ? length(task.minutes) : "", every,
    task.scheduled ? "scheduled " + dayWords(task.scheduled, at) : "", task.due ? "due " + dayWords(task.due, at) : "").filter(Boolean).join(" ");
  // A name with a day or a sign in it has to be quoted, and then has no quotes of its own.
  var names = [task.title, '"' + task.title + '"', '"' + task.title.replace(/"/g, "\u201d") + '"'];
  var lines = names.map(function (name) { return name + (details ? " " + details : "") + " "; });
  return lines.filter(function (line, i) { return changed(line, state, at).title === names[i].replace(/"/g, "").replace(/\s+/g, " ").trim(); })[0] || lines[2];
}

// What a changed line means for the task: { it, task (as it will be), flags (for
// scripts/tasks.sh), said (in words) }. `line` is what lineOf() made of it.
function changes(task, line, typed, state, at) {
  var before = changed(line, state, at), it = forTask(changed(typed, state, at), task), flags = [], said = [], next = Object.assign({}, task);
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
    said.push(it.minutes ? told(it.minutes) : "no limit");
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
  if (!task.id && isForVault(it)) said.push("to the vault");
  return { it: it, task: next, flags: flags, said: said };
}

// For a task that gets another day: that, and what else was said.
function moving(task, typed, at) {
  var it = forTask(typed, task), flags = [];
  if (it.due) flags.push("--due", Compose.stamp(it.due, at));
  if (it.scheduled) flags.push("--set-scheduled", Compose.stamp(it.scheduled, at));
  if (it.priority) flags.push("--set-priority", it.priority);
  if (it.minutes) flags.push("--duration", String(it.minutes));
  it.projects.forEach(function (name) { flags.push("--add-project", name); });
  it.tags.forEach(function (name) { flags.push("--add-tag", name); });
  it.contexts.forEach(function (name) { flags.push("--add-context", name); });
  return flags;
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

function resetRows(found, time) {
  var note = [found.minutes ? length(found.minutes, time) + " \u2192 " + length(0, time) : "", found.status ? found.status + " \u2192 " + (found.id ? "open" : "waiting") : "", found.running ? "stops" : ""];
  return [{ id: "yes", kind: "yes", label: "Yes, reset it", note: note.filter(Boolean).join(", "), mark: "", found: found }, { id: "no", kind: "no", label: "No, keep it", note: "", mark: "" }];
}

// The projects a "+word" can mean; choosing one types it.
function choices(it, typed) {
  return it.choices.names.map(function (name) {
    return { id: "project:" + name, kind: "project", label: name, note: "project", mark: "", it: it, type: String(typed).slice(0, it.choices.from) + "+" + Compose.slug(name) + " " };
  });
}

var SETTINGS = {
  every: { label: "Remind past the limit, every", type: "remind every " },
  ask: { label: "Ask what you do, after", type: "ask after " },
  limit: { label: "The limit when none is said", type: "usually " },
  time: { label: "How a time is written" }
};

function setText(name, value) {
  return name === "time" ? length(80, value) : value ? told(value) : "never";
}

// What the panel lists. `kind` says what Enter does with it (services/Modes.qml), `it` is
// what was read from the line.
function rows(state, typed, at) {
  var it = meaning(typed, state, at), now = state.now, ended = it.ended ? Math.max(now ? now.began : 0, at - it.ended * MINUTE) : 0, empty = !String(typed).trim(), out = [];
  function row(kind, label, note, more) {
    out.push(Object.assign({ id: kind, kind: kind, label: label, note: note || "", mark: "", it: it }, more || {}));
  }
  function setting(name, value) {
    row("set", SETTINGS[name].label, setText(name, state.settings[name]) + " \u2192 " + setText(name, value), { id: "set:" + name, it: { kind: "set", name: name, value: value } });
  }
  function isListed(one) { return state.paused.some(function (other) { return same(other, { id: one.id, name: one.title || one.name }); }) || now && same(now, { id: one.id, name: one.title || one.name }); }
  // What was done or cancelled, and is not there again.
  function closed() { return (state.closed || []).filter(function (one) { return !isListed(one) && !state.tasks.some(function (task) { return one.id && task.id === one.id; }); }); }
  function again(one) {
    var found = resetting(one, state, at);
    if (found) row("reset", found.name, [found.status, found.minutes ? length(found.minutes, state.settings.time) : ""].filter(Boolean).join(" \u00b7 "), { id: "reset:" + (found.id || found.name), mark: found.status === "done" ? "done" : "", found: found });
  }
  function running() {
    row("now", now.name, (isTimeOnly(now) ? "time only \u00b7 " : "") + spent(now, at, state.settings.time), { mark: "working", alert: isOver(now, at), task: now });
  }

  switch (it.kind) {
  case "more":
    row("more", told(it.minutes) + " more", "until " + clock(at + (Math.max(0, now.minutes - elapsed(now, at)) + it.minutes) * MINUTE));
    return out;
  case "earlier":
    var moved = sooner(now, it, state, at);
    row("earlier", it.minutes ? told(it.minutes) + " earlier" : "Since " + clock(moved.began), "since " + clock(moved.began) + " \u00b7 " + length(elapsed(moved, at), state.settings.time));
    return out;
  case "break":
    row("break", it.minutes ? "Break for " + told(it.minutes) : "Pause", it.line ? "next: " + it.line : it.minutes ? "until " + clock((ended || at) + it.minutes * MINUTE) : now && !ended ? now.name : "");
    if (ended && now) out[0].note = ["since " + clock(ended), length(elapsed(now, ended), state.settings.time) + " of " + now.name, it.line].filter(Boolean).join(" \u00b7 ");
    return out;
  case "resume":
    if (state.paused.length && !now) paused(state.paused[0]);
    return out;
  case "done":
    if (now) row("done", now.name, (ended ? "since " + clock(ended) + " \u00b7 " : "") + spent(now, ended || at, state.settings.time), { task: now, mark: "done" });
    return out;
  case "drop":
    if (now) row("drop", now.name, now.id ? "cancelled in the vault" : "forgotten", { task: now });
    return out;
  case "quiet":
    row("quiet", "Not working", "no questions until " + clock(at + it.minutes * MINUTE));
    return out;
  case "set":
    setting(it.name, it.value);
    return out;
  case "settings":
    Object.keys(SETTINGS).forEach(function (name) {
      // There are only two ways to write a time, so Enter takes the other one.
      if (name === "time") setting(name, state.settings.time === "clock" ? "words" : "clock");
      else row("setting", SETTINGS[name].label, setText(name, state.settings[name]), { id: "setting:" + name, type: SETTINGS[name].type });
    });
    return out;
  case "log":
    return stretchRows(state, at);
  case "resets":
    [now].concat(state.paused, state.tasks.filter(function (one) { return one.status === "in_progress" && !isListed(one); }), closed()).filter(Boolean).forEach(again);
    return out;
  case "park":
    row("park", it.title, "to the inbox");
    return out;
  }

  if (it.choices) return choices(it, typed);
  if (it.open) return ways(state, at);
  if (it.span) return recordRows(it, state, at);

  // Only a time was typed: that is about what runs.
  if (now && !it.title && it.minutes && it.kind === "task") {
    row("limit", now.name, "until " + clock(at + it.minutes * MINUTE), { mark: "working", task: now });
    return out;
  }

  var later = Compose.isLater(it, at), asked = isAsked(state, at), first = empty && asked ? guess(state) : null;
  var ends = it.minutes ? "until " + clock(at + it.minutes * MINUTE) : "";

  function paused(one) {
    // Said to be from before the pause: then it is since the pause.
    var earlier = agoOn(one, it, state, at), since = it.kind !== "resume" && it.ago > earlier ? "since " + clock(at - earlier * MINUTE) : "";
    row("paused", one.name, [one.line, since, isTimeOnly(one) ? "time only" : "", length(one.spent, state.settings.time)].filter(Boolean).join(" \u00b7 "), { id: "paused:" + (one.id || one.name), mark: "paused", task: one });
  }
  function task(one, note) {
    var late = daysUntil(one.day, at) < 0 && !!one.day;
    row(later ? "move" : "task", one.title, note || (later ? "\u2192 " + datesText(forTask(it, one), at) : ends || dayText(one.day, at)), { id: "task:" + one.id, mark: late && !later ? "needs" : "", task: one,
      others: it.only ? (one.projects || []).concat(one.tags || []).map(function (name) { return name.toLowerCase(); }) : [] });
  }

  // A new day is for what is in the vault, and a rhythm for something new.
  function shown(one) { return !it.only || fits(state.tasks.filter(function (task) { return task.id === one.id; })[0], it.only, at); }
  if (now && !later && shown(now)) running();
  if (!later) {
    if (first && first.spent !== undefined) paused(first);
    state.paused.filter(function (one) { return one !== first && shown(one); }).forEach(paused);
  }
  if (!it.every) {
    if (first && first.spent === undefined) task(first, "in front of you");
    order(state.tasks).forEach(function (one) { if (one !== first && (later || !isListed(one)) && shown(one)) task(one); });
  }

  if (it.only) return out;
  var name = it.title.toLowerCase();
  if (it.title && !out.some(function (one) { return one.label.toLowerCase() === name; })) {
    if (later) row("add", it.title, "new task, " + (it.every ? it.said : datesText(it, at)), { typed: true });
    // A last day does not say when to begin.
    if (!later || !it.scheduled) row("new", it.title, later ? "new task, start now" : [isForVault(it) ? "new task" : "time only", ends].filter(Boolean).join(", "), { typed: true });
  }
  // Finished by mistake: found by its name.
  if (it.title && !later) closed().forEach(again);
  return out;
}
