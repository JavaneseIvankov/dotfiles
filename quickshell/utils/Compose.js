.pragma library

// What a typed line means, in English and Indonesian. Pure: the time is always given.
// Symbols and words follow the TaskNotes plugin (`+project`, `#tag`, `@context`, "due",
// "every"); a length, a start and the short orders are ours.
//
// A line is either one order as a whole ("+10m", "jeda: fix figure 3") or a name with
// details. Details are only read at the end, symbols anywhere, "quoted" text never: so a
// name may have a day or a number in it. `marks` says what was read, for all to see.
var DAYS = [["sun", "sunday", "minggu"], ["mon", "monday", "senin"], ["tue", "tues", "tuesday", "selasa"], ["wed", "wednesday", "rabu"],
  ["thu", "thurs", "thursday", "kamis"], ["fri", "friday", "jumat", "jum'at", "jum"], ["sat", "saturday", "sabtu"]];
var MONTHS = [["jan", "january", "januari"], ["feb", "february", "februari"], ["mar", "march", "maret"], ["apr", "april"], ["may", "mei"],
  ["jun", "june", "juni"], ["jul", "july", "juli"], ["aug", "august", "agu", "agt", "agustus"], ["sep", "sept", "september"],
  ["oct", "october", "okt", "oktober"], ["nov", "november"], ["dec", "december", "des", "desember"]];
var UNITS = { day: ["day", "days", "hari"], week: ["week", "weeks", "minggu", "pekan"], month: ["month", "months", "bulan"], year: ["year", "years", "tahun"] };
var ENGLISH = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

function any(words) {
  return [].concat.apply([], words).sort(function (a, b) { return b.length - a.length; }).join("|");
}

function indexIn(lists, word) {
  for (var i = 0; i < lists.length; i++) if (lists[i].indexOf(word) >= 0) return i;
  return -1;
}

var LONG = "\\d+(?:[.,]\\d+)?h(?:\\d+m?| \\d+ ?(?:minutes|menit|min|m))?|\\d+ ?(?:minutes|minute|menit|mins|min|mnt|m)|\\d+(?:[.,]\\d+)? ?(?:hours|hour|hrs|hr|jam)(?: \\d+ ?(?:minutes|menit|min|m))?";
var HOUR = "\\d{1,2}[:.]\\d\\d(?: ?(?:am|pm|pagi|siang|sore|malam))?|\\d{1,2} ?(?:am|pm)";
var SPOKEN = "\\d{1,2}(?: ?(?:pagi|siang|sore|malam))?"; // only after "jam" or "at"
var NAMED = "(?:hari )?(?:" + any(DAYS) + ")";
var SOON = "today|tonight|hari ini|nanti malam|tomorrow|tmr|besok|lusa";
var DAY = SOON + "|next week|minggu depan|next month|bulan depan|(?:this )?weekend|akhir pekan|end of (?:the )?month|akhir bulan|in \\d+ days|\\d+ hari lagi"
  + "|(?:next )?" + NAMED + "(?: depan)?|\\d{1,2} (?:" + any(MONTHS) + ")|(?:" + any(MONTHS) + ") \\d{1,2}|\\d{4}-\\d\\d-\\d\\d|\\d{1,2}/\\d{1,2}";
// Which of the two days it is. Without a word it is the last one, `due`.
var DUE = "due (?:on |by )?|deadline |must be done by |by |before |tenggat |paling lambat |sebelum ";
var PLANNED = "scheduled? (?:for |on )?|start(?:s|ing)? (?:on )?|begin (?:on )?|on |(?:di)?jadwal(?:kan|in)? |mulai |(?:di)?kerja(?:in|kan) |pada ";
var WHICH = "(" + DUE + "|" + PLANNED + ")?";
var EVERY = "(?:every|each|setiap|tiap) (?:(\\d+) )?(" + any([UNITS.day, UNITS.week, UNITS.month, UNITS.year, ["weekday", "hari kerja"]].concat(DAYS, DAYS.map(function (list) { return list.map(function (name) { return "hari " + name; }); }))) + ")";

