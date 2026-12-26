.pragma library
.import "vendor/chrono.js" as Dates

// What a typed line means, in English. Pure: the time is always given. Symbols and words
// follow the TaskNotes plugin (`+project`, `#tag`, `@context`, "due", "every"), and dates are
// read by the library it uses; a length, a start and the short orders are ours.
//
// A line is either one order as a whole ("+10m", "break: fix figure 3") or a name with
// details. Details are only read at the end, symbols anywhere, "quoted" text never: so a
// name may have a day or a number in it. `marks` says what was read, for all to see.
var DAYS = [["sun", "sunday"], ["mon", "monday"], ["tue", "tues", "tuesday"], ["wed", "wednesday"], ["thu", "thurs", "thursday"], ["fri", "friday"], ["sat", "saturday"]];
var UNITS = { day: ["day", "days"], week: ["week", "weeks"], month: ["month", "months"], year: ["year", "years"] };
var ENGLISH = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

function any(words) {
  return [].concat.apply([], words).sort(function (a, b) { return b.length - a.length; }).join("|");
}

function indexIn(lists, word) {
  for (var i = 0; i < lists.length; i++) if (lists[i].indexOf(word) >= 0) return i;
  return -1;
}

var LONG = "\\d+(?:[.,]\\d+)?h(?:\\d+m?| \\d+ ?(?:minutes|min|m))?|\\d+ ?(?:minutes|minute|mins|min|m)|\\d+(?:[.,]\\d+)? ?(?:hours|hour|hrs|hr)(?: \\d+ ?(?:minutes|min|m))?";
var HOUR = "\\d{1,2}[:.]\\d\\d(?: ?(?:am|pm))?|\\d{1,2} ?(?:am|pm)|noon|midnight";
var SPOKEN = "\\d{1,2}"; // only after "at"
var CLOCK = "\\d{1,2}:\\d\\d(?: ?(?:am|pm))?|\\d{1,2} ?(?:am|pm)"; // after "-", where a number alone is a name
var SOON = "today|tonight|tomorrow|tmrw?";
// Which of the two days it is. Without a word it is the last one, `due`.
var DUE = "due (?:on |by )?|deadline |must be done by |by |before ";
var PLANNED = "scheduled? (?:for |on )?|start(?:s|ing)? (?:on )?|begin (?:on )?|on ";
var EVERY = "(?:every|each) (?:(\\d+) )?(" + any([UNITS.day, UNITS.week, UNITS.month, UNITS.year, ["weekday"]].concat(DAYS)) + ")";

function minutes(text) {
  var t = String(text).toLowerCase().replace(",", ".");
  var both = /^(\d+) ?(?:h|hours?|hrs?) ?(\d+) ?(?:m|min|minutes)?$/.exec(t);
  if (both) return both[1] * 60 + Number(both[2]);
  return Math.round(parseFloat(t) * (/h/.test(t) ? 60 : 1));
}

// Minutes since midnight, or -1.
function hour(text) {
  var t = String(text).trim().toLowerCase(), parts = /^(\d{1,2})(?:[:.](\d\d))? ?(am|pm)?$/.exec(t);
  if (t === "noon" || t === "midnight") return t === "noon" ? 720 : 0;
  if (!parts) return -1;
  var h = Number(parts[1]), m = Number(parts[2] || 0), part = h > 12 ? "" : parts[3];
  if (h > 23 || m > 59) return -1;
  if (part) h = h % 12 + (part === "pm" ? 12 : 0);
  return h * 60 + m;
}

// How long ago it was that time, the last time it was: "2:20" is twice a day, "14:20", "02:20"
// and "2:20pm" once. -1 when that is more than twelve hours, which nobody means.
function passed(text, clock) {
  var said = hour(text), twice = /^[1-9]:|^1[0-2]:/.test(text) && !/m$/i.test(text);
  if (said < 0) return -1;
  var ago = (clock - said + 1440) % (twice ? 720 : 1440);
  return ago <= 720 ? ago : -1;
}

