# UB network access via alpine-arun

Route Universitas Brawijaya (UB) services through the Tailscale node
`alpine-arun` when they are only reachable from a UB source IP. Everything
else stays direct.

This document is the runbook: how it works, how to debug it, and how to
remove every part of it cleanly.

> Last verified: 2026-12-05. Tunnel egress `175.45.191.0/24`, `brone.ub.ac.id`
> returns 200 through the tunnel and 403 direct.

---

## 1. Why this exists

Some UB services accept only UB source IPs. From home they return `403` or are
unreachable. `alpine-arun` sits behind a UB public address
(`175.45.191.253/254`), so proxying through it makes those services work.

We use an **SSH SOCKS5 tunnel** (`ssh -D`) rather than a Tailscale exit node:

- no admin approval needed on the tailnet;
- scoped — only UB traffic is proxied, everything else stays direct and fast.

---

## 2. Architecture

```
browser / curl
   │  PAC: *.ub.ac.id, *.brawijaya.ac.id, 175.45.184.0/21  ->  SOCKS5 127.0.0.1:1080
   │  everything else                                      ->  DIRECT
   ▼
127.0.0.1:1080  (ub-tunnel.service: ssh -N -D 1080 alpine-arun)
   ▼
alpine-arun  --- Tailscale --->  egress 175.45.191.x  --->  UB services
```

Two independent user services:

| Service | What it runs | Lifetime |
|---|---|---|
| `ub-tunnel.service` | `ssh -N -D 127.0.0.1:1080 alpine-arun` | starts at login, `Restart=always` |
| `ub-pac.service` | `ub-pac-server.py` serving the PAC on `127.0.0.1:8899` | always on |

The PAC server is deliberately independent of the tunnel: Chromium needs the
PAC URL to be reachable at launch, and a missing PAC fails open to `DIRECT`.

---

## 3. Files

### In this repo

| Path | Role |
|---|---|
| `scripts/ub-tunnel.sh` | CLI wrapper: `on` / `off` / `restart` / `status` / `env` / `run` / `pac-url` |
| `scripts/ub-proxy.pac` | the scoping rules (single source of truth) |
| `scripts/ub-pac-server.py` | minimal HTTP server for the PAC (`/ub-proxy.pac` only) |
| `systemd/user/ub-tunnel.service` | the SOCKS tunnel |
| `systemd/user/ub-pac.service` | the PAC server |
| `desktop-entry/{vivaldi-stable,brave-browser,google-chrome,chromium-browser,com.google.Chrome,com.brave.Browser}.desktop` | copies of the system entries with `--proxy-pac-url` injected; Vivaldi also gets `--remote-debugging-port=9222`, for the tabs in `fuzzel-utils switch` |
| `install.sh` | links `ub-tunnel.sh` to `~/.local/bin/ub-tunnel` |

`install.sh` already symlinks `scripts/` to `~/scripts` and every
`desktop-entry/*.desktop` to `~/.local/share/applications/`, so the new files
deploy automatically.

### Outside the repo (not tracked — remember these when unwinding)

| Path / state | Role |
|---|---|
| `~/.ssh/config` → `Host alpine-arun` | host alias, `HostName 100.124.217.22`, `User arun`, `IdentityFile ~/.ssh/id_ed25519` |
| `alpine-arun:~/.ssh/authorized_keys` | holds `~/.ssh/id_ed25519.pub` (key auth; no password prompts) |
| `~/.local/bin/vivaldi` | CLI wrapper, injects `--remote-debugging-port=9222` and `--proxy-pac-url` |
| `~/.local/share/applications/*.desktop` | symlinks created from `desktop-entry/` |
| `~/.config/systemd/user/ub-{tunnel,pac}.service` | symlinks, enabled |
| `~/.zshrc.local` (`dotfiles/zsh/.zshrc.local`, gitignored) | `UB_PAC_URL` + `brave`/`chrome`/`chromium` aliases |
| dconf `org.gnome.system.proxy` | set to `auto` + PAC URL (harmless; Chromium ignores it) |

---

## 4. Browser setup

Chromium-based browsers on this niri session **ignore the GNOME/GSettings
proxy config** (verified with both manual SOCKS and automatic PAC), and they
**reject `file://` PAC URLs**. The PAC must therefore be passed over HTTP on
the command line.

- **Vivaldi / Brave / Chrome / Chromium:** launched from the patched desktop
  entries, which add
  `--proxy-pac-url=http://127.0.0.1:8899/ub-proxy.pac`.
  Terminal launches: the `vivaldi` wrapper and the `brave`/`chrome`/`chromium`
  aliases do the same. Launching the raw binary bypasses it.
- **Firefox:** works natively — Settings → Network Settings → Automatic proxy
  configuration URL → `http://127.0.0.1:8899/ub-proxy.pac`.
- **Zen:** Firefox-based; configure the same PAC URL in its settings.

A proxy flag is read once per process. If you change the PAC or the launchers,
**fully quit and relaunch** the browser; a running instance keeps its old
config.

---

## 5. Commands

```bash
ub-tunnel status          # service state, PAC port, egress IP
ub-tunnel on              # start the tunnel
ub-tunnel off             # stop the tunnel
ub-tunnel restart         # restart it
ub-tunnel env             # print ALL_PROXY exports
ub-tunnel run CMD ...     # run one command through the tunnel
ub-tunnel pac-url         # print the PAC URL

systemctl --user status ub-tunnel.service ub-pac.service
journalctl --user -u ub-tunnel.service -n 50
journalctl --user -u ub-pac.service -n 50
```

