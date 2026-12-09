# Local patches

Patches applied to third-party packages that are not ours to fix. Each one exists
because upstream is broken now and a fork is not justified yet.

Rules:

- Every patch has a script here and a marker string in the patched code, so it is
  greppable rather than folklore.
- The script must support `--check` (idempotent, safe in CI), `--apply`, `--revert`.
- `install.sh` re-applies patches at the end, so a fresh machine gets them too.
- A patch is deleted when upstream ships the fix, or when it grows into a real fork.
  Re-running `install.sh` or upgrading the package wipes the patch — that is why
  `--check` exists.

## Active

### pi-agent-browser-native — bounded shared attach

Script: `scripts/pi-browser-patch` · Marker: `local-patch: bounded-shared-attach`

On an attached (shared-route) session, `attachAndRunShared` awaits a full attach
handshake before spawning the CLI and nothing bounds that await. When it does not
settle, the call hangs for the whole wrapper watchdog (25 s) with **no child process
at all**, then fails as `outcome_unknown`. The CLI runs the same command in ~36 ms.

The patch races the attach against a deadline (6 s, override with
`PI_AGENT_BROWSER_ATTACH_TIMEOUT_MS`) and then runs the command anyway — the CLI
attaches itself from `--session`.

Status: written against 0.9.65, verified to apply/revert cleanly and to run headless
with the deadline forced to 1 ms. Not yet proven to cure the wedge itself; it bounds
the damage and removes the silence.

Report: `pi/upstream/2026-12-09-agent-browser-shared-attach-stall.md`.
Delete when upstream bounds the attach phase or closes that report.
