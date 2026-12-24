.pragma library
.import "Sessions.js" as Sessions

// PROTOTYPE. The Waiting panel: one list, the ones that need you first. What is left out
// is one row that opens it right below, as on the System panel.
var MOST_NOTICES = 3;

function more(part, label, open) {
  return { id: "more:" + part, kind: "more", data: { label: label, part: part, open: open } };
}

function rows(from) {
  var unfolded = from.unfolded || [];
  function session(s) { return { id: s.id, kind: "session", data: s }; }
  function notice(row) { return { id: row.id, kind: "notice", data: row }; }
  var needs = from.sessions.filter(function (s) { return s.state === "needs"; });
  var busy = from.sessions.filter(function (s) { return s.state === "working"; });
  var fresh = from.sessions.filter(Sessions.isNew);
  var seen = from.sessions.filter(function (s) { return s.state === "done" && !Sessions.isNew(s); });
  var notices = from.notices || [];
  var all = unfolded.indexOf("notif") >= 0;
  var parts = [["Needs you", needs.map(session)]];
  parts.push(["Notifications", (all ? from.allNotices : notices.slice(0, MOST_NOTICES)).map(notice)
    .concat(notices.length > MOST_NOTICES ? [more("notif", all ? "fewer" : (notices.length - MOST_NOTICES) + " more", all)] : [])]);
  parts.push(["Sessions", fresh.concat(busy).map(session).concat(seen.length ? [more("ai", seen.length + " finished", unfolded.indexOf("ai") >= 0)] : [])
    .concat(unfolded.indexOf("ai") >= 0 ? seen.map(session) : [])]);
  return parts.reduce(function (out, part) {
    return out.concat(part[1].map(function (row, i) { return Object.assign({ section: i ? "" : part[0] }, row); }));
  }, []);
}