Quick checks:

```bash
curl --socks5-hostname 127.0.0.1:1080 https://api.ipify.org   # expect 175.45.191.x
curl -sS http://127.0.0.1:8899/ub-proxy.pac | head           # PAC body
curl -sS -o /dev/null -w '%{http_code}\n' https://brone.ub.ac.id/  # 403 direct
```

---

## 6. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| UB site 403 in browser, 200 via `curl --socks5-hostname` | browser not using the PAC | relaunch from the patched entry/alias; check the process has `--proxy-pac-url` (`pgrep -af -- '--proxy-pac-url'`) |
| All UB sites fail after login | `ub-tunnel.service` not running | `systemctl --user status ub-tunnel.service`; `ub-tunnel restart` |
| `egress: unreachable` | alpine offline / tailnet down / key rejected | `ssh alpine-arun true`; `tailscale status` |
| PAC port closed | `ub-pac.service` failed | `systemctl --user restart ub-pac.service` |
| Browser shows "proxy server refused connection" | PAC points at a dead SOCKS port | start the tunnel, or switch the PAC to `DIRECT` (see limitations) |
| Works in Firefox, not Chromium | expected — Chromium ignores GSettings | use the patched launcher |
| `siakad.ub.ac.id` unreachable everywhere | ACL limits it to campus LAN; alpine is not on that LAN | not fixable with this tunnel (needs a campus-LAN jump host) |

---

## 7. Known limitations

1. **Static PAC.** `ub-tunnel off` stops SSH but the PAC still sends UB hosts to
   `127.0.0.1:1080`. With the tunnel down, Chromium falls back to `DIRECT`
   after a failed attempt (slow but usually works). If the proxy is reachable
   but the destination is blocked, the browser may surface a hard error
   instead of falling back.
2. **Broad scope.** The PAC covers all of `ub.ac.id`; only `mail.ub.ac.id` and
   `sister.ub.ac.id` were confirmed to need the tunnel. Narrowing the domain
   list reduces the blast radius.
3. **`Restart=always`.** If `alpine-arun` disappears for good, the tunnel
   retries every 3 s indefinitely. Add `StartLimitBurst=`/`StartLimitIntervalSec=`
   to stop the spam.
4. **Cloudflare 403s are not IP blocks.** `akademik`, `selma`, `lib`,
   `repository`, `siam` return 403 to `curl` both direct and proxied — that is
   a bot challenge a real browser passes.
5. **Dead names.** `elearning`, `lms`, `vlm` do not resolve anywhere; treat
   them as retired.

Recommended hardening (not yet applied): make the PAC state-aware — write
`DIRECT`-only rules when the tunnel is off, SOCKS rules when it is on — and
restrict the domain list to hosts that actually need it.

---

## 8. How to unwind

Run these from `~/dotfiles`. Each step is independent; stop wherever you want.

```bash
# 1. Stop and disable the services
systemctl --user disable --now ub-tunnel.service ub-pac.service
rm -f ~/.config/systemd/user/ub-tunnel.service ~/.config/systemd/user/ub-pac.service
systemctl --user daemon-reload

# 2. Remove launcher overrides (repo + deployed symlinks)
rm -f ~/.local/share/applications/{vivaldi-stable,brave-browser,google-chrome,chromium-browser,com.google.Chrome,com.brave.Browser}.desktop
rm -f desktop-entry/{vivaldi-stable,brave-browser,google-chrome,chromium-browser,com.google.Chrome,com.brave.Browser}.desktop

# 3. Remove the CLI link and the install.sh entry
rm -f ~/.local/bin/ub-tunnel
# edit install.sh: delete the `link .../scripts/ub-tunnel.sh .../.local/bin/ub-tunnel` line

# 4. Remove the scripts, units, and this doc
rm -f scripts/ub-tunnel.sh scripts/ub-proxy.pac scripts/ub-pac-server.py
rm -f systemd/user/ub-tunnel.service systemd/user/ub-pac.service
rm -f docs/ub-proxy.md
# if these files were already committed, use `git rm` instead of `rm -f`

# 5. Revert the Vivaldi wrapper (outside the repo)
#    remove `--proxy-pac-url="$UB_PAC"` from ~/.local/bin/vivaldi

# 6. Revert shell aliases (outside the repo, gitignored)
#    delete the UB_PAC_URL + brave/chrome/chromium block from zsh/.zshrc.local

# 7. Revert the desktop proxy setting
gsettings set org.gnome.system.proxy mode 'none'
gsettings set org.gnome.system.proxy autoconfig-url ''

# 8. Optional: remove SSH access
#    edit ~/.ssh/config: delete the `Host alpine-arun` block
ssh alpine-arun 'sed -i "/runsworkspace@gmail.com/d" ~/.ssh/authorized_keys'  # if still reachable

# 9. Fully quit and relaunch every browser
```

After unwinding, `git status` should show only unrelated changes, and
`systemctl --user list-units 'ub-*'` should be empty.

---

## 9. Access details

- Tailscale node: `alpine-arun`, `100.124.217.22`, MagicDNS
  `alpine-arun.tail6fab7a.ts.net`.
- SSH: user `arun`, key auth via `~/.ssh/id_ed25519`; password auth was used
  once to install the key and is no longer needed.
- `alpine-arun` is an Alpine Docker container (`172.19.0.2`) whose NAT egress
  is `175.45.191.x`. It has `wget`/`nc`/`ping`/`nslookup`/`traceroute`, but no
  `curl`, `python3`, or `ip`.