// How long it still is until that time, the same way, or -1 when that is more than `most`.
function ahead(text, clock, most) {
  var said = hour(text), left = (said - clock + 1440) % (/^([1-9]|1[0-2])([:.]|$)/.test(text) && !/m$/i.test(text) ? 720 : 1440);
  return said < 0 || !left || left > most ? -1 : left;
}

// From one time to another: "13:00-14:00", "1pm - 2pm", and "1-2pm".
var SPAN = "(?:(" + CLOCK + ") ?[-\u2013] ?(" + CLOCK + ")|(\\d{1,2})[-\u2013](\\d{1,2}(?::\\d\\d)? ?(?:am|pm)))";

// Each moment around `about` that a time can be, the oldest first. "2:20" is twice a day, and
// `other` when it is the second one, 14:20. `beside` is the time next to it.
function moments(text, about, beside) {
  var said = hour(text), day = new Date(about), out = [];
  if (said < 0) return out;
  [-1, 0, 1].forEach(function (more) {
    (isTwice(text, beside) ? [said, (said + 720) % 1440] : [said]).forEach(function (minute, i) {
      out.push({ at: new Date(day.getFullYear(), day.getMonth(), day.getDate() + more, 0, minute).getTime(), other: i > 0 });
    });
  });
  return out.sort(function (a, b) { return a.at - b.at; });
}

// "10:30" is not, beside "20:00" or "09:00".
function isTwice(text, beside) {
  return !/m$/i.test(text) && (/^[1-9](:|$)/.test(text) || /^1[0-2](:|$)/.test(text) && !/^(0\d|1[3-9]|2\d):/.test(beside));
}

// Whether that is one stretch: at most `most` long. "11:00-1:00" is until 13:00, but
// "11:00-10:30" is a slip and not until 22:30.
function isStretch(since, until, most) {
  var long = until.at - since.at;
  return long > 0 && long <= (since.other || until.other ? Math.min(most, 8 * 3600000) : most);
}

// As two moments { since, until }, or null: the last time that was, twelve hours ago at most.
function span(from, to, at) {
  var until = moments(to, at, from).filter(function (one) { return one.at <= at && at - one.at <= 43200000; }).pop();
  var since = until && moments(from, until.at, to).filter(function (one) { return isStretch(one, until, 43200000); }).pop();
  return since ? { since: since.at, until: until.at } : null;
}

// The same for something that is there already (`near`) and gets another time: { span, why }.
// It is the one closest to when it was. When that is not over yet it is refused, and not taken
// for the day before: only another time of its own day can be meant as well, and not by "2:20".
function moved(from, to, at, near) {
  var most = Math.max(43200000, near.until - near.since + 60000), first = hour(from), last = hour(to), all = [];
  if (first < 0 || last < 0) return null;
  function off(one) { return Math.abs(one.since - near.since) + Math.abs(one.until - near.until); }
  function day(moment) { return new Date(moment).toDateString(); }
  moments(from, near.since, to).forEach(function (since) {
    moments(to, near.until, from).forEach(function (until) { if (isStretch(since, until, most)) all.push({ since: since.at, until: until.at }); });
  });
  all.sort(function (a, b) { return off(a) - off(b); });
  var best = all[0], over = best && best.until > at && !isTwice(from, to) && !isTwice(to, from) ? all.filter(function (one) { return one.until <= at && day(one.since) === day(near.since); })[0] : best;
  if (over && over.until <= at) return { span: over, why: "" };
  return { span: null, why: last <= first && first - last < 720 ? to + " is not after " + from : best ? to + " is still to come" : "that is more than 12 hours" };
}

