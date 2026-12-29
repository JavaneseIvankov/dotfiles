# AGENTS.md — Contributor & AI Agent Guide for Dotfiles

Dokumen ini adalah panduan arsitektural tingkat tinggi (*high-level guide*) bagi **AI Agents** dan pengembang yang bertugas memelihara, mengoptimalkan, dan memperluas ekosistem desktop di repositori dotfiles milik **Arundaya**.

Tujuan dokumen ini adalah memberikan pemahaman mendalam tentang **prinsip desain, struktur repositori, dan tata kelola alur kerja** agar setiap perubahan, optimalisasi, maupun integrasi tool baru tetap konsisten dan harmonis dengan filosofi sistem.

---

## 1. Filosofi & Prinsip Desain Sistem

Seluruh konfigurasi dalam repositori ini dibangun di atas prinsip-prinsip inti berikut:

1. **Mouseless & Keyboard-Centric First:**
   - Seluruh interaksi desktop (manajemen jendela, peluncur aplikasi, navigasi workspace, media, hingga seleksi kursor) dirancang untuk dioperasikan sepenuhnya melalui keyboard tanpa menyentuh mouse/touchpad.
   - Navigasi kursor darurat/pointer saat ketiadaan touchpad dikendalikan via keyboard melalui `$MOUSELESS_POINTER`.

2. **Konsistensi Modal Vim & Home-Row Dominance:**
   - Navigasi spasial dan arah selalu berpusat pada tombol *home-row* **`h / j / k / l`**.
   - `Caps Lock` difungsikan ganda (*dual-role*): *tap* untuk `Escape` instan (Vim normal mode), *hold* untuk mengaktifkan layer navigasi internal (`Caps-Nav`).

3. **Pemisahan Peran Modifier & Ergonomic Split:**
   - **Jempol Kiri (Mengetik Teks):** Dialokasikan khusus untuk pengetikan (`Thumb Shift` dan `Thumb Enter`). Jempol kiri **tidak pernah mengendalikan Window Manager**.
   - **Jempol Kanan (Window Management):** Menjadi pengendali utama Window Manager (`$MOD` / `Super`).
   - **In-App Namespace Isolation:** Tombol fisik `Super/Win` ditransformasikan menjadi `Alt` murni untuk aplikasi (`<M-...>` Neovim, Zsh readline, Tmux). Namespace `Alt` **bersih 100% dari shortcut Window Manager**.

