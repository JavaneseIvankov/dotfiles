.pragma library

// The one thing you do now, and the tasks to choose it from. Pure: `now` is always given.
var MINUTE = 60000;
var DAY = 1440 * MINUTE;
var PRIORITIES = ["highest", "high", "medium", "none", "low", "lowest"];

// "proposal 1h30m" -> { name: "proposal", minutes: 90 }. Without a time there is no limit.
function parse(text) {
  var words = String(text).trim();
  var found = /(?:^|\s)(?:(\d+)h)?(?:(\d+)m?)?$/i.exec(words);
  // "chapter 12" is a name: a number alone means nothing, "1h30" does.
  if (!found || !found[1] && !/\dm$/i.test(found[0])) return { name: words, minutes: 0 };
  var minutes = Number(found[1] || 0) * 60 + Number(found[2] || 0);
  return minutes > 0 && minutes <= 1440 ? { name: words.slice(0, found.index).trim(), minutes: minutes } : { name: words, minutes: 0 };
}

function two(number) {
  return (number < 10 ? "0" : "") + number;
}

function clock(at) {
  var date = new Date(at);
  return two(date.getHours()) + ":" + two(date.getMinutes());
}

function length(minutes) {
  return Math.floor(minutes / 60) + ":" + two(minutes % 60);
}

// Whole minutes on the clock, so that 18:20 to 18:22 is always two.
function elapsed(now, at) {
  return Math.max(0, Math.floor(at / MINUTE) - Math.floor(now.since / MINUTE));
}

function isOver(now, at) {
  return now.minutes > 0 && elapsed(now, at) >= now.minutes;
}

// "0:42", and from the limit on "1:52 of 1:30".
function spent(now, at) {
  return length(elapsed(now, at)) + (isOver(now, at) ? " of " + length(now.minutes) : "");
}

function minutesOf(one) {
  return Math.max(0, Math.floor(one.until / MINUTE) - Math.floor(one.since / MINUTE));
}

// Minutes since then, as long as it is a pause: two hours at most.
function pause(since, at) {
  var minutes = elapsed({ since: since }, at);
  return minutes <= 120 ? minutes : 0;
}

// What was done today, from a file.
function readLog(text, at) {
  try {
    var midnight = new Date(at).setHours(0, 0, 0, 0);
    return JSON.parse(text).filter(function (one) { return one && one.name && one.since >= midnight && one.until >= one.since; });
  } catch (error) {
    return [];
  }
}

function until(now) {
  return now.minutes ? "until " + clock(now.since + now.minutes * MINUTE) : "";
}

// What was kept in a file, or null when it is not something to do.
function read(text) {
  try {
    var kept = JSON.parse(text);
    if (!kept || typeof kept.name !== "string" || !kept.name || !(kept.since > 0)) return null;
    return { name: kept.name, id: String(kept.id || ""), path: String(kept.path || ""), since: kept.since, minutes: kept.minutes > 0 ? kept.minutes : 0 };
  } catch (error) {
    return null;
  }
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
  var date = new Date(day.slice(0, 10) + "T12:00");
  if (days < 7) return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][date.getDay()];
  return date.getDate() + " " + ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][date.getMonth()];
}

function parseTasks(text) {
  try {
    var list = JSON.parse(text);
    return Array.isArray(list) ? list.filter(function (task) { return task && task.id && task.title; }) : null;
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

// What the panel lists: what runs now, the tasks, and what was typed when it is none of
// them. `kind` is "now", "task" or "new"; `minutes` is the limit that was typed.
function rows(now, tasks, typed, at) {
  var wanted = parse(typed);
  var ends = wanted.minutes ? "until " + clock(at + wanted.minutes * MINUTE) : "";
  var out = now ? [{ id: "now", kind: "now", label: now.name, mark: "working", note: ends || spent(now, at), alert: !ends && isOver(now, at), task: now, minutes: wanted.minutes }] : [];
  order(tasks).forEach(function (task) {
    if (now && task.id === now.id) return;
    var late = daysUntil(task.day, at) < 0 && !!task.day;
    out.push({ id: "task:" + task.id, kind: "task", label: task.title, mark: late ? "needs" : "", note: ends || dayText(task.day, at), task: task, minutes: wanted.minutes });
  });
  var same = out.some(function (row) { return row.label.toLowerCase() === wanted.name.toLowerCase(); });
  if (wanted.name && !same) out.push({ id: "new", kind: "new", label: wanted.name, mark: "", note: ends, minutes: wanted.minutes, typed: true });
  return out;
}
