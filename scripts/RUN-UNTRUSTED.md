# run-untrusted: compact guide

Run a hostile script in a hardware-isolated microVM in one command.

```
run-untrusted [options] <script|--> [args...]
```

## Mental model

Three things are true at once, and that is the whole point:

1. The script runs on **its own kernel** (6.12.x), not your Fedora kernel.
2. It **cannot reach the network** and **cannot write anywhere on your host** unless you say so.
3. Three resource caps are enforced by cgroup v2 **inside the VM**:
   memory, task count, CPU share, and wall clock.

Your current directory is mounted read-only at `/work`. That is the only thing
from your host the script can see, and it cannot modify it.

## Defaults

| Knob | Default | Flag |
|---|---|---|
| memory | 256 MB | `-m` |
| tasks | 64 | `-p` |
| cpu | 100% (1 core) | `-c` |
| wall clock | 120 s | `-t` |
| image | `alpine:latest` | `-i` |
| scratch | 64 MB tmpfs at `/scratch` | `-s` |
| host write path | none | `-o DIR` |

---

## Scenario 1: random script from the internet

```bash
mkdir -p /tmp/sandbox && cd /tmp/sandbox
curl -O https://example.com/sketchy.sh
run-untrusted sketchy.sh
```

Nothing to tune. The defaults are already paranoid. If it hangs, the wall
clock fires at 120 s and the VM is killed.

Add `-q` to suppress the banner when piping output elsewhere.

## Scenario 2: piping code in, no file on disk

```bash
printf '%s\n' 'import os; print(os.listdir("/"))' \
  | run-untrusted -q -i docker.io/library/python:3.12-slim -- python3 -
```
or
```bash
run-untrusted -q -- bash -c 'echo $((6*7))'
```

The `--` form runs an arbitrary command instead of a script file.

## Scenario 3: you need the script's output

```bash
mkdir -p ./artifacts
run-untrusted -o ./artifacts analyze.sh
ls ./artifacts
```

`-o` is **the only** host path the VM can write to, and it is the only mount
that is read-write. Everything the script leaves there is owned by **you**,
not root. Omit `-o` and the script has no host write path at all.

## Scenario 4: it needs Python / Node / whatever

Alpine has no `python3`. Pick an image that has the interpreter:

```bash
run-untrusted -i docker.io/library/python:3.12-slim script.py
run-untrusted -i docker.io/library/node:22-alpine script.js
```

Verified: `-i python:3.12-slim script.py` works. A `.py` file with the default
alpine image fails with `can't execute 'python3'`.

Rule: match `-i` to the interpreter. The wrapper picks `python3` for `*.py`
and `sh` for everything else, so a `.js` file needs the explicit form:

```bash
run-untrusted -i docker.io/library/node:22-alpine -- node script.js
```

## Scenario 5: testing a fork bomb or OOM bug on purpose

Tighten the caps so the failure is fast and contained:

```bash
run-untrusted -m 64 -p 32 -c 25 -t 20 -- ./repro.sh
echo $?   # 137 = a cgroup limit killed it
```

Exit codes you will see:

| Code | Meaning |
|---|---|
| 0 | workload finished |
| 2 | bad wrapper argument (nothing ran) |
| 124 | `timeout` fired (only if KILL is blocked) |
| 137 | killed: wall clock, memory cgroup OOM, or pids exhaustion |

## Scenario 6: untrusted build or install

```bash
mkdir -p ./dist
run-untrusted -m 2048 -p 256 -t 900 -s 512 \
  -i docker.io/library/node:22-alpine \
  -o ./dist -- sh -c 'npm ci && npm run build && cp -r dist/* /out/'
```

Raise `-m` because a real build will not fit in 256 MB. Use `-s` for scratch
space (it is a tmpfs inside the VM, so it does not touch your disk). `-o ./dist`
collects the result.

Caveat: `npm` needs the network, which is **off**. Either vendor your
dependencies into the mounted directory, or run the fetch step outside.

## Scenario 7: LLM-generated code you do not trust

```bash
run-untrusted -q -m 128 -p 32 -t 10 \
  -i docker.io/library/python:3.12-slim \
  -- python3 -c "$(cat /path/to/generated.py)"
```

Small memory, few tasks, short wall clock. If the model wrote an infinite loop
or an allocator bomb, you find out in 10 seconds for the cost of nothing.

## Scenario 8: you need to see what the script tried to do

```bash
run-untrusted -q -- sh -c 'set -x; ./script.sh' 2>&1 | less
```

Or run it twice: once with `-o` to collect artifacts, once with `-q -t 5` to
watch it die cheaply.

---

## Pitfalls, all confirmed by testing

**Do not add `--user`.** The guest cgroup is only writable as root. Running as
`--user 65534` silently disables `pids.max`, `cpu.max` and `memory.max`. Root
inside the VM is safe; the boundary is the VM.

**Bind-mount access needs `label=disable`.** The wrapper passes it for you.
SELinux labels do not survive the virtiofs hop into the guest, so a labelled
bind mount reads as `EACCES`. If you write your own `podman run --runtime=krun`
line and get `Permission denied` on the mount, this is why.

**`/tmp` inside the VM is writable, and that is fine.** It is a tmpfs belonging
to the VM. Confirmed: a file written to `/tmp` in the guest does **not** appear
in your host `/tmp`. The same applies to `/scratch`.

**`-o` needs an existing directory.** The wrapper refuses a missing path rather
than silently mounting nothing.

**First run after idle can fail the mount once.** virtiofsd may not be ready.
Retry once. Tested 10 consecutive runs: 10/10 ok.

**Alpine has no `python3`, no `node`, no compilers.** Pick the image.

**No network, ever.** If your workload genuinely needs it, this wrapper is the
wrong tool; do not add `--network`.

---

## What this does and does not protect against

Protects against: a hostile script escaping the guest kernel (it is a different
kernel), reading your home directory, exfiltrating data over the network,
fork-bombing or OOM-killing your host, and running forever.

Does not protect against: a bug in the hypervisor itself (libkrun/QEMU), or
you mounting something sensitive with `-o`.

## Cheat sheet

```bash
run-untrusted sketchy.sh                      # defaults, safe
run-untrusted -q -- sh -c '...'               # inline command
run-untrusted -o ./out script.py              # collect artifacts
run-untrusted -i python:3.12-slim script.py   # right interpreter
run-untrusted -m 2048 -t 900 -s 512 build.sh  # bigger job
run-untrusted -m 64 -p 32 -t 10 fuzz.py       # tight containment
run-untrusted --help
```