// A stretch of the day as a line that can be changed: "thesis 13:00-14:00". All before the
// times is its name, or without that all after them. What still says the same keeps its
// seconds. Without a `span` it says `why`.
function stretch(line, at, near) {
  var found = new RegExp("^(.*?)\\s+" + SPAN + "\\s*$", "i").exec(line), first = found ? null : new RegExp("^(\\s*)" + SPAN + "(?=\\s|$)(.*)$", "i").exec(line);
  if (first) found = first;
  var it = found && moved(found[2] || found[4], found[3] || found[5], at, near);
  if (!it) return null;
  if (it.span) ["since", "until"].forEach(function (name) { if (Math.floor(near[name] / 60000) === Math.floor(it.span[name] / 60000)) it.span[name] = near[name]; });
  if (first) return { title: first[6].replace(/\s+/g, " ").trim(), span: it.span, why: it.why, marks: [[first[1].length, line.length - first[6].length]] };
  var start = line.length - line.replace(new RegExp("\\s+" + SPAN + "\\s*$", "i"), "").length;
  return { title: found[1].replace(/\s+/g, " ").trim(), span: it.span, why: it.why, marks: [[line.length - start + 1, line.replace(/\s+$/, "").length]] };
}

function midnight(at) {
  var date = new Date(at);
  return new Date(date.getFullYear(), date.getMonth(), date.getDate());
}

// "next friday 2pm" as a whole -> { day (from today, or null when only a time is said), time },
// or null. The library finds a date in nearly everything ("the money" is next month), so here
// is what does not count. `past`: a day that is over does.
var seen = {}, many = 0;
function when(text, at, past) {
  var key = (past ? "<" : "") + Math.floor(at / 60000) + " " + text;
  if (seen[key] === undefined) {
    if (++many > 300) { seen = {}; many = 1; }
    seen[key] = dated(text.toLowerCase(), at, past);
    if (!seen[key] && /^(at )?the /i.test(text)) seen[key] = dated(text.toLowerCase().replace(/^(at )?the /, ""), at, past);
  }
  return seen[key];
}

function dated(text, at, past) {
  var asked = /^day (after|before) /.test(text) ? "the " + text : text;
  // 3/1 is in January, but "jan 28" is a day and not a year.
  var all = Dates.Chrono[/\d\/\d/.test(text) ? "GB" : "casual"].parse(asked, new Date(at), { forwardDate: true }), start = all.length === 1 ? all[0].start : null;
  if (!start || all[0].end || all[0].text.length !== asked.length) return null;
  var date = start.date(), day = Math.round((midnight(date.getTime()) - midnight(at)) / 86400000);
  var has = {};
  ["weekday", "day", "month", "year", "hour", "meridiem"].forEach(function (name) { has[name] = start.isCertain(name); });
  var counted = all[0].tags().has("result/relativeDate");
  if (counted ? !/\b(in|within|next|after|later|from|end|ago|before)\b/.test(text) // "10 minutes", "a day"
    : /^now$|^this (week|month|year)$|^(on )?(last|past) (?!day)/.test(text)) return null;
  if (!counted && !has.day && !has.weekday && !has.hour && has.month) return null; // "may"
  if (!counted && has.weekday && has.day && /\b(today|tomorrow|tmrw?|tonight)\b/.test(text)) return null; // "monday tomorrow" is two
  if (has.hour && !has.meridiem && !/[:.]\d|\bat\b|clock|noon|midnight/.test(text)) return null; // "12 friday"
  if (day < 0 && !past) return null;
  var only = has.hour && !has.day && !has.weekday; // no day was said
  return { day: only ? null : day, time: has.hour ? date.getHours() * 60 + date.getMinutes() : -1 };
}

// ------------------------------------------------------------------ one order

