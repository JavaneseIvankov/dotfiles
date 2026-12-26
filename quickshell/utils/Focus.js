.pragma library
.import "Compose.js" as Compose

// The one thing you do now, what waits for you to go on with it, and the time of the day.
// What the panel makes of that is in FocusPanel.js. Pure: the time is always given. `state`
// in here is what services/Focus.qml knows: { now, paused, closed, rest, quiet, settings,
// tasks, projects, log, before, last, present, away, front }.
var MINUTE = 60000;
var HOUR = 60 * MINUTE;
var DAY = 24 * HOUR;
var PRIORITIES = ["highest", "high", "medium", "none", "low", "lowest"];
// In minutes: a reminder past the limit, the question what you do, and the limit when none
// was said, and how long you have to be gone to be asked about it. 0 is never. `time` is how a
// time is written: "words" (1h 20m) or "clock" (1:20). `watch`: ActivityWatch is used.
var DEFAULTS = { every: 10, ask: 20, away: 15, limit: 50, time: "words", watch: true };
// What was not tracked is worth a line from so many minutes on. Where nobody knows whether you
// were there, more than `LONGEST` is a night or a day off.
var GAP = 15, LONGEST = 180;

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

function told(minutes) {
  return minutes < 60 ? minutes + " min" : length(minutes);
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
function pausedFor(since, at) {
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

// "break until 14:20" as long as it lasts, or how long nothing has been done.
function breakText(rest, minutes, at, time) {
  return "break " + (rest && rest.minutes && !isOver(rest, at) ? until(rest) : length(minutes, time));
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
    else if (name === "watch") settings.watch = given !== false;
    else settings[name] = typeof given === "number" && given >= 0 && given <= 1440 ? Math.round(given) : DEFAULTS[name];
  }
  return {
    paused: (Array.isArray(kept.paused) ? kept.paused : []).filter(function (one) { return one && typeof one.name === "string" && one.name && one.at > at - 7 * DAY; })
      .map(function (one) { return { name: one.name, id: String(one.id || ""), path: String(one.path || ""), spent: Math.max(0, one.spent | 0), minutes: Math.max(0, one.minutes | 0), line: String(one.line || ""), at: one.at, vault: !!one.vault, parts: numbers(one.parts) }; }),
    closed: (Array.isArray(kept.closed) ? kept.closed : []).filter(function (one) { return one && typeof one.name === "string" && one.name && one.at > at - 7 * DAY; })
      .map(function (one) { return Object.assign({ name: one.name, id: String(one.id || ""), how: one.how === "cancelled" ? "cancelled" : "done", at: one.at },
        one.spent >= 0 ? { path: String(one.path || ""), line: String(one.line || ""), spent: one.spent | 0, minutes: Math.max(0, one.minutes | 0), vault: !!one.vault, parts: numbers(one.parts) } : {}); }),
    rest: kept.rest && kept.rest.since > 0 && kept.rest.minutes > 0 ? { since: kept.rest.since, minutes: kept.rest.minutes } : null,
    quiet: kept.quiet > at && kept.quiet < at + DAY ? kept.quiet : 0,
    settings: settings,
    owed: (Array.isArray(kept.owed) ? kept.owed : []).filter(function (one) { return one && one.id && typeof one.id === "string"; })
      .map(function (one) { return { id: one.id, add: (Array.isArray(one.add) ? one.add : []).filter(function (pair) { return numbers(pair).length === 2; }), drop: numbers(one.drop) }; })
  };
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

// Long enough to be asked.
function isAsked(state, at) {
  return state.settings.ask > 0 && unnamed(state, at) >= state.settings.ask;
}

// When the last thing that counts was over: nothing begins before that. What was taken back
// leaves its time free.
function noted(state) {
  return [state.last].concat(state.before || [], state.log || []).reduce(function (most, one) { return one && !one.void && one.until > most ? one.until : most; }, 0);
}

// How long ago it began: now, unless something else is said.
function ago(it, state, at) {
  return it.ago ? Math.min(it.ago, elapsed({ since: noted(state) }, at)) : 0;
}

// What it most likely was, to be chosen (`Super+S`) and never taken for granted: since you are
// here, and for what waits (`one`) not from before that. 0 when there is nothing to guess.
function offered(state, at, one) {
  var guess = isAsked(state, at) ? Math.min(180, ago({ ago: unnamed(state, at) }, state, at)) : 0;
  return one && one.spent !== undefined ? Math.min(guess, elapsed({ since: one.at }, at)) : guess;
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
  var began = wanted > now.began ? wanted : Math.min(now.began, Math.max(wanted, noted(state)));
  return Object.assign({}, now, { began: began, since: now.since + began - now.began });
}

// Done or cancelled lately, the newest first, so that it can be opened again. `was`: how it
// would wait now, with its time.
function closing(one, how, closed, at, was) {
  return [Object.assign({}, was, { name: one.name, id: one.id || "", how: how, at: at })].concat(closed.filter(function (other) { return !isOf(other, { id: one.id || "", name: one.name }); })).slice(0, 20);
}

// Opened again: it waits as it would have since it was closed, or null when it never ran.
function reopened(one, state, at) {
  var spent = tracked(one, state, at);
  return !spent && one.id ? null : { name: one.name, id: one.id || "", path: one.path || "", spent: spent, minutes: one.minutes || 0, line: one.line || "", at: one.at, vault: !!one.vault, parts: one.parts || stretches(one, state) };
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

// Time nothing was chosen for, since the first thing of the day: spans, the oldest first.
// `known` is what ActivityWatch says, [{ since, until, here }], or null. Then only the time you
// were here counts, also from before that first thing; going to the door is no end of it. When
// it says nothing between two times it does know, the laptop slept or was off.
function gaps(state, at, known) {
  var start = Math.floor((at - DAY / 2) / HOUR) * HOUR; // the same for an hour, so that rows stay what they are
  var entries = (state.before || []).filter(function (one) { return one.until > start; }).concat(state.log || []);
  // What was taken back has a line of its own.
  var taken = entries.map(function (one) { return { name: one.name, since: one.since, until: one.until }; });
  var first = taken.concat(state.now ? [{ since: state.now.began }] : []).reduce(function (least, one) { return Math.min(least, one.since); }, at);
  var heard = (known || []).reduce(function (all, one) { return { since: Math.min(all.since, one.since), until: Math.max(all.until, one.until) }; }, { since: at, until: 0 });
  if (at - heard.until < 10 * MINUTE) heard.until = at;
  var here = (known || []).filter(function (one) { return one.here; }).concat(state.present ? [{ since: state.present, until: at }] : []);
  // Where nobody knows: hours without a word were most likely no work, unless you are still here.
  function likely(since, until) {
    if (since < first) return [];
    if (until - since <= LONGEST * MINUTE) return [{ since: since, until: until }];
    return until === at && state.present ? [{ since: Math.max(state.present, since), until: at }] : [];
  }
  return free({ since: known ? Math.min(first, start) : first, until: at }, { log: taken, now: state.now }, at).reduce(function (out, part) {
    var from = Math.max(part.since, heard.since), to = Math.min(part.until, heard.until);
    var found = to <= from ? likely(part.since, part.until) : likely(part.since, from).concat(likely(to, part.until),
      here.map(function (one) { return { since: Math.max(one.since, part.since), until: Math.min(one.until, part.until) }; }));
    return out.concat(found.filter(function (one) { return one.until > one.since; }).sort(function (a, b) { return a.since - b.since; }).reduce(function (parts, one) {
      var last = parts[parts.length - 1];
      if (last && one.since - last.until < 10 * MINUTE) last.until = Math.max(last.until, one.until);
      else parts.push({ since: one.since, until: one.until });
      return parts;
    }, []));
  }, []).filter(function (one) { return minutesOf(one) >= GAP; });
}

function sum(parts) {
  return parts.reduce(function (minutes, one) { return minutes + minutesOf(one); }, 0);
}

// The entry as it was is replaced by `next`, taken away without one, or is new. Answers both
// days, by when their entries ended.
function mended(state, entry, next) {
  var all = (state.before || []).concat(state.log || []).filter(function (one) { return !isEntry(one, entry) || !next; })
    .map(function (one) { return isEntry(one, entry) ? Object.assign({}, one, { void: true }) : one; }).concat(next || []);
  return all.sort(function (a, b) { return a.since - b.since; });
}

// What runs or is paused knows how long it was done, and when each stretch began. What was
// taken away (`less`) and never counted for it changes nothing.
function counted(one, minutes, less, more) {
  if (less && (one.parts || []).indexOf(less) < 0) return one;
  var parts = (one.parts || []).filter(function (since) { return since !== less; }).concat(more || []);
  if (one.spent !== undefined) return Object.assign({}, one, { spent: Math.max(0, one.spent + minutes), parts: parts });
  return Object.assign({}, one, { since: Math.min(one.began, one.since - minutes * MINUTE), parts: parts });
}

// What the notes of the tasks need to hear when the days `from` become `to`: { id, add, drop }.
function turned(from, to) {
  function left(some, others) { return some.filter(function (one) { return one.id && !one.void && !others.some(function (other) { return other.id === one.id && !other.void && isEntry(one, other); }); }); }
  return left(from, to).map(function (one) { return { id: one.id, add: [], drop: [one.since] }; })
    .concat(left(to, from).map(function (one) { return { id: one.id, add: [[one.since, one.until]], drop: [one.since] }; }));
}

// ------------------------------------------------------------------ taking back

// How it was at `was`, when what ran then stopped at `from` and goes on at `to`: with the time
// it had, because what passed between was no work.
function interrupted(was, from, to) {
  var now = was.now, since = Math.max(now.began, noted({ log: was.days })), ran = from > since;
  return Object.assign({}, was, { away: null,
    now: Object.assign({}, now, { since: to - elapsed(now, from) * MINUTE, began: to, parts: (now.parts || []).concat(ran ? since : []).slice(-50) }),
    days: was.days.concat(ran ? [Object.assign({ name: now.name, id: now.id, since: since, until: from, done: false }, now.vault ? { vault: true } : {})] : []) });
}

// `steps` is how it was before each of the last things that were done, the newest last:
// { label, name, at, goesOn (what ran was not stopped by it), now, days, … }, see snapshot() in
// services/Focus.qml. Without the newest: `was`, how it is then, and `left`, what can still be
// taken back after it.
function takenBack(steps, at) {
  var was = steps[steps.length - 1], left = steps.slice(0, -1);
  if (!was.now || was.goesOn || at - was.at < MINUTE) return { was: was, left: left };
  // The earlier ones that stopped nothing know the same thing running, and it has that gap too.
  for (var i = left.length - 1; i >= 0 && left[i].goesOn && left[i].now; i--) left[i] = interrupted(left[i], was.at, at);
  return { was: interrupted(was, was.at, at), left: left };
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
  var going = [state.now].concat(state.paused, state.closed || []).filter(function (other) { return other && same(other, one); });
  return going.reduce(function (out, other) { return out.concat(other.parts || []); }, [])
    .concat((state.log || []).filter(function (entry) { return !entry.void && isOf(entry, one); }).map(function (entry) { return entry.since; }))
    .filter(function (since, i, all) { return all.indexOf(since) === i; });
}

// How long it was done: as it runs, as it waits or waited, or what today says.
function tracked(one, state, at) {
  if (state.now && same(state.now, one)) return elapsed(state.now, at);
  var waits = state.paused.concat((state.closed || []).filter(function (other) { return other.spent !== undefined; })).filter(function (other) { return same(other, one); })[0];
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

// When you went away from what still runs, { since, until }, as long as that is worth asking:
// it is about the last time, for an hour after it, and no answer changes nothing. On battery
// the laptop fell asleep meanwhile (`slept`) and that ended it, which was later than you left.
function left(state, at) {
  var away = state.away, last = state.last, next = state.paused[0], began = 0;
  if (!away || !state.settings.away || at - away.until >= 60 * MINUTE) return null;
  if (state.now) began = state.now.began;
  else if (last && !last.void && last.until === state.slept && last.until - away.since >= MINUTE && next && isOf(last, next) && !isAsked(state, at)) began = last.since;
  return began && away.since - began >= MINUTE ? away : null;
}

// You are back, and were gone since then. Being here for a moment meanwhile was no coming back,
// unless it was answered: then there is no `away` any more.
function back(away, since, settings, at) {
  if (!settings.away || elapsed({ since: since }, at) < settings.away) return away;
  return { since: away && since - away.until < settings.away * MINUTE ? away.since : since, until: at };
}

// What there is to say now, and which minute it is about: { kind, moment }, or null. The
// same minute is only said once, so nothing has to be counted.
function reminder(state, at) {
  var minute = Math.floor(at / MINUTE), settings = state.settings;
  function every(kind, passed, step) { return passed < 0 ? null : { kind: kind, moment: minute - (step ? passed % step : passed) }; }
  var gone = left(state, at), since = gone ? elapsed({ since: gone.until }, at) : 0;
  if (gone && since < 5) return every("away", since, 0);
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
  if (kind === "away") return { kind: kind, text: "Away since " + clock(state.away.since), actions: [{ label: "pause then", act: "left" }, { label: "keep it", act: "keep" }] };
  if (kind === "over") {
    var over = elapsed(state.now, at) - state.now.minutes;
    return { kind: kind, text: over ? told(over) + " over" : "Time is up", actions: [{ label: "+10 min", act: "more" }, { label: "break 10m", act: "break" }] };
  }
  if (kind === "back") {
    var next = state.paused[0];
    return { kind: kind, text: "Break is over", actions: (next ? [{ label: "go on", act: "resume" }] : []).concat([{ label: "+5 min", act: "rest" }]) };
  }
  var maybe = guess(state);
  return { kind: kind, text: maybe ? (maybe.title || maybe.name) + "?" : "Doing what?",
    actions: (maybe ? [{ label: "start now", act: "guess" }, { label: "since " + clock(at - offered(state, at, maybe) * MINUTE), act: "since" }] : []).concat([{ label: "not working", act: "quiet" }]) };
}

// ------------------------------------------------------------------ what scripts/tasks.sh is told

// A day without a word moves the day a task has; with both or none it is the last one.
function forTask(it, task) {
  return it.loose && task.scheduled && !task.due ? Object.assign({}, it, { scheduled: it.due, due: null }) : it;
}

// What was read from the line, for a new task.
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

// The options that take back what `flags` did to `task`, which is as it was before.
function reverting(task, flags) {
  var out = [];
  // A day alone would keep the time it has now.
  function day(was, set, clear, to) {
    if (was) out.push(set, was + (was.length === 10 && to.length > 10 ? "T" : ""));
    else out.push(clear);
  }
  for (var i = 0; i < flags.length; i++) {
    var flag = flags[i], value = /=|^--clear-/.test(flag) ? "" : flags[++i], list = /^--(add|remove)-(.+)$/.exec(flag);
    if (/^--set-title=/.test(flag)) out.push("--set-title=" + task.title);
    else if (/^--(clear-)?due$/.test(flag)) day(task.due, "--due", "--clear-due", value);
    else if (/^--(set|clear)-scheduled$/.test(flag)) day(task.scheduled, "--set-scheduled", "--clear-scheduled", value);
    else if (/recurrence$/.test(flag)) out = out.concat(task.every ? ["--recurrence", task.every] : "--clear-recurrence");
    else if (/duration$/.test(flag)) out = out.concat(task.minutes ? ["--duration", String(task.minutes)] : "--clear-duration");
    else if (flag === "--set-priority") out.push(flag, task.priority || "none");
    // It may have had that already.
    else if (list && (list[1] === "remove" || (task[list[2] + "s"] || []).indexOf(value) < 0)) out.push("--" + (list[1] === "add" ? "remove" : "add") + "-" + list[2], value);
  }
  return out;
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
