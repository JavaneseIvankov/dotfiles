.pragma library
.import "Sessions.js" as Sessions

// What the Now tab lists: from every other tab only what matters at this moment, and
// one row that leads to the rest. Rows: { id, kind, section (on its first row), data },
// kind "session", "notice", "system" or "more"; a "more" row has { label, tab, target }.
// The "system" ones come last and stay at the bottom of the tab.
var MOST_SESSIONS = 4;
var MOST_NOTICES = 3;

function more(tab, label, target) {
  return { id: "more:" + tab, kind: "more", data: { label: label, tab: tab, target: target || "" } };
}

function count(number, word) {
  return number + " " + word;
}

function sessionRows(sessions, status) {
  var active = sessions.filter(function (s) { return s.state !== "done" || Sessions.isNew(s); }).slice(0, MOST_SESSIONS);
  var rest = sessions.filter(function (s) { return active.indexOf(s) < 0; });
  var out = active.map(function (s) { return { id: s.id, kind: "session", data: s }; });
  if (!sessions.length) out.push(more("ai", Sessions.emptyText(status)));
  else if (rest.length) out.push(more("ai", count(rest.length, rest.every(function (s) { return s.state === "done"; }) ? "finished" : "more"), rest[0].id));
  return out;
}

function noticeRows(notices) {
  var out = notices.slice(0, MOST_NOTICES).map(function (row) { return { id: row.id, kind: "notice", data: row }; });
  if (!notices.length) out.push(more("notif", "No notifications"));
  else if (notices.length > MOST_NOTICES) out.push(more("notif", count(notices.length - MOST_NOTICES, "more"), notices[MOST_NOTICES].id));
  return out;
}

// from: { sessions, status, notices (null when swaync has them), system: [id] }
function rows(from) {
  var parts = [["AI", sessionRows(from.sessions, from.status)]];
  if (from.notices) parts.push(["Notifications", noticeRows(from.notices)]);
  parts.push(["", from.system.map(function (id) { return { id: id, kind: "system", data: null }; })]);
  return parts.reduce(function (all, part) {
    return all.concat(part[1].map(function (row, i) { return Object.assign({ section: i ? "" : part[0] }, row); }));
  }, []);
}
