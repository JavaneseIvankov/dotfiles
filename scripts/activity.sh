#!/usr/bin/env bash
# ActivityWatch, for the shell's "Now" panel. Optional: without it every word fails and
# says nothing.
#
#   activity.sh presence FROM TO   when somebody was at the laptop, and when not, as far as
#                                  that is known: [{ since, until, here }], in ms
#   activity.sh publish DAY…       what was tracked on that day (2026-12-26), so that it is
#                                  beside the apps in the timeline of ActivityWatch
#
# Of what ActivityWatch knows only the times somebody was here are read: never a title, an
# address or the name of an app. "publish" writes to a bucket of its own, and makes it the
# same as the file of that day: twice is once, and what was corrected is corrected there.
# The server is $ACTIVITYWATCH_URL.
set -euo pipefail

api="${ACTIVITYWATCH_URL:-http://localhost:5600}/api/0"
host="$(uname -n)"
own="aw-watcher-tasks_$host" # its timeline leaves out "aw-watcher-", and so says "tasks"
days="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-shell/days"

# ask PATH [CURL OPTION]…: nobody waits for a server that is not there.
ask() { curl --silent --fail --noproxy '*' --connect-timeout 1 --max-time 3 --header 'Content-Type: application/json' "${@:2}" "$api/$1"; }
# Their times are "2026-12-25T18:41:50.748663650Z" and seconds, ours ms.
times='def ms: capture("^(?<s>[^.Z+]+)(?<f>\\.\\d+)?") | (("\(.s)Z" | fromdateiso8601) * 1000 + ("0\(.f // "")" | tonumber) * 1000 | round);
  def iso: (. / 1000 | floor | todateiso8601 | rtrimstr("Z")) + "." + ("00\(. % 1000)" | .[-3:]) + "Z";
  def span: (.timestamp | ms) as $since | { since: $since, until: ($since + (.duration * 1000 | round)) };'
number() { [[ "$1" =~ ^[0-9]+$ ]] || { sed -n '5,10p' "$0" >&2; exit 2; }; }

case "${1:-}" in
  presence)
    number "${2:-}"; number "${3:-}"
    # The watcher of this machine. Another one may have synced its buckets here.
    bucket="$(ask buckets/ | jq -re --arg host "$host" 'first(.[] | select(.type == "afkstatus" and .hostname == $host) | .id)')"
    range="$(jq -rn --argjson from "$2" --argjson to "$3" "$times"' "start=\($from | iso)&end=\($to | iso)"')"
    ask "buckets/$bucket/events?limit=-1&$range" |
      jq -c "$times"' [.[] | span + { here: (.data.status == "not-afk") }] | sort_by(.since)'
    ;;
  publish)
    shift
    # Fails with 304 when it is there already, which curl takes for a success.
    ask "buckets/$own" --request POST --data "$(jq -cn --arg host "$host" '{ client: "dotfiles-shell", type: "app.task", hostname: $host }')" > /dev/null
    for day in "$@"; do
      [[ "$day" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || { sed -n '5,10p' "$0" >&2; exit 2; }
      [[ -s "$days/$day.json" ]] || continue
      # What goes past midnight is with the day it ended, so it can begin the day before.
      range="start=$(date -u -d "$day 00:00 yesterday" +%FT%TZ)&end=$(date -u -d "$day 00:00 tomorrow" +%FT%TZ)"
      change="$(ask "buckets/$own/events?limit=-1&$range" | jq -c --arg day "$day" --slurpfile file "$days/$day.json" "$times"'
        def today: select(.until / 1000 | floor | strflocaltime("%F") == $day);
        [.[] | span + { id, name: .data.title } | today] as $there |
        [$file[0][] | select((.void | not) and .until - .since >= 60000) | { since, until, name } | today] as $wanted |
        def same($one): .since == $one.since and .until == $one.until and .name == $one.name;
        { drop: [$there[] | . as $one | select(any($wanted[]; same($one)) | not) | .id],
          add: [$wanted[] | . as $one | select(any($there[]; same($one)) | not) | { timestamp: (.since | iso), duration: ((.until - .since) / 1000), data: { title: .name } }] }')"
      while read -r id; do ask "buckets/$own/events/$id" --request DELETE > /dev/null; done < <(jq '.drop[]' <<< "$change")
      if [[ "$(jq '.add | length' <<< "$change")" != 0 ]]; then
        jq -c .add <<< "$change" | ask "buckets/$own/events" --request POST --data @- > /dev/null
      fi
    done
    ;;
  *) sed -n '2,16p' "$0" >&2; exit 2 ;;
esac