function minutes(text) {
  var t = String(text).toLowerCase().replace(",", ".");
  var both = /^(\d+) ?(?:h|hours?|hrs?|jam) ?(\d+) ?(?:m|min|minutes|menit)?$/.exec(t);
  if (both) return both[1] * 60 + Number(both[2]);
  return Math.round(parseFloat(t) * (/h|jam/.test(t) ? 60 : 1));
}

// Minutes since midnight, or -1.
function hour(text) {
  var parts = /^(\d{1,2})(?:[:.](\d\d))? ?(am|pm|pagi|siang|sore|malam)?$/i.exec(String(text).trim());
  if (!parts) return -1;
  var h = Number(parts[1]), m = Number(parts[2] || 0), part = (parts[3] || "").toLowerCase();
  if (h > 23 || m > 59) return -1;
  if (part && h > 12) part = "";
  if (part === "pm" || part === "sore") h = h % 12 + 12;
  else if (part === "siang") h = h < 10 ? h + 12 : h;
  else if (part === "malam") h = h === 12 ? 0 : h > 4 ? h + 12 : h;
  else if (part === "am" || part === "pagi") h = h % 12;
  return h * 60 + m;
}

function midnight(at) {
  var date = new Date(at);
  return new Date(date.getFullYear(), date.getMonth(), date.getDate());
}

function apart(date, at) {
  return Math.round((date - midnight(at)) / 86400000);
}

// This day of this month, or of the next year when it is over. null for 31 February.
function dated(month, day, at) {
  var today = midnight(at), date = new Date(today.getFullYear(), month, day);
  if (month < 0 || date.getMonth() !== month) return null;
  return apart(date < today ? new Date(today.getFullYear() + 1, month, day) : date, at);
}

// Days from today, or null. `past`: also a date that is over.
function days(text, at, past) {
  var t = String(text).toLowerCase().replace(/^this /, ""), found, today = midnight(at), of = today.getDay();
  if (/^(today|tonight|hari ini|nanti malam)$/.test(t)) return 0;
  if (/^(tomorrow|tmr|besok)$/.test(t)) return 1;
  if (t === "lusa") return 2;
  if (/^(next week|minggu depan)$/.test(t)) return 7;
  if (/^(next month|bulan depan)$/.test(t)) return apart(new Date(today.getFullYear(), today.getMonth() + 1, Math.min(today.getDate(), new Date(today.getFullYear(), today.getMonth() + 2, 0).getDate())), at);
  if (/^(weekend|akhir pekan)$/.test(t)) return (6 - of + 7) % 7;
  if (/^(end of (the )?month|akhir bulan)$/.test(t)) return apart(new Date(today.getFullYear(), today.getMonth() + 1, 0), at);
  if ((found = /^(?:in )?(\d+) (?:days|hari lagi)$/.exec(t))) return Number(found[1]);
  if ((found = /^(\d{4})-(\d\d)-(\d\d)$/.exec(t))) {
    var exact = new Date(Number(found[1]), found[2] - 1, Number(found[3]));
    return exact.getMonth() === found[2] - 1 && (past || exact >= today) ? apart(exact, at) : null;
  }
  if ((found = /^(\d+)\/(\d+)$/.exec(t))) return dated(found[2] - 1, Number(found[1]), at);
  if ((found = /^(\d+) (\S+)$/.exec(t))) return dated(indexIn(MONTHS, found[2]), Number(found[1]), at);
  if ((found = /^(\S+) (\d+)$/.exec(t)) && indexIn(MONTHS, found[1]) >= 0) return dated(indexIn(MONTHS, found[1]), Number(found[2]), at);
  var week = /^next | depan$/.test(t);
  var day = indexIn(DAYS, t.replace(/^next | depan$/g, "").replace(/^hari /, ""));
  if (day < 0) return null;
  // "friday" said on a Friday is the next one; "next monday" is the one of next week.
  var ahead = (day - of + 7) % 7;
  if (!week) return ahead || 7;
  return ahead + (ahead === 0 || (of + 6) % 7 < (day + 6) % 7 ? 7 : 0);
}

