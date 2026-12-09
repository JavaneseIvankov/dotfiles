# agent_browser: shared-session calls can hang before spawning the CLI (no child process, watchdog only)

Package: `pi-agent-browser-native`
Observed: 0.9.42 (also present in 0.9.65 by code reading — see "Where it hangs")
CLI: `agent-browser 0.45.0`
Host: Pi coding agent, Linux (NixOS), Node 24
Browser: external Chromium-family browser attached over CDP (`agent-browser connect 9222`), shared-session route

## Summary

On a `shared` route session (attached to the user's own browser), a call can hang for
the full wrapper watchdog — 25 s by default, or whatever `timeoutMs` the tool call
supplies — and then fail with `outcome_unknown`. During the hang **no child process is
spawned at all**, so this is not a slow CLI, a slow daemon, or a slow page.

## Evidence

All measurements on the same machine, same session, same attached browser.

| Path | Command | Result |
|---|---|---|
| Raw CDP | `PUT http://127.0.0.1:9222/json/new?<url>` | HTTP 200, **8 ms**, real tab created |
| CLI, via bash | `agent-browser --session <s> tab new <url>` | **36 ms**, correct tab |
| CLI, `--json` | `agent-browser --session <s> --json tab new <url>` | **32 ms** |
| CLI, wrapper-style flags | `agent-browser --session <s> --pin-tab tab new <url>` | **38 ms**, prints `pin-tab: … applied` |
| Extension tool | `agent_browser({args:["--session","<s>","tab","new","<url>"]})` | **hangs**, watchdog at 25 s (reproduced at 8 s, 20 s, 25 s, 40 s caps) |

Process sampling with `ps -eo pid,ppid,etimes,cmd` every second for the whole hang:
no new `agent-browser` process appears. The only matching processes are long-lived ones
from earlier calls (etimes in the hundreds/thousands of seconds). So the wrapper is
stuck in its own async path, before `runAgentBrowser` spawns anything.

Things ruled out:

- **stdin**. `agent-browser tab new` *does* block if stdin is an open pipe that never
  closes (reproduced: `sleep 30 | agent-browser … tab new <url>` → hangs). But
  `runAgentBrowser` already calls `child.stdin.end(options.stdin ?? "")` immediately
  after `spawn`, so the wrapper is not the one leaving stdin open.
- **stdin rejection path**. Passing `stdin: ""` to the tool cannot help: it is rejected
  with "stdin is only supported for `batch`, `eval --stdin`, and
  `auth save --password-stdin`", so there is no caller-side workaround.
- **Pinned tab**. `--pin-tab` with `tab new` from bash is fast (38 ms).
- **Transport**. While the tool is hanging, other tool calls in the same session
  (`get url`, `tab list`) still answer in milliseconds — so the daemon and CDP are alive
  and the stall is per-call, not per-daemon.
- **Permanence**. The wedge is transient: a single call with `sessionMode: "fresh"`
  completed `tab new` in 1.48 s, and afterwards the previously wedged session also
  worked (1.31 s). Not state corruption, and not a permanent session failure.

## Where it hangs

`attachAndRunShared` runs a full attach handshake before every command on a shared route:

```js
await attach(false);      // ensureSharedHost(...) + ensureSessionAttachedToSharedHost(...)
const proc = await runOnce();   // only now does the CLI get spawned
```

Neither `attach` nor its two steps is bounded by the call's `timeoutMs` or `signal`.
If the shared-host resolution or the session-attach step awaits something that never
settles (a host that another path left mid-start, or a socket/state marker that was
never cleared), the call hangs with no child spawned, and only the outer watchdog ends
it. That matches every observation above, including the "fresh session clears it"
behavior: the fresh call re-ran host resolution and attach from a clean state.

## Why this is worth fixing

- The failure is indistinguishable from a slow page: the model sees a watchdog timeout
  and `outcome_unknown`, then usually retries the same call — burning another full
  watchdog. In my case it produced repeated 25–40 s stalls during a research task.
- The command is fine. Falling back to shelling out to the CLI works every time (36 ms),
  which means the extension is strictly slower and less reliable than the CLI it wraps
  for this class of command.
- It is invisible to the caller: no `details` field says "we never spawned anything",
  which is the single most useful signal here.

## Suggested fix

1. Bound the attach phase explicitly, e.g. `min(timeoutMs, ATTACH_DEADLINE_MS)`, and on
   deadline either retry once with `forceReattach: true` or continue to `runOnce()`
   (the CLI attaches itself from `--session`/`--auto-connect`, so an
   attach-bookkeeping deadline need not fail the call).
2. When a call ends in a watchdog timeout, add a `details` marker such as
   `spawned: false` / `stage: "attach"` so the caller can distinguish "never spawned"
   from "page never loaded" without `ps` sampling.
3. Optional: expose the attach deadline (`PI_AGENT_BROWSER_ATTACH_TIMEOUT_MS`) so
   attached-browser users can trade startup latency for stall tolerance.

## What I can provide

Happy to run an instrumented build against the failing session and send stage timings
from `attach` → `ensureSharedHost` → `ensureSessionAttachedToSharedHost`, and to test a
candidate patch. The wedge is intermittent, but I have a reliable reproduction recipe:
attach to an external browser, run a burst of `open` calls that end in load timeouts,
then issue `tab new` repeatedly.
