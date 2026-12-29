.pragma library
.import "Sessions.js" as Sessions

// The Waiting panel: everyone who waits for the user, as one list. What asks for an
// answer comes first, then notifications, then sessions that ask nothing. What is left
// out is one row that opens it right below itself.
var MOST_APPS = 3;

// Who waits and was not seen yet: the bar and the Super+T panel say the same. `needs` want an
// answer.
function count(sessions, unread) {
  return { needs: sessions.needs, others: sessions.fresh + unread };
}

function said(count) {
  var needs = count.needs ? count.needs + (count.needs === 1 ? " needs you" : " need you") : "";
  var others = count.others ? count.others + " waiting" + (needs ? "" : " for you") : "";
  return [needs, others].filter(Boolean).join(", ");
}

function row(kind, data) {
  return { id: data.id, kind: kind, data: data };
}

function more(part, label, open) {
  return row("more", { id: "more:" + part, part: part, label: label, open: open });
}

// `notices` are the rows of utils/Notices.js: the notifications of an opened app follow
// its name. `most` apps, however many rows they have.
function split(notices, most) {
  var apps = [], first = [], rest = [];
  notices.forEach(function (notice) {
    if (apps.indexOf(notice.app) < 0) apps.push(notice.app);
    (apps.indexOf(notice.app) < most ? first : rest).push(notice);
  });
  return { first: first, rest: rest, hidden: Math.max(0, apps.length - most) };
}

function rows(from) {
  function unfolded(part) { return from.unfolded.indexOf(part) >= 0; }
  function of(kind) { return function (data) { return row(kind, data); }; }
  function sessions(test) { return from.sessions.filter(test).map(of("session")); }

  var notices = split(from.notices || [], MOST_APPS);
  var seen = sessions(function (s) { return s.state === "done" && !Sessions.isNew(s); });
  var parts = [
    ["Needs you", sessions(function (s) { return s.state === "needs"; })],
    ["Notifications", notices.first.map(of("notice"))
      .concat(notices.hidden ? [more("notices", notices.hidden + " more", unfolded("notices"))] : [], unfolded("notices") ? notices.rest.map(of("notice")) : [])],
    ["Sessions", (from.status === "failed" ? [row("note", { id: "note:sessions", label: Sessions.emptyText(from.status) })] : [])
      .concat(sessions(Sessions.isNew), sessions(function (s) { return s.state === "working"; }))
      .concat(seen.length ? [more("sessions", seen.length + " finished", unfolded("sessions"))] : [], unfolded("sessions") ? seen : [])]
  ];
  return parts.reduce(function (all, part) {
    return all.concat(part[1].map(function (one, i) { return Object.assign({ section: i ? "" : part[0] }, one); }));
  }, []);
}