function commandOf(line, known) {
  var t = line.trim(), found;
  // After an order a number alone is in minutes, and it may be said in full.
  var SO_LONG = "(?:for )?(" + LONG + "|\\d{1,3})", BREAK = "(?:break|rest|pause|stop)", NOTE = "(?: ?:(?!\\d) *(.*))?"; // "break 15:30" is a time
  // Over since a while already: "done -20m", "done 20m ago", "pause since 14:20: figure 3".
  var cut = new RegExp("^(" + BREAK + "(?: (?:for )?(?:" + LONG + "|\\d{1,3}))?|done|finished|drop|cancel) (?:-(" + LONG + "|" + CLOCK + ")|(?:since|from) (" + CLOCK + ")|(" + LONG + ") ago)( ?:(?!\\d).*)?$", "i").exec(t);
  if (cut) {
    var from = cut[2] || cut[3] || cut[4];
    var over = commandOf(cut[1] + (cut[5] || ""), known), ended = new RegExp("^(?:" + LONG + ")$", "i").test(from) ? minutes(from) : passed(from, known.clock);
    return over && ended >= 0 ? Object.assign(over, { ended: ended }) : null;
  }
  function is(pattern) { return (found = new RegExp("^(?:" + pattern + ")$", "i").exec(t)); }
  function amount(text) { return /^(off|never)$/i.test(text) ? 0 : /^\d+$/.test(text) ? Number(text) : minutes(text); }
  var SOME = "(" + LONG + "|\\d{1,3}|off|never)";
  if (known.running && is("\\+ ?(" + LONG + "|\\d+)?")) return { kind: "more", minutes: found[1] ? minutes(found[1]) : 10 };
  if (known.running && is("(?:add|extend)(?: by)? (" + LONG + ")|(" + LONG + ") more")) return { kind: "more", minutes: minutes(found[1] || found[2]) };
  if (known.running && is("-(" + LONG + "|\\d+)?")) return { kind: "earlier", minutes: found[1] ? minutes(found[1]) : 10, ago: 0 };
  if (known.running && is("-(" + CLOCK + ")") && passed(found[1], known.clock) >= 0) return { kind: "earlier", minutes: 0, ago: passed(found[1], known.clock) };
  if (is(BREAK + "(?: " + SO_LONG + ")?" + NOTE))
    return { kind: "break", minutes: found[1] ? minutes(found[1]) : 0, line: (found[2] || "").trim() };
  if (is(BREAK + " (?:until|till) (" + HOUR + "|" + SPOKEN + ")" + NOTE) && ahead(found[1], known.clock, 960) > 0)
    return { kind: "break", minutes: ahead(found[1], known.clock, 960), line: (found[2] || "").trim() };
  if (is("resume|continue|go on")) return { kind: "resume" };
  if (is("done|finished")) return { kind: "done" };
  if (is("drop|cancel")) return { kind: "drop" };
  if (is("(?:not working|off)(?: " + SO_LONG + ")?")) return { kind: "quiet", minutes: found[1] ? minutes(found[1]) : 60 };
  if (is("(?:not working|off) (?:until|till) (" + HOUR + "|" + SPOKEN + ")") && ahead(found[1], known.clock, 1440) > 0) return { kind: "quiet", minutes: ahead(found[1], known.clock, 1440) };
  if (is("remind(?: me)?(?: every)? " + SOME)) return { kind: "set", name: "every", value: amount(found[1]) };
  if (is("ask(?: me)?(?: after| every)? " + SOME)) return { kind: "set", name: "ask", value: amount(found[1]) };
  if (is("(?:default|usually) " + SOME)) return { kind: "set", name: "limit", value: amount(found[1]) };
  if (is("away after " + SOME)) return { kind: "set", name: "away", value: amount(found[1]) };
  if (is("activitywatch (on|off)")) return { kind: "set", name: "watch", value: found[1].toLowerCase() === "on" };
  // Shown by an example: "time format 1:20", "time format 42m".
  if (is("time format(?: as)? (?:(\\d{1,2}:\\d\\d|h{1,2}:mm)|" + LONG + "|h{1,2} ?mm?)")) return { kind: "set", name: "time", value: found[1] ? "clock" : "words" };
  if (is("settings")) return { kind: "settings" };
  if (is("reset")) return { kind: "resets" };
  if (is("log")) return { kind: "log" };
  if (is("(?:>|(?:park|note):) *(.+)")) return { kind: "park", title: found[1].trim() };
  return null;
}

// ------------------------------------------------------------------ projects

function plain(name) {
  return String(name).toLowerCase().replace(/[^a-z0-9\u00c0-\uffff]+/g, "");
}

function slug(name) {
  return String(name).toLowerCase().replace(/[^a-z0-9\u00c0-\uffff]+/g, "-").replace(/^-|-$/g, "");
}

