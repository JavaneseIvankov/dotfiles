# `tab new` hangs on CDP-attached browsers; `open` and raw CDP do not

Package: `pi-agent-browser-native` 0.9.42 and 0.9.65 · CLI: `agent-browser 0.45.0`
Host: Pi coding agent, Linux (NixOS), Node 24
Browser: Chromium 148 (Vivaldi) on `--remote-debugging-port=9222`, attached via
`agent-browser connect 9222`

## Summary

On a session attached to an external browser over CDP, `tab new` never returns. It
hangs until killed, creates no tab, and prints nothing. The identical command against a
wrapper-managed browser completes in 30–40 ms, and `open` on the same attached session
works. So the defect is specific to creating a tab on an attached target, and it
reproduces without the extension at all.

## Reproduction (no wrapper involved)

One session, attached to the external browser, run from a plain shell:

```sh
T=tab-new-repro
agent-browser --session $T connect 9222

# 1. hangs
timeout 25 agent-browser --session $T tab new 'https://example.com/?attached=1'
# → rc=124 after 25.0 s, empty stdout

# 2. same session, same target, works
time agent-browser --session $T open 'https://example.com/?attached=2'
# → rc=0 after 18.2 s, "✓ Example Domain", and the tab does appear in the browser

# 3. the target itself is fast
time curl -s -X PUT 'http://127.0.0.1:9222/json/new?https://example.com/?cdp=1'
# → 9 ms, tab created
```

Measured numbers, all on the same attached session:

| path | result |
|---|---|
| `tab new <url>` (CLI, attached) | **rc=124**, hung 25 000 ms, no output, no tab |
| `open <url>` (CLI, attached) | rc=0, 18 274 ms, tab created |
| raw CDP `PUT /json/new` | **9 ms** |
| `tab new <url>` (extension tool, attached) | watchdog failure at 40 085 ms, no tab |
| `tab new <url>` (CLI, wrapper-managed browser) | **30–40 ms** |
| `tab list`, `get url`, `read`, `snapshot` (attached) | 50–1 000 ms, all fine |

When it fails through the extension, the surfaced error is:

```
os error 11) (the command reached the daemon but no response came back;
it may or may not have run, so it was not retried)
```

## Why this is worth fixing

- It is invisible as a diagnosis. The failure looks like a slow page or a wrapper stall,
  so the natural response is to retry: one model run issued 19 attempts across 5 minutes
  before giving up, and every attempt was a full watchdog.
- It is the command agents reach for first, because "open a tab" is the obvious way to
  look something up without disturbing the current page.
- The workaround is cheap but undiscoverable on one's own: `open` navigates the current
  tab (destroying the pinned page), and raw CDP returns a target but no session binding.

## Suggested fix

Create the tab over CDP for attached sessions (`Target.createTarget`, then adopt the
target as the pinned tab), or at minimum return a fast, explicit failure — for example
"tab new is not supported on CDP-attached sessions; use open" — instead of blocking for
25 s and leaving the caller to guess.

## Corrections to my own earlier report

An earlier version of this write-up blamed the extension's unattached pre-spawn attach
phase. That was wrong: I sampled `ps` once per second during a stall and saw no child
process, and each failing attempt actually lives only milliseconds, so the sampling
missed them. Bounding the attach phase (a local patch, since reverted) changed nothing,
and the CLI reproduces the hang by itself. The measurements above are the corrected set.
