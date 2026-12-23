.pragma library

// Pure rules for AI sessions: order, counts, and when to say "needs you".
var RANK = { needs: 0, working: 1, done: 2 };
var LABEL = { needs: "needs you", working: "working", done: "finished" };

function parse(line) {
  try {
    var list = JSON.parse(line);
    return Array.isArray(list) ? order(list.filter((s) => s && s.id && s.state in RANK)) : null;
  } catch (error) {
    return null;
  }
}

// Longest wait first, then what is running, then the latest finished.
function order(list) {
  return list.slice().sort((a, b) =>
    RANK[a.state] - RANK[b.state] || (a.state === "done" ? b.since - a.since : a.since - b.since));
}

// Finished and not looked at yet. Only Orca tells; one in a terminal is never new.
function isNew(session) {
  return session.state === "done" && !!session.unread;
}

// `fresh` is the part of `finished` that is new.
function counts(list) {
  var of = (state) => list.filter((s) => s.state === state).length;
  return { needs: of("needs"), working: of("working"), finished: of("done"), fresh: list.filter(isNew).length };
}

// Is the user already looking at this session?
function isWatched(session, focusedWindow) {
  if (!focusedWindow) return false;
  if (session.app) return session.active && focusedWindow.app_id === session.app;
  return (session.pids || []).indexOf(focusedWindow.pid) >= 0;
}

// The session that has just started waiting, or null. `before` is null until the
// first list arrives: what was already waiting then is only counted.
function newlyWaiting(before, now, focusedWindow) {
  if (!before) return null;
  var waited = {};
  before.forEach((s) => { if (s.state === "needs") waited[s.id] = true; });
  var fresh = now.filter((s) => s.state === "needs" && !waited[s.id] && !isWatched(s, focusedWindow));
  return fresh.length ? fresh[fresh.length - 1] : null;
}

function find(list, id) {
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

function label(session) {
  return isNew(session) ? "✓ finished, new" : LABEL[session.state] || "";
}

function age(since, now) {
  var minutes = Math.floor((now - since) / 60000);
  if (!since || minutes < 1) return "now";
  if (minutes < 60) return minutes + "m";
  return minutes < 1440 ? Math.floor(minutes / 60) + "h" : Math.floor(minutes / 1440) + "d";
}

// What stands at the right of a session: "needs you 6m", "new 24m" or only "11m".
function when(session, now, grouped) {
  var word = session.state === "needs" && !grouped ? "needs you " : isNew(session) ? "new " : "";
  return word + age(session.since, now);
}

function summary(list) {
  var c = counts(list);
  return c.needs + " need you, " + c.working + " working, " + c.finished + " finished" + (c.finished ? " (" + c.fresh + " new)" : "");
}

// What a list without sessions says. `status`: "ok", "starting" or "failed".
function emptyText(status) {
  return status === "failed" ? "AI sessions cannot be read. Trying again…" : status === "starting" ? "Looking for AI sessions…" : "No AI sessions";
}

// The bar's button: how many of what, with the marks of the list. Only what is new gets
// a tick: finished ones stay in the list for days.
function marks(list) {
  var c = counts(list);
  return [{ state: "needs", count: c.needs }, { state: "working", count: c.working }, { state: "done", count: c.fresh }]
    .filter(function (mark) { return mark.count > 0; });
}

// Waybar's line. Always has text, so the button never disappears.
function waybar(list) {
  var c = counts(list), parts = ["ai"];
  if (c.needs) parts.push("<span foreground='#EC8B49'>" + c.needs + "!</span>");
  if (c.working) parts.push(String(c.working));
  if (c.fresh) parts.push("<span foreground='#A0AF54'>✓" + c.fresh + "</span>");
  return JSON.stringify({
    text: parts.join(" "),
    tooltip: summary(list),
    class: c.needs ? "needs" : ""
  });
}