// The projects a word can stand for: only the one with that name, or all that have it in it.
function projectsLike(word, projects) {
  var wanted = plain(word);
  var same = projects.filter(function (name) { return plain(name) === wanted; });
  if (same.length) return same.slice(0, 1);
  var starts = projects.filter(function (name) { return wanted && plain(name).indexOf(wanted) === 0; });
  return starts.concat(projects.filter(function (name) { return starts.indexOf(name) < 0 && plain(name).indexOf(wanted) >= 0; }));
}

// ------------------------------------------------------------------ the line

function blank(length, mark) {
  return Array(length + 1).join(mark);
}

// `known`: { projects: [names], running: something is being done, task: the line is a task
// that is there already, so it is no order, has not begun, and may be late }.
// `due` and `scheduled` are { day (from today), time (minutes since midnight, or -1) } or
// null. A day without a word for which of them is `due`, and `loose` says so.
function compose(line, at, known) {
  line = String(line);
  var date = new Date(at), clock = date.getHours() * 60 + date.getMinutes(), weekday = -1;
  known = { projects: (known && known.projects) || [], running: !!(known && known.running), task: !!(known && known.task), plain: !!(known && known.plain), clock: clock };
  var command = known.task ? null : commandOf(line, known);
  if (command) {
    command.marks = [[0, line.length]];
    return command;
  }
  // "go on from 14:20", "go on now", "go on 25m". With anything else it is a name.
  var rest = known.task ? null : /^\s*(?:resume|continue|go on)\s+(.+)$/i.exec(line), how = rest ? compose(rest[1].replace(/^(?:for )?(\d{1,3})\s*$/i, "$1m"), at, { projects: known.projects }) : null;
  if (how && how.kind === "task" && !how.title && (how.ago || how.fresh || how.minutes) && !how.due && !how.scheduled && !how.every && !how.choices
    && !how.priority && !(how.projects.length + how.tags.length + how.contexts.length))
    return { kind: "resume", minutes: how.minutes, ago: how.ago, fresh: how.fresh, marks: [[0, line.length]] };
  var out = { kind: "task", title: "", minutes: 0, ago: 0, fresh: false, due: null, scheduled: null, loose: false, span: null, every: "", said: "", projects: [], tags: [], contexts: [],
    priority: "", choices: null, marks: [] };
  // Same length as the line, with what must not be read (again) blanked out.
  var left = line.replace(/"[^"]*("|$)/g, function (all) { return blank(all.length, "\u0001"); });

  // `use` returns false for "no, that is not it" and "keep" for what stays in the name.
  function take(pattern, use) {
    var found = new RegExp(pattern, "i").exec(left);
    var verdict = found ? use(found) : false;
    if (verdict === false) return false;
    var start = found.index + found[1].length, end = found.index + found[0].replace(/\s+$/, "").length;
    if (verdict !== "keep") out.marks.push([start, end]);
    left = left.slice(0, start) + blank(end - start, " ") + left.slice(end);
    return true;
  }

  while (take("(^|\\s)\\+(\\[\\[[^\\]]+\\]\\]|[^\\s\\d+][^\\s+]*|(?=$))", function (f) {
    var like = f[2] ? projectsLike(f[2], known.projects) : known.projects;
    if (f[2] && like.length === 1) { out.projects.push(like[0]); return; }
    // Still being typed: these can be meant.
    if (f.index + f[0].length === line.length && like.length) out.choices = { from: f.index + f[1].length, names: like };
    if (!f[2]) return false;
    return "keep";
  })) { }
  while (take("(^|\\s)#([^\\s#]+)", function (f) { out.tags.push(f[2]); })) { }
  while (take("(^|\\s)@([^\\s@]+)", function (f) { out.contexts.push(f[2]); })) { }
  take("(^|\\s)(!!?)(?=\\s|$)", function (f) { out.priority = f[2] === "!!" ? "highest" : "high"; });

  // Read from the end: the days that were found, and a time that waits for its day.
  var dates = [], alone = -1;
  function kindOf(word) { return !word ? "" : new RegExp("^(?:" + DUE + ")", "i").test(word) ? "due" : "scheduled"; }
  function isTaken(kind) { return dates.length > 1 || dates.some(function (one) { return one.kind === kind; }); }
  function soonest(time) { return { day: time > clock ? 0 : 1, time: time }; }
  // As much of the end as is one date: "due friday 2pm" before "friday 2pm" before "2pm".
  function day() {
    var line = left.replace(/\s+$/, ""), starts = [], word = /(^|\s)(?=\S)/g, found;
    while ((found = word.exec(line))) { starts.push(found.index + found[1].length); word.lastIndex = found.index + 1; }
    return starts.slice(-8).some(function (start) {
      var text = line.slice(start), said = new RegExp("^(?:" + DUE + "|" + PLANNED + ")", "i").exec(text);
      if (/\s\s|\u0001/.test(text) || /\b(last|past)\s$/i.test(line.slice(0, start))) return false;
      // What has been is no last day: "since 15:20", "started at 2pm", "an hour ago". But
      // "get started tomorrow" is one.
      if (!known.task && (/\bsince( this| last)?( at)?\s$/i.test(line.slice(0, start)) || /\bago$/i.test(text)
        || /\bstarted( at)?\s$/i.test(line.slice(0, start)) && (when(text, at, true) || {}).day === null)) return false;
      return !!said && read(start, kindOf(said[0]), text.slice(said[0].length)) || read(start, "", text);
    });
  }
  function read(start, kind, text) {
    var it = text ? when(text, at, known.task) : null;
    if (!it || !(it.day === null ? time(kind, it.time) : dates.length < 2 && !isTaken(kind))) return false;
    if (it.day !== null) {
      dates.push({ kind: kind, day: it.day, time: it.time < 0 ? alone : it.time });
      if (it.time < 0) alone = -1;
    }
    out.marks.push([start, left.replace(/\s+$/, "").length]);
    left = left.slice(0, start) + blank(left.length - start, " ");
    return true;
  }
  function length(f) {
    if (/\b(in|within|after|next)\s*$/i.test(left.slice(0, f.index + f[1].length))) return false; // that is a date
    var long = minutes(f[2]);
    if (out.minutes || !long || long > 1440) return false;
    out.minutes = long;
  }
  function time(kind, found) {
    var whose = kind ? null : dates.filter(function (one) { return one.time < 0; })[0];
    if (alone >= 0 || (kind ? isTaken(kind) : dates.length && !whose)) return false;
    if (kind) dates.push(Object.assign({ kind: kind }, soonest(found)));
    else if (whose) whose.time = found;
    else alone = found;
    return true;
  }
  var WORD = "(^|\\s)", END = "\\s*$", HOURS = "\\s+(?:at (" + HOUR + "|" + SPOKEN + ")|(" + HOUR + "))";
  var begun = [
    [WORD + "(?:until|till) (" + HOUR + "|" + SPOKEN + ")" + END, function (f) {
      var end = hour(f[2]) || 1440;
      if (out.minutes || end <= clock) return false;
      out.minutes = end - clock;
    }],
    [WORD + "(?:since|from) (" + HOUR + "|" + SPOKEN + ")" + END, function (f) {
      var start = hour(f[2]);
      if (out.ago || start < 0 || start > clock) return false;
      out.ago = clock - start;
    }],
    [WORD + "(?:-(" + LONG + ")|(" + LONG + ") ago)" + END, function (f) {
      if (out.ago) return false;
      out.ago = minutes(f[2] || f[3]);
    }],
    [WORD + "-(" + CLOCK + ")" + END, function (f) {
      var long = passed(f[2], clock);
      if (out.ago || out.fresh || long < 0 || /\d(:\d\d( ?[ap]m)?| ?[ap]m)\s*$/i.test(left.slice(0, f.index))) return false; // "9:00 -14:20"
      if (long) out.ago = long;
      else out.fresh = true;
    }],
    [WORD + "now" + END, function (f) {
      if (out.fresh || /\bfrom\s*$/i.test(left.slice(0, f.index + f[1].length))) return false; // "3 days from now"
      out.fresh = true;
    }]
  ];
  var details = (known.task ? [] : begun).concat([
    [WORD + "(?:for )?(" + LONG + ")" + END, length],
    [WORD + EVERY + "(?:" + HOURS + ")?" + END, function (f) {
      var said = f[4] || f[5];
      if (out.every || said && (alone >= 0 || hour(said) < 0)) return false;
      var unit = Object.keys(UNITS).filter(function (name) { return UNITS[name].indexOf(f[3].toLowerCase()) >= 0; })[0];
      var named = unit ? -1 : indexIn(DAYS, f[3].toLowerCase()), many = Number(f[2] || 1);
      if (many < 1 || many > 1 && !unit) return false;
      out.every = unit ? "every " + (many > 1 ? many + " " + unit + "s" : unit) : named >= 0 ? "every week on " + ENGLISH[named] : "every weekday";
      out.said = named >= 0 ? "every " + ENGLISH[named] : out.every;
      weekday = named;
      if (said) alone = hour(said);
    }],
    [WORD + "daily" + END, function () { if (out.every) return false; out.every = out.said = "every day"; }],
    [WORD + "(urgent|important|(?:highest|high|medium|normal|lowest|low) priority)" + END, function (f) {
      if (out.priority) return false;
      var said = f[2].toLowerCase(), named = /^(highest|high|medium|lowest|low) /.exec(said);
      out.priority = named ? named[1] : said === "urgent" ? "highest" : /normal/.test(said) ? "medium" : "high";
    }]
  ]);
  // Times that have been, without a day or anything else that says when: then they are a name.
  var ran = !known.task && !known.plain && take(WORD + SPAN + END, function (f) {
    out.span = span(f[2] || f[4], f[3] || f[5], at);
    return !!out.span;
  });
  while (details.some(function (one) { return take(one[0], one[1]); }) || day()) { }
  // "tomorrow send the proposal" is how people say it; "friday report" is a name.
  take("^(\\s*)(" + SOON + ")(?=\\s+\\S)", function (f) {
    if (isTaken("")) return false;
    dates.push({ kind: "", day: /^t(om|m)/i.test(f[2]) ? 1 : 0, time: alone });
    alone = -1;
  });

  if (ran && (dates.length || alone >= 0 || out.minutes || out.ago || out.fresh || out.every)) return compose(line, at, { projects: known.projects, running: known.running, plain: true });
  dates.forEach(function (one) { if (one.kind) out[one.kind] = { day: one.day, time: one.time }; });
  var open = dates.filter(function (one) { return !one.kind; })[0] || (alone >= 0 ? soonest(alone) : null);
  if (out.every && !out.scheduled) { // what comes back is planned
    out.scheduled = { day: open ? open.day : 0, time: open ? open.time : -1 };
    if (weekday >= 0 && !(open && open.kind === "")) out.scheduled.day = (weekday - date.getDay() + 7) % 7;
  } else if (open) { // and so is a day next to one that is due
    out[out.due ? "scheduled" : "due"] = { day: open.day, time: open.time };
    out.loose = dates.length < 2;
  }
  out.title = line.split("").filter(function (letter, i) {
    return !out.marks.some(function (mark) { return i >= mark[0] && i < mark[1]; });
  }).join("").replace(/"/g, "").replace(/\s+/g, " ").trim();
  return out;
}

// Whether it is for another time than now.
function isLater(it, at) {
  var date = new Date(at), when = it.scheduled || it.due;
  return !!it.every || !!when && (when.day > 0 || when.day === 0 && when.time > date.getHours() * 60 + date.getMinutes());
}

function two(number) {
  return (number < 10 ? "0" : "") + number;
}

// "2026-12-28" or "2026-12-28T14:00", for the vault, of `it.due` or `it.scheduled`.
function stamp(when, at) {
  if (!when) return "";
  var date = midnight(at);
  date.setDate(date.getDate() + when.day);
  return date.getFullYear() + "-" + two(date.getMonth() + 1) + "-" + two(date.getDate()) + (when.time >= 0 ? "T" + two(Math.floor(when.time / 60)) + ":" + two(when.time % 60) : "");
}