4. **Infinite Horizontal Ribbon (Niri as Primary Compositor):**
   - Paradigma utama window tiling berlandaskan ribbon horizontal dinamis ([Niri](https://github.com/YaLTeR/niri)).
   - Hyprland dipertahankan sebagai compositing environment alternatif/cadangan.

---

## 2. Peta Arsitektur Repositori

```
~/dotfiles/
├── specs/             # Single Source of Truth (SSOT) spesifikasi semantik sistem
│   └── keymaps.md     # Spesifikasi kanonikal seluruh shortcut, role, & filosofi
├── kanata/            # Low-level input remapper (evdev / kernel-level transforms)
├── niri/              # Konfigurasi primary Wayland compositor (scrollable tiling)
├── hypr/              # Konfigurasi fallback Wayland compositor (dynamic tiling)
├── quickshell/        # Shell utama: bar, sidebar, menu leader, launcher, notifikasi
├── themes/            # Tema shell, satu file JSON per tema
├── wlr-which-key/     # Cadangan menu leader ($MOD + e) jika Quickshell mati
├── waybar/            # Cadangan status bar
├── swaync/            # Cadangan notifikasi
├── fuzzel/            # Cadangan launcher & menu
├── scripts/           # Modular automation, switcher, renamer, & system utilities
│   └── fuzzel-utils/  # Submodule (repo privat): isi menu jendela dan clipboard, todo cadangan
├── activitywatch/     # Config ActivityWatch (server Rust dan watcher Wayland)
├── systemd/user/      # Unit user, termasuk service shell
├── tests/             # Tes logika, QML, install.sh, dan niri nested
├── pi/                # Pi agent dan profil assistant
├── nvim/ & ModuleVim/ # Text editor configs (Neovim modal editing)
├── docs/              # Desain shell, ADR, runbook
└── install.sh         # Declarative deployment & symlink manager
```

---

## 3. The Core Laws: Tata Kelola Perubahan untuk AI Agents

Setiap agen yang memodifikasi sistem ini **wajib mematuhi 4 hukum dasar berikut**:

### Hukum 1: `specs/keymaps.md` Adalah Single Source of Truth (SSOT)
- Jangan pernah mengubah, menambah, atau memindahkan shortcut keyboard di file konfigurasi konkret (`niri/config.kdl`, `wlr-which-key/config.yaml`, atau `kanata/kanata.kbd`) tanpa **terlebih dahulu merefleksikannya di [`specs/keymaps.md`](specs/keymaps.md)**.
- Gunakan **Role Tokens** semantik (`$TERMINAL`, `$APP_LAUNCHER`, `$CHORD_HELPER`, dll.) untuk merujuk kapabilitas desktop alih-alih melakukan hardcode nama binary di dalam spesifikasi tingkat tinggi.

### Hukum 2: Reproduktibilitas via `install.sh`
- Konfigurasi di mesin pengguna di-deploy melalui symlink dari `~/dotfiles` ke `$HOME` atau `~/.config`.
- Jika kamu membuat modul, direktori konfigurasi baru, atau komponen baru: **selalu daftarkan symlink-nya ke dalam [`install.sh`](install.sh)** agar mesin baru dapat direproduksi secara deterministik.
- **Jangan menulis `/home/<nama>` di config.** Pakai `$HOME` atau `~`; nama user boleh beda di tiap mesin (`tests/home-path.test.mjs` menjaganya). Yang tidak memahami keduanya: `Exec=` di file `.desktop` (pakai `PATH` atau `sh -c "exec ~/…"`) dan `module_path` Waybar (folder dari `scripts/waybar-variant.sh`). Lokasi repo sendiri tetap `~/dotfiles`.
- Langkah opsional di `install.sh` tidak boleh menghentikan sisanya (`tests/install.test.mjs`).

### Hukum 3: Validasi Sintaks Sebelum Memuat Ulang Service
- Jangan pernah merestart daemon sistem (misalnya `kanata.service`) tanpa melakukan *dry-run* / sintaks validation terlebih dahulu (contoh: `kanata --check -c ...`).
- Selalu pastikan status service aktif dan tidak mengalami crash loop (`systemctl --user is-active` dan inspect log jika terjadi anomali).

### Hukum 4: Zero-Conflict & Isolasi Namespace
- Pastikan shortcut baru tidak membajak (*shadowing*) shortcut inti yang sudah ada:
  - Navigasi Niri (`Super + h/j/k/l`)
  - Overview Niri (`Super + Shift + O`)
  - Window focus / recent cycling (`Super + Tab`, `Super + P/N`)
  - Shortcut terminal & in-app Alt (`Alt + f`, `Alt + b`, `<M-j>`, dll.)

---

## 4. Alur Kerja Menambahkan Kemampuan / Tool Baru

Ketika pengguna meminta integrasi workflow baru (misalnya Speech-to-Text / Dictation, tool manajemen baru, atau utilitas visual):

```mermaid
flowchart TD
    A["1. Analisis Kebutuhan & Intent Pengguna"] --> B["2. Perbarui SSOT (specs/keymaps.md)<br/>• Tambah Role Token di Section 2<br/>• Tentukan Binding / Leader Tree"]
    B --> C["3. Buat Script Eksekutor di scripts/<br/>• set -euo pipefail<br/>• Wayland & PipeWire friendly"]
    C --> D["4. Hubungkan ke Compositor / Leader Menu<br/>• Niri hotkey atau wlr-which-key"]
    D --> E["5. Daftarkan Symlink di install.sh"]
    E --> F["6. Verifikasi & Pengujian Non-Destruktif"]
```

1. **Konsultasi SSOT:** Tentukan apakah aksi ini berupa *direct hotkey*, bagian dari *Leader Menu* (`$LEADER`), atau *Kanata low-level layer*.
2. **Modular Scripting:** Simpan logika automasi atau wrapper di direktori `scripts/`. Pastikan skrip mandiri, menangani error dengan baik (`set -euo pipefail`), dan memberikan umpan balik (feedback) visual atau audio yang jelas kepada pengguna (misal via `notify-send`).
3. **Penyambungan (Plumbing):** Hubungkan skrip tersebut ke [`niri/config.kdl`](niri/config.kdl) dan/atau [`wlr-which-key/config.yaml`](wlr-which-key/config.yaml).
4. **Verifikasi:** Uji fungsionalitas dan pastikan tidak ada efek samping terhadap workflow yang telah berjalan.

---

## 5. Standar Komunikasi & Pelaporan

- **Ringkas & Langsung ke Inti:** Berikan penjelasan yang padat, teknis, dan bebas dari basa-basi yang tidak perlu.
- **Tautan Markdown Absolut:** Dalam percakapan, selalu sediakan tautan file yang dapat diklik ke file lokal menggunakan format markdown absolut `[label](file:///absolute/path)` atau tautan simbol `[`Symbol`](file:///absolute/path#L10-L20)`. Di dalam file repo, pakai tautan relatif.
- **Git Commit Hygiene:** Gunakan format *Conventional Commits* (`feat:`, `fix:`, `docs:`, `refactor:`, `chore:`) dengan deskripsi yang jelas dan lingkup (*scope*) yang terisolasi.

## Branch, Rilis, dan Push

- **`dev` adalah desktop yang sedang dipakai.** `~/dotfiles` berada di `dev` dan config-nya di-symlink, jadi merge ke `dev` langsung terasa di desktop. Kerjakan di branch atau worktree lain, jalankan semua tes, baru fast-forward `dev`.
- **Lebih dari satu mesin memakai repo ini.** `git fetch` dulu sebelum mulai dan sebelum push. Jika `origin/dev` lebih baru, rebase di atasnya; jangan force push. Menarik `dev` mengubah desktop mesin itu, jadi itu keputusan pengguna. Layar, mouse, dan sensor tiap mesin berbeda: tes tidak boleh bergantung padanya.
- **Shell punya versi harian sendiri.** Merge ke `dev` tidak mengubah shell yang berjalan; `scripts/shell-release.sh promote` yang memasangnya. Restart shell menghapus notifikasi yang masih tersimpan, jadi beri tahu pengguna dulu.
- **`main` mengikuti `dev` lewat PR** dengan merge commit. Repo tidak punya CI: jalankan `bash tests/run-tests.sh --smoke` sebelum merge.
- **Push `scripts/fuzzel-utils` dulu, baru `dotfiles`.** Repo ini hanya menyimpan penunjuk ke commit-nya. Jangan `git submodule update` di folder yang sedang dipakai, karena itu melepasnya dari branch.
- **`dotfiles` publik.** Periksa kredensial dan data pribadi sebelum push. API key ada di `zsh/.zshrc.local`, yang tidak ikut Git.

## Mesin Baru

`fuzzel-utils` privat, jadi login GitHub dulu. Setelah `install.sh`, bar, notifikasi, dan menu masih memakai tool cadangan sampai shell dipasang dan dipilih:

```sh
gh auth login && gh auth setup-git
git clone https://github.com/JavaneseIvankov/dotfiles.git ~/dotfiles && ~/dotfiles/install.sh
cd ~/dotfiles
scripts/shell-release.sh promote          # tes, lalu jadikan versi harian
scripts/leader-menu.sh on                 # nyalakan shell, sekarang dan setelah login
scripts/bar.sh use quickshell
scripts/notifications.sh use quickshell
scripts/menus.sh use quickshell
scripts/polkit.sh use quickshell          # opsional: jendela password admin
```

`install.sh` tidak memasang program (niri, Quickshell, Go, dan lainnya). ActivityWatch diekstrak ke `~/.local/share/activitywatch`; jika sudah ada, `install.sh` menyalakan `aw-server-rust` dan `aw-awatcher`. Jangan jalankan `aw-qt` bersamanya: server kedua berebut port 5600. Untuk tugas di panel Now: `taskforge` (paket npm `taskforge-md`) dan vault Obsidian di `$TASKFORGE_VAULT`. Yang harus dibawa sendiri: `zsh/.zshrc.local`, login dan ekstensi Pi buatan sendiri di `~/.pi/agent`, gambar tema halftone, dan program di `~/.local/bin`.

## Shell Quickshell

Sebelum mengubah `quickshell/`, baca [`docs/shell-design.md`](docs/shell-design.md): keputusan desain dan aturan yang sudah disetujui, serta semua perintahnya.

## Agent skills

### Project skills

`.agents/skills/` (Pi reads it directly, Claude Code through the symlinks in `.claude/skills/`). `shell-latency`: measuring and removing delay in the Quickshell shell; use it too when adding a window that a key opens.

### Issue tracker

Issues live as local markdown files under `.scratch/<feature-slug>/`. See `docs/agents/issue-tracker.md`.

### Triage labels

Five canonical triage roles mapped to plain label strings. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` at repo root, ADRs in `docs/adr/`. See `docs/agents/domain.md`.