// ------------------------------------------------------------------ one order

function order(line, known) {
  var t = line.trim(), found;
  function is(pattern) { return (found = new RegExp("^(?:" + pattern + ")$", "i").exec(t)); }
  function amount(text) { return /^(off|mati|never|jangan)$/i.test(text) ? 0 : /^\d+$/.test(text) ? Number(text) : minutes(text); }
  var SOME = "(" + LONG + "|\\d{1,3}|off|mati|never|jangan)";
  if (known.running && is("\\+ ?(" + LONG + "|\\d+)?")) return { kind: "more", minutes: found[1] ? minutes(found[1]) : 10 };
  if (known.running && is("(?:tambah|extend|lanjut)(?: lagi)? (" + LONG + ")|(" + LONG + ") (?:more|lagi)")) return { kind: "more", minutes: minutes(found[1] || found[2]) };
  if (is("(?:break|rest|istirahat|rehat|pause|jeda|stop|berhenti)(?: (" + LONG + "))?(?: ?: *(.*))?"))
    return { kind: "break", minutes: found[1] ? minutes(found[1]) : 0, line: (found[2] || "").trim() };
  if (is("resume|continue|go on|lanjut|lanjutin")) return { kind: "resume" };
  if (is("done|finished|beres|selesai|kelar")) return { kind: "done" };
  if (is("drop|cancel|batal|batalin|(?:ga|gak|nggak|tidak) jadi")) return { kind: "drop" };
  if (is("(?:not working|santai|off)(?: (" + LONG + "))?")) return { kind: "quiet", minutes: found[1] ? minutes(found[1]) : 60 };
  if (is("(?:remind|ingetin|ingatkan)(?: me)?(?: every| tiap| setiap)? " + SOME)) return { kind: "set", name: "every", value: amount(found[1]) };
  if (is("(?:ask|tanya|tanyain)(?: me)?(?: after| every| setelah| tiap| setiap)? " + SOME)) return { kind: "set", name: "ask", value: amount(found[1]) };
  if (is("(?:default|usually|biasanya) " + SOME)) return { kind: "set", name: "limit", value: amount(found[1]) };
  // Shown by an example: "time format 1:20", "format waktu 42m".
  if (is("(?:time format|format waktu)(?: as| pakai)? (?:(\\d{1,2}:\\d\\d|h{1,2}:mm)|" + LONG + "|h{1,2} ?mm?)")) return { kind: "set", name: "time", value: found[1] ? "clock" : "words" };
  if (is("settings|atur|pengaturan")) return { kind: "settings" };
  if (is("reset|ulang|ulangi")) return { kind: "resets" };
  if (is("(?:>|(?:park|parkir|catat):) *(.+)")) return { kind: "park", title: found[1].trim() };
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
  known = { projects: (known && known.projects) || [], running: !!(known && known.running), task: !!(known && known.task) };
  var command = known.task ? null : order(line, known);
  if (command) {
    command.marks = [[0, line.length]];
    return command;
  }
  var out = { kind: "task", title: "", minutes: 0, ago: 0, fresh: false, due: null, scheduled: null, loose: false, every: "", said: "", projects: [], tags: [], contexts: [],
    priority: "", choices: null, marks: [] };
  var date = new Date(at), clock = date.getHours() * 60 + date.getMinutes(), weekday = -1;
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
  function day(f) {
    var kind = kindOf(f[2]), found = days(f[3], at, known.task), said = f[4] || f[5], time = said ? hour(said) : -1;
    if (found === null || said && time < 0 || isTaken(kind)) return false;
    if (!said && alone >= 0) { time = alone; alone = -1; }
    dates.push({ kind: kind, day: found, time: time });
  }
  function length(f) {
    var long = minutes(f[2]);
    if (out.minutes || !long || long > 1440) return false;
    out.minutes = long;
  }
  function time(f) {
    var kind = kindOf(f[2]), found = hour(f[3]), whose = kind ? null : dates.filter(function (one) { return one.time < 0; })[0];
    if (found < 0 || alone >= 0 || (kind ? isTaken(kind) : dates.length && !whose)) return false;
    if (kind) dates.push(Object.assign({ kind: kind }, soonest(found)));
    else if (whose) whose.time = found;
    else alone = found;
  }
  var WORD = "(^|\\s)", END = "\\s*$", HOURS = "\\s+(?:(?:at|jam|pukul|pkl) (" + HOUR + "|" + SPOKEN + ")|(" + HOUR + "))";
  var begun = [
    [WORD + "(?:until|till|sampai|sampe|s/d) (?:(?:jam|pukul) )?(" + HOUR + "|" + SPOKEN + ")" + END, function (f) {
      var end = hour(f[2]);
      if (out.minutes || end <= clock) return false;
      out.minutes = end - clock;
    }],
    [WORD + "(?:since|from|dari|sejak) (?:(?:jam|pukul) )?(" + HOUR + "|" + SPOKEN + ")" + END, function (f) {
      var start = hour(f[2]);
      if (out.ago || start < 0 || start > clock) return false;
      out.ago = clock - start;
    }],
    [WORD + "(?:-(" + LONG + ")|(" + LONG + ") (?:ago|yang lalu|lalu))" + END, function (f) {
      if (out.ago) return false;
      out.ago = minutes(f[2] || f[3]);
    }],
    [WORD + "(?:now|sekarang|baru mulai)" + END, function () { if (out.fresh) return false; out.fresh = true; }]
  ];
  var details = (known.task ? [] : begun).concat([
    [WORD + "(?:(?:for|selama) )?(" + LONG + ")" + END, length],
    [WORD + EVERY + "(?:" + HOURS + ")?" + END, function (f) {
      var said = f[4] || f[5];
      if (out.every || said && (alone >= 0 || hour(said) < 0)) return false;
      var unit = Object.keys(UNITS).filter(function (name) { return UNITS[name].indexOf(f[3].toLowerCase()) >= 0; })[0];
      var named = unit ? -1 : indexIn(DAYS, f[3].toLowerCase().replace(/^hari /, "")), many = Number(f[2] || 1);
      if (many < 1 || many > 1 && !unit) return false;
      out.every = unit ? "every " + (many > 1 ? many + " " + unit + "s" : unit) : named >= 0 ? "every week on " + ENGLISH[named] : "every weekday";
      out.said = named >= 0 ? "every " + ENGLISH[named] : out.every;
      weekday = named;
      if (said) alone = hour(said);
    }],
    [WORD + "(?:daily|harian)" + END, function () { if (out.every) return false; out.every = out.said = "every day"; }],
    [WORD + WHICH + "(" + DAY + ")" + HOURS + END, day],
    [WORD + WHICH + "(?:(?:at|jam|pukul|pkl) )?(" + HOUR + ")" + END, time],
    [WORD + WHICH + "(?:at|jam|pukul|pkl) (" + SPOKEN + ")" + END, time],
    [WORD + WHICH + "(" + DAY + ")" + END, day],
    [WORD + "(urgent|mendesak|penting|important|(?:highest|high|medium|normal|lowest|low) priority|prioritas (?:tinggi|sedang|rendah))" + END, function (f) {
      if (out.priority) return false;
      var said = f[2].toLowerCase(), named = /^(highest|high|medium|lowest|low) /.exec(said);
      out.priority = named ? named[1] : /urgent|mendesak/.test(said) ? "highest" : /rendah/.test(said) ? "low" : /normal|sedang/.test(said) ? "medium" : "high";
    }]
  ]);
  while (details.some(function (one) { return take(one[0], one[1]); })) { }
  // "besok kirim proposal" is how people say it; "friday report" is a name.
  take("^(\\s*)()(" + SOON + ")(?=\\s+\\S)", day);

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
