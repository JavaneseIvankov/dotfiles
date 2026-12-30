# Semantic Keymaps Specification (SSOT)

> **Directive for AI / LLM Generator:**
> Dokumen ini adalah *Single Source of Truth* (SSOT) untuk konfigurasi keyboard shortcut dan workflow desktop saya.
> Ketika saya meminta kamu untuk menghasilkan (*generate*) konfigurasi untuk Window Manager atau Desktop Environment tertentu (seperti Niri, Hyprland, Sway, i3, River, KDE, GNOME, dll.):
> 1. Terjemahkan setiap **Semantic Intent** di bawah ini ke dalam sintaks dan modul native target secara idiomatik.
> 2. Gantikan setiap **Role Token** (`$TERMINAL`, `$APP_LAUNCHER`, dll.) dengan executable atau tool yang sesuai profil target.
> 3. Jika target tidak memiliki padanan fitur 1:1 (misalnya *scrollable column* Niri vs *dwindle tiling* Hyprland), gunakan panduan di [Section 6: Paradigm Translation Matrix](#6-paradigm-translation-matrix-for-ai) untuk mengadaptasinya secara logis.

---

## 0. Hardware & Low-Level Input Remap (Kanata / evdev)

Bagian ini mendefinisikan transformasi tombol fisik laptop di level kernel/evdev menggunakan **Kanata** (sebelumnya `xremap`) sebelum sinyal diterima oleh Window Manager dan aplikasi:

| Tombol Fisik Laptop | Dipetakan Menjadi | Peran / Fungsi Semantik | Alasan Ergonomi & Desain |
| :--- | :--- | :--- | :--- |
| **`Left Alt`** | `Right Shift` (Chord: Space $\rightarrow$ Enter) | **Thumb Shift** | Mengetik huruf kapital & simbol tanpa ketegangan kelingking |
| **`Right Alt`** | `Super` (Left Meta) | **WM Modifier (`$MOD`)** | Jempol kanan memegang kendali penuh Window Manager (0% ubah muscle memory) |
| **`Super / Win`** | `Right Alt` (Mod1) | **In-App Alt** | Disediakan khusus saat aplikasi/terminal membutuhkan tombol `Alt` |
| **`Caps Lock`** | `Escape` (tap) / Nav Modifier (held) | **Dual-Role Esc & Nav** | Tap untuk Escape instan (Vim); tahan untuk navigasi panah tanpa ghosting |
| ~~`Right Alt + C`~~ | — | **Dihapus** | Chord ini memakai posisi `ralt` (= tombol `Super`), jadi membajak `$MOD + c` yang kini milik `$MINIMAP`. Escape kanan tetap lewat `Right Alt + o/p` dan tap `Caps Lock`; (chord `j + k` tetap) |
| **`j + k`** (Chord) | `Escape` | **Home-Row Fast Escape** | Tekan serentak (45ms) saat mengetik teks untuk memicu Escape tanpa menggeser jari dari home row (`defchordsv2`) |
| **`Left Alt + Space`**| `Enter` (Repeatable) | **Thumb Enter** | Menekan Enter tanpa menjangkau kelingking kanan; native layer mapping (repeatable, tanpa batasan durasi/timeout) |

### 0.1. Caps-Nav Layer (Tahan `Caps Lock`, Tap = `Escape`)
Navigasi kursor, aksi undo, dan penghapusan teks dialokasikan pada tombol `Caps Lock` (held) sebagai layer navigasi internal yang independen:

| Tombol saat `Caps Lock` Ditahan | Aksi / Sinyal Output | Posisi Jari | Deskripsi |
| :--- | :--- | :--- | :--- |
| **`h`** | `Left Arrow` ($\leftarrow$) | Tangan Kanan (Home Row) | Navigasi kursor kiri di semua aplikasi |
| **`j`** | `Down Arrow` ($\downarrow$) | Tangan Kanan (Home Row) | Navigasi kursor bawah di semua aplikasi |
| **`k`** | `Up Arrow` ($\uparrow$) | Tangan Kanan (Home Row) | Navigasi kursor atas di semua aplikasi |
| **`l`** | `Right Arrow` ($\rightarrow$) | Tangan Kanan (Home Row) | Navigasi kursor kanan di semua aplikasi |
| **`w`** | `Ctrl + Right Arrow` | Tangan Kiri (Top Row) | Lompat 1 kata ke depan (*word forward*, gaya Vim `w`) |
| **`b`** | `Ctrl + Left Arrow` | Tangan Kiri (Bottom Row) | Lompat 1 kata ke belakang (*word backward*, gaya Vim `b`) |
| **`u`** | `Ctrl + z` | Tangan Kanan (Top Row) | Undo perubahan teks instan dari layer navigasi |
| **`o`** | `Backspace` | Tangan Kanan (Top Row) | Hapus 1 karakter kiri |
| **`p`** | `Ctrl + Backspace` | Tangan Kanan (Top Row) | Hapus 1 kata ke belakang (*word delete*) |

*Catatan:* Mengetuk (*tap*) `Caps Lock` sendirian tetap mengirim sinyal `Escape` murni tanpa delay untuk kebutuhan Vim normal mode.

### 0.2. Single-Thumb Fast Editing Layer (Tahan Jempol Kanan `Right Alt`)
Aksi penghapusan teks cepat satu tangan kanan dialokasikan pada jempol kanan (`Right Alt` / `Super`) melalui Kanata `ralt-layer` dengan aturan **`fork`**. Hal ini memastikan shortcut hanya aktif saat ditekan tanpa tombol `Left Shift`, dan otomatis memancarkan `Super + Shift + O` saat tombol kelingking kiri ditekan sehingga shortcut Niri seperti `toggle-overview` tidak pernah terganggu:

| Tombol Trigger | Aksi / Sinyal Output | Posisi Jari | Syarat Modifier | Deskripsi |
| :--- | :--- | :--- | :--- | :--- |
| **`Right Alt + o`** | `Backspace` | Kanan (Top Row) | Murni `Right Alt` (`fork`) | Hapus 1 karakter kiri (jari manis, sangat ergonomis) |
| **`Right Alt + p`** | `Ctrl + Backspace` | Kanan (Top Row) | Murni `Right Alt` (`fork`) | Hapus 1 kata ke belakang (*word delete*, jari kelingking) |

*Keunggulan Arsitektur:*
- **Bebas Foreshadowing:** Dilindungi oleh aturan `fork`, penekanan `Left Shift + Right Alt + O` akan langsung melepaskan aksi Backspace dan meneruskan kombinasi murni `Super + Shift + O` ke Niri untuk mengaktifkan `toggle-overview`.
- **Zero-Delay One-Handed:** Menghapus karakter maupun kata hanya dengan satu tangan kanan secara instan tanpa perlu menahan jempol kiri.

### 0.3. Dual-Thumb Layer (Tahan Kedua Jempol Fisik: `Left Alt` + `Right Alt`)
Layer ini diaktifkan secara independen melalui kanata `defchordsv2` saat kedua jempol fisik (`Left Alt` dan `Right Alt`) ditekan bersamaan. Kanata mengalihkan state ke layer `dual-thumb` secara internal **tanpa memancarkan modifier OS** (`Super` maupun `Shift`), sehingga tidak terjadi konflik (*zero conflict*) dengan namespace Window Manager Niri. Artinya: **jempol kiri = Shift, jempol kanan = Super, keduanya = `Alt` untuk aplikasi.**

| Tombol saat Kedua Jempol Ditahan | Aksi Semantik | Posisi Jari | Deskripsi |
| :--- | :--- | :--- | :--- |
| **`o`** | `Backspace` | Tangan Kanan (Top Row) | Hapus 1 karakter kiri (jari manis) |
| **`p`** | `Ctrl + Backspace` | Tangan Kanan (Top Row) | Hapus 1 kata ke belakang (*word delete*, jari kelingking) |
| **`u`** | `Ctrl + z` | Tangan Kanan (Top Row) | Undo teks instan (telunjuk) |
| **`s`** | `Launch Terminal` (`$TERMINAL`) | Tangan Kiri (Home Row) | Memancarkan `Super + Return` untuk men-trigger Niri native spawn Kitty |
| **`a`** | Sidebar System (`$AI_SIDEBAR`) | Tangan Kiri (Home Row) | Memancarkan `Ctrl + Alt + Super + a`, yang hanya dipakai Niri untuk ini. Jempol kanan saja + `a` = Waiting |
| **huruf lain, angka, tanda baca, `Enter`** | `Alt` + tombol itu | Kedua tangan | Pane tmux (`h` / `j` / `k` / `l`), Zsh, Neovim |

- **Urutan jempol tidak berpengaruh.** Yang sudah telanjur ditahan (Shift atau Super) dilepas dulu untuk tombol itu, jadi `u` selalu undo dan `o` selalu menghapus.
- **Jempol yang tinggal satu kembali ke artinya sendiri:** huruf kapital lalu cepat-cepat `$MOD + j` tetap `$MOD + j`.
- **Hanya cara lain menekan `Alt`.** Tidak ada yang bergantung padanya: tanpa kanata, tombol `Alt` biasa melakukan hal yang sama.
- **Mencoba perubahan di `kanata/kanata.kbd`:** `scripts/kanata-try` memakainya 60 detik, lalu yang lama kembali sendiri kecuali kata `keep` berhasil diketik. Darurat: `Ctrl` kiri + `Space` + `Esc` (posisi fisik) mematikan kanata, dan keyboard jadi keyboard biasa. Tesnya `tests/kanata.test.py`: kanata yang asli dengan keyboard buatan.

*Catatan Arsitektur & Migrasi dari xremap:*
- **Akar Masalah di xremap:** Pada `xremap`, evdev scancode `KEY_LEFTSHIFT` (pinky) dan `KEY_RIGHTSHIFT` (thumb) disatukan menjadi `Modifier::Shift`. Akibatnya, kombinasi chord dua jempol tidak dapat dibedakan dari kombinasi `Super + Shift` pinky, sehingga membajak shortcut Niri (`toggle-overview`).
- **Solusi Kanata:** Kanata mengisolasi chord fisik di level `defchordsv2` dan beralih ke layer `dual-thumb` mandiri. Ketika tombol kelingking kiri `Left Shift` ditekan bersama `Right Alt` (Super) dan `O`, Kanata meneruskan event modifier murni ke Niri sebagai `Super + Shift + O`, mempertahankan fungsionalitas Niri 100%.

---

## 1. Filosofi & Konteks Ergonomi

* **Modifier Utama Window Manager (`$MOD`):** Default adalah **`Super`** (Mod4).
  * **Pemisahan Peran Dua Jempol:**
    * **Jempol Kiri:** Khusus untuk **Mengetik Teks** (`Left Alt` $\rightarrow$ **Shift** / Space). Tidak pernah mengontrol WM.
    * **Jempol Kanan:** Khusus untuk **Window Management** (`Right Alt` $\rightarrow$ **Super** / `$MOD`).
    * **Hasil:** Muscle memory jempol kanan tetap identik seperti saat memakai Niri/WM sebelumnya, tetapi sinyal yang dikirim ke sistem adalah **`Super`**.
* **Kebebasan Tombol `Alt` (In-App Namespace):**
  * Karena seluruh aksi WM ditangani oleh sinyal `Super`, namespace `Alt` **bersih 100% untuk aplikasi**:
    * Navigasi shell ZSH/Bash (`Alt+f`, `Alt+b`, `Alt+d`, `Alt+.`).
    * Manipulasi baris kode di Neovim (`<M-j>`, `<M-k>`).
    * Navigasi pane Tmux dan history browser (`Alt+Left/Right`).
    * Akses ke `Alt` di laptop dilakukan melalui tombol fisik `Super/Win` (kiri bawah).
* **Filosofi Navigasi:** 
  * Menjaga tangan tetap di *home row* (Vim navigation `h / j / k / l`).
  * **Konsistensi Vim `L`:** Tombol `$MOD + l` **mutlak dialokasikan untuk Focus Right**. Fungsi Lock Screen dialihkan sepenuhnya ke dalam Leader Menu (`$LEADER -> p -> l`).
  * *Mouseless principle*: Minimalkan penggunaan mouse/touchpad; sediakan keyboard navigation (`$MOUSELESS_POINTER`) jika interaksi kursor dibutuhkan.
* **Pendekatan Layout:**
  * Di Niri: Berbasis *Infinite Horizontal Ribbon* (kolom horizontal dinamis).
  * Di Tiling WM konvensional: Terjemahkan kolom ke window/container focus terdekat atau *tabbed/stacked grouping*.

---

## 2. Capability Providers & Semantic Roles

Daftar peran abstrak sistem dan implementasi default pada sistem saat ini (Linux / Wayland):

| Role Token | Kebutuhan / Peran | Implementasi Default | Catatan & Alternatif Umum |
| :--- | :--- | :--- | :--- |
| `$TERMINAL` | Terminal emulator utama | `kitty` | `foot`, `alacritty`, `ghostty` |
| `$DROPDOWN_TERMINAL` | Terminal dropdown quick-access (overlay) | `kitten quick-access-terminal` | Konfigurasi: [`kitty/quick-access-terminal.conf`](../kitty/quick-access-terminal.conf) |
| `$APP_LAUNCHER` | Application launcher | `~/scripts/menus.sh apps` | Quickshell; pindah semua menu: `menus.sh use quickshell\|fuzzel`. fuzzel otomatis dipakai jika shell mati |
| `$AI_SIDEBAR` | Sesi AI: daftar, status, lompat | `~/scripts/shell-ipc.sh sidebar` (Quickshell) | - |
| `$CHORD_HELPER` | Multi-step chord / Leader menu | `~/scripts/leader-menu.sh` (Quickshell, cadangan `wlr-which-key`) | Native WM submap / mode |
| `$WINDOW_SWITCHER` | Pencari & switcher window aktif | `~/scripts/menus.sh switch` | Rofi window, WM native focus |
| `$WINDOW_RENAMER` | Mengubah alias nama window | `~/scripts/menus.sh rename-window` | Custom script |
| `$WORKSPACE_RENAMER`| Mengubah nama/label workspace | `~/scripts/menus.sh rename-workspace-current` | Custom script |
| `$TAB_RENAMER` | Mengubah alias nama tab browser aktif | `~/scripts/menus.sh rename-tab` | Keluar dengan notifikasi jika window fokus bukan browser |
| `$FILE_MANAGER` | File manager utama | `yazi` (`kitty -o confirm_os_window_close=0 --class yazi yazi`) | `thunar`, `nautilus`, `dolphin` |
| `$FILE_PICKER` | Pencari file cepat berbasis fuzzy | `~/scripts/menus.sh file-explorer` | Fzf picker, Walker |
| `$BROWSER` | Web browser utama | `vivaldi-stable --remote-debugging-port=9222` | Chromium / Firefox |
| `$MOUSELESS_POINTER`| Kontrol mouse via keyboard | `wl-kbptr -o modes=floating,click -o mode_floating.source=detect` | - |
| `$BAR_TOGGLER` | Toggle status bar | `~/scripts/bar.sh toggle` (Quickshell; pindah bar: `bar.sh use quickshell\|waybar`) | Waybar sebagai cadangan, otomatis dipakai jika shell mati |
| `$TASKBAR` | Tombol jendela di status bar untuk jalur pointer (klik = fokus jendela), hanya jendela workspace aktif di masing-masing monitor (`only_current_workspace` aktif) | Bar Quickshell (`quickshell/modules/bar/LeftItems.qml`); di Waybar modul `cffi/niri-taskbar` (`~/.local/lib/waybar/libniri_taskbar.so`, dibangun oleh `~/scripts/build-niri-taskbar.sh`) | `wlr/taskbar` |
| `$BAR_MODE` | Mode geometri status bar: dock (full-bleed) ↔ float (island melayang) | `~/scripts/bar.sh mode` (berlaku untuk bar Quickshell dan Waybar) | - |
| `$THEME_PICKER` | Memilih tampilan shell (warna, bentuk, ukuran, font) | `~/scripts/theme.sh pick` | `theme.sh use NAMA`; isi tema ada di `themes/` |
| `$FOCUS_GUARD` | Guard fokus window baru (anti focus-stealing) | `~/scripts/niri-focus-guard.sh toggle` (`on` / `off` / `status` juga tersedia) | Hanya mengatur `open-focused`; window lama tidak berubah |
| `$SCREEN_LOCKER` | Pengunci layar | `swaylock` | `hyprlock` |
| `$NOTIFICATION_CENTER`| Notifikasi dan panelnya | `~/scripts/notifications.sh toggle` (Quickshell; pindah: `notifications.sh use quickshell\|swaync`) | swaync sebagai cadangan, otomatis dipakai jika shell mati |
| `$TASK_TRACKER` | Manajemen tugas & waktu | `flatpak run com.super_productivity.SuperProductivity` | SuperProductivity |
| `$AI_PROMPT` | Asisten AI instan | Browser membuka ChatGPT temporary chat | Web/CLI AI tool |
| `$IM_MESSENGER` | Aplikasi pesan instan | PWA Brave: `brave-browser --app=https://web.whatsapp.com/` (app_id: `brave-web.whatsapp.com__-Default`) | `whatsapp-for-linux`, native client |
| `$MINIMAP` | Peta mini workspace/window (overlay layer) | `nirimap` (fork lokal + `nirimapctl`, dikontrol lewat socket) | Niri Overview, minimap lain |
| `$NOTE_APP` | Catatan / knowledge base | `~/.local/bin/obsidian` (AppImage, app_id: `md.obsidian.Obsidian`) | `flatpak run md.obsidian.Obsidian`, Logseq |
| `$DICTATION` | Speech-to-text multi-bahasa (cloud fast & akurat) | `hyprwhspr-id record toggle` | Groq Whisper Large v3 Turbo via hyprwhspr-id (auto-detect ID/EN, `language: null`) |
| `$DICTATION_EN` | Speech-to-text English (offline ultra-fast) | `hyprwhspr record toggle` | NVIDIA Parakeet TDT via hyprwhspr |
| `$DICTATION_CTL` | Kontrol & indikator dikte untuk jalur pointer (toggle / cancel / status bar) | `~/scripts/dictation-ctl toggle id\|en`, `cancel`, `waybar` | Modul Waybar `custom/dictation` |
| `$DICTATION_MOUSE` | Tombol samping mouse untuk dikte dengan tap/hold (mode `auto`) | `dictation-mouse.service` (`~/dotfiles/scripts/dictation-mouse`, evdev tanpa grab) | - |
| `$DOC_VIEWER` | Viewer dokumen & gambar (PDF/EPUB/CBZ/DjVu/XPS) | `lektra` | `sioyek`, `zathura`; keymap app-level: [`lektra/KEYMAPS.md`](../lektra/KEYMAPS.md) |
| `$CLIPBOARD` | Pengelola riwayat clipboard (teks & gambar) | `~/scripts/menus.sh cliphist` | `cliphist` + `wl-copy` |
| `$PROCESS_KILLER` | Pencari & penghenti proses interaktif | `~/scripts/menus.sh pkill` | `ps` + `kill` |
| `$TODO_MANAGER` | Satu hal yang sedang dikerjakan (nama dan waktunya di bar), dipilih dari tugas di vault atau diketik | `~/scripts/menus.sh focus` | Tanpa shell: daftar lama `menus.sh todo` (`~/.cache/todo.cache`) |
| `$QUICK_CAPTURE` | Parkir pikiran yang lewat (satu catatan di `20-Inbox` vault) dan lihat yang sudah diparkir | `~/scripts/menus.sh park` | fuzzel jika shell mati |
| `$TASK_STORE` | Tugas di vault Obsidian: baca, tambah, selesaikan | `~/scripts/tasks.sh` (memakai `taskforge`; vault dari `$TASKFORGE_VAULT`) | - |
| `$CALENDAR` | Kalender bulan di bawah jam (klik jam juga membukanya) | `~/scripts/menus.sh calendar` | `cal` di terminal jika shell mati |

Shortcut di niri tidak memanggil perintah di atas langsung, tetapi `~/scripts/shell-key <nama>`, yang memberi tahu shell lewat socket dalam 6 ms. Skrip di tabel tetap jalur untuk menu leader, bar, dan cadangan jika shell tidak menjawab.

---

## 3. Core Keymaps (Direct Bindings)

### 3.1. Application Launchers & Core Utilities
Hanya aksi peluncur berfrekuensi tinggi (reflex) yang dipertahankan di level flat:

| Shortcut | Semantic Intent | Target Role / Command | Deskripsi |
| :--- | :--- | :--- | :--- |
| `$MOD + Return` / `$MOD + Shift + s` | `launch` | `$TERMINAL` | Buka terminal utama |
| `$MOD + s` | `toggle` | `$DROPDOWN_TERMINAL` | Toggle dropdown quick-access terminal (`hide_on_focus_loss=yes`) |
| `$MOD + d` | `launch` | `$APP_LAUNCHER` | Buka launcher aplikasi |
| `$MOD + w` | `launch` | `$WINDOW_SWITCHER` | Buka switcher window aktif |
| `$MOD + v` | `launch` | `$CLIPBOARD` | Buka riwayat clipboard (juga di `$LEADER ➜ c`) |
| `$MOD + t` | `launch` | `$TODO_MANAGER` | Panel Now: pilih tugas dari vault, atau ketik apa saja (`proposal 25m`), lalu `Enter` untuk mulai sekarang. Yang sedang berjalan ada di atas daftar, dengan tombolnya sendiri. Tombolnya di §5.2, yang bisa diketik di §5.4 |
| `$MOD + m` | `switch` | `$TODO_MANAGER` `switch` | Ganti giliran: yang berikutnya dari yang dipegang di Now jalan, yang tadi jalan menunggu di sampingnya. Tidak membuka apa pun, dan tanpa yang lain di samping tidak melakukan apa-apa. Memegang lebih dari satu dimulai dengan `Shift + Enter` di Now. Rinciannya di `specs/keymaps.md` Tethershell |
| `$MOD + Shift + t` | `launch` | `$QUICK_CAPTURE` | Parkir: ketik yang kepikiran, `Enter`, kembali ke window tadi. Ketikan yang ditinggal (panel lain, klik di luar) masih ada saat dibuka lagi; `Esc` membuangnya. Di bawahnya yang sudah diparkir; `Enter` di salah satunya membuka catatannya |
| `$MOD + e` | `helper` | `$CHORD_HELPER` | Buka leader key menu (`$LEADER`, lihat Section 5) |
| `$MOD + a` | `toggle` | `$AI_SIDEBAR` `key` | Buka/tutup sidebar di tab Waiting: semua yang menunggu kamu, yaitu sesi AI dan notifikasi dalam satu daftar. Panah memilih, `Enter` lompat ke sesi (yang sudah terpilih: yang namanya sedang disebut "… needs you", kalau tidak ada yang paling lama menunggu), `p` pin, `Esc` mengembalikan fokus. Mouse: klik tombol "waiting" di kanan bar, klik kanan = `jumpToWaiting` |
| `$MOD + Shift + a` / `Ctrl + Alt + $MOD + a` | `toggle` | `$AI_SIDEBAR` `systemKey` | Buka/tutup sidebar di tab System. Yang kedua dikirim kanata untuk kedua jempol + `a` (§0.3) |
| `$MOD + g` | `launch` | `$MOUSELESS_POINTER` | Aktifkan keyboard grid pointer navigation (`wl-kbptr`) |
| `$MOD + Space` / `$MOD + Alt + i` | `voice:dictate` | `$DICTATION` | Dikte suara multi-bahasa (Groq Whisper Turbo, auto-detect Bahasa/English): Tap toggle, Hold push-to-talk |
| `$MOD + Grave` / `$MOD + Alt + d` | `voice:dictate:en` | `$DICTATION_EN` | Dikte English instan (Parakeet TDT offline): Tap toggle, Hold push-to-talk |
| `$MOD + c` (hold) / `$MOD + Shift + c` (toggle) | `view:minimap:toggle` | `$MINIMAP` | **Hold** = tampil selama `c` ditahan; **toggle** = tetap tampil sampai ditekan lagi. **Manual-only:** tidak muncul sendiri karena aktivitas (fokus, workspace, window baru) |
| `$MOD + Shift + /` | `help` | `show_hotkey_overlay` | Tampilkan overlay daftar shortcut |

> *Catatan Minimap:* overlay berjalan `manual_only = true` (build fork), jadi event niri — pindah fokus, ganti workspace, window baru, layout berubah — **tidak** memunculkannya; pemicu hanya kontrol eksplisit: `$MOD + c`, `$MOD + Shift + c`, atau `nirimapctl show|hide|toggle` lewat `~/scripts/nirimap-ctl.sh`. Pelepasan `c` dikirim kanata sebagai fake key `Pause` (`$MOD + Pause` → `hold-end`) sebab niri tidak punya binding key-release; `Pause` dipilih agar tidak ada huruf yang disintesis dan `Print` (screenshot) tetap utuh. Alias kanata `c-esc` (yang dulu memetakan `$MOD + c` ke `Escape`) **dihapus** agar posisi `c` bebas; Escape tetap tersedia lewat tap `Caps Lock`, `Right Alt + c`, dan chord `j + k`. Proses `nirimap` resident (`spawn-at-startup`) sehingga show/hide ~25 ms.
>
> Karena niri tidak punya binding *key-release*, hold diimplementasikan di kanata: penekanan diteruskan sebagai `c` (niri: `$MOD + c` → `hold-start`), dan saat `c` dilepas kanata mengirim fake key `Pause` (niri: `$MOD + Pause` → `hold-end`). Huruf tidak dipakai sebagai carrier; `Pause` dipilih karena `Print` sudah dipakai untuk `screenshot-screen` dan function key tidak dicocokkan niri pada jalur ini. Helper memakai penanda *armed* supaya pelepasan pada combo toggle tidak membatalkan toggle. Proses `nirimap` resident (`spawn-at-startup`) sehingga show/hide ~25 ms, bukan cold start ~250 ms.
> *Catatan Dikte:* Saat mikrofon sedang aktif merekam, menekan **`Escape`** (atau tap `Caps Lock`) akan membatalkan sesi secara kontekstual (*discard audio & abort* tanpa menyuntikkan teks).
>
> *Dikte tanpa keyboard (jalur pointer):* klik dulu text field tujuan, lalu picu dikte dari mouse. Teks masuk ke window yang fokus, dan kedua jalur di bawah tidak mengambil fokus keyboard.
>
> | Input pointer | Semantic Intent | Target Role / Command | Deskripsi |
> | :--- | :--- | :--- | :--- |
> | Mouse Forward (tombol samping depan) | `voice:dictate` | `$DICTATION_MOUSE` → `$DICTATION` | Dikte multi-bahasa: Tap toggle, Hold push-to-talk (sama dengan `$MOD + Space`) |
> | Klik kiri + kanan bersamaan (≤ 25 ms) | `voice:dictate` | `mouse-chord.service` → `$DICTATION_MOUSE` → `$DICTATION` | Pengganti Mouse Forward untuk mouse tanpa tombol samping. Mati sampai dipilih per mesin: `mouse-chord on` |
> | Mouse Back (tombol samping belakang) | `voice:dictate:en` | `$DICTATION_MOUSE` → `$DICTATION_EN` | Dikte English: Tap toggle, Hold push-to-talk (sama dengan `$MOD + Grave`) |
> | Waybar `custom/dictation`: klik kiri / kanan / tengah | `voice:dictate` / `voice:dictate:en` / `voice:cancel` | `$DICTATION_CTL toggle id` / `toggle en` / `cancel` | Indikator status (idle · merekam ID/EN · mentranskripsi) sekaligus tombol. Jika `hyprwhspr-id.service` tidak terpasang, satu-satunya instance (`hyprwhspr`) menjawab keduanya |
>
> Tombol samping dibaca oleh `$DICTATION_MOUSE` langsung dari evdev, **tanpa grab** dan dengan hotplug, jadi berlaku untuk **mouse apa pun** yang punya tombol samping tanpa perlu nama device. Daemon ini menjalankan ulang aturan mode `auto` hyprwhspr: ambang 400 ms, tap mematikan rekaman hanya jika rekaman itu tidak dimulai oleh tap yang sama. Aturan ini perlu ditulis ulang karena kontrol eksternal hyprwhspr (`record start/stop`) tidak memakai logika tap/hold. Niri mem-bind `MouseBack`/`MouseForward` ke no-op hanya untuk menelan klik dari aplikasi. Konsekuensinya, Back/Forward di browser tidak lagi lewat tombol mouse (`Alt + Left/Right` tetap berfungsi). Penekanan untuk satu instance ditolak (notifikasi) selama instance lain sedang merekam, supaya dua mic tidak berjalan bersamaan. Jika `hyprwhspr-id.service` tidak terpasang, kedua tombol memakai satu-satunya instance (`hyprwhspr`).
>
> *Chord klik kiri + kanan:* kanata terpisah ([`kanata/mouse-chord.kbd`](../kanata/mouse-chord.kbd)) hanya mengambil mouse yang disebut di sana dan mengirim Mouse Forward; keyboard dan mouse lain tidak tersentuh. Harganya: klik yang ditahan mulai ±25 ms lebih lambat. Gerakan dan scroll tidak tertunda.
> *Catatan:* Utilitas file manager, file picker, renamer, dan toggle bar telah di-collapse ke dalam **Leader Menu (`$LEADER`)** di Section 5 untuk menghemat namespace tombol.
>
> *Catatan Kunci Layar:* di laptop, layar dikunci sebelum setiap sleep, juga saat tutupnya ditutup: `lock-before-sleep.service` (`swayidle`, dari paket Fedora) menjalankan [`scripts/lock-before-sleep`](../scripts/lock-before-sleep), dan sleep menunggu sampai niri melaporkan layar benar-benar tertutup (paling lama 5 detik). `loginctl lock-session` memakai jalur yang sama. Mati sampai dipilih per mesin: `systemctl --user enable --now lock-before-sleep`.
>
> *Catatan Idle:* `idle.service` mengunci layar setelah 5 menit tanpa input, mematikan layar 30 detik kemudian, dan menidurkan laptop setelah 15 menit hanya saat memakai baterai. Mati sampai dipilih per mesin: `systemctl --user enable --now idle`.
>
> *Catatan Viewer:* `$MOD + o` **tidak** dipakai. Posisi `o` sudah diinhibit kanata `ralt-layer` (`Right Alt + o` → `Backspace`), jadi kombinasi itu tidak pernah sampai ke compositor (lihat §0.2). Peluncuran viewer dokumen (`$DOC_VIEWER`) lewat **Leader Menu** `$LEADER → v`. Di lektra sendiri, `o` = file picker, `Shift+O` = recent files, dan `f` = follow link (paritas sioyek). Forward/reverse search LaTeX memakai lektra `--synctex-forward` (nvim vimtex) dan `[synctex].editor_command` (`kitty nvim +%l %f`).

### 3.2. Window Navigation (Focus)
| Shortcut | Semantic Intent | Target / Arah | Deskripsi |
| :--- | :--- | :--- | :--- |
| `$MOD + h` / `$MOD + Left` | `focus:direction` | `left` | Pindah fokus ke kolom/window kiri |
| `$MOD + l` / `$MOD + Right`| `focus:direction` | `right` | Pindah fokus ke kolom/window kanan |
| `$MOD + j` / `$MOD + Down` | `focus:direction` | `down` | Pindah fokus ke window/workspace bawah |
| `$MOD + k` / `$MOD + Up` | `focus:direction` | `up` | Pindah fokus ke window/workspace atas |
| `$MOD + Home` | `focus:boundary` | `first` | Lompat ke kolom paling awal |
| `$MOD + End` | `focus:boundary` | `last` | Lompat ke kolom paling akhir |

### 3.3. Window & Column Movement
| Shortcut | Semantic Intent | Target / Arah | Deskripsi |
| :--- | :--- | :--- | :--- |
| `$MOD + Shift + h` / `Left` | `move:direction` | `left` | Pindahkan kolom/window ke kiri |
| `$MOD + Shift + l` / `Right`| `move:direction` | `right` | Pindahkan kolom/window ke kanan |
| `$MOD + Shift + j` / `Down` | `move:direction` | `down` | Pindahkan window ke bawah |
| `$MOD + Shift + k` / `Up` | `move:direction` | `up` | Pindahkan window ke atas |
| `$MOD + Ctrl + Home` | `move:boundary` | `first` | Pindahkan kolom ke posisi paling awal |
| `$MOD + Ctrl + End` | `move:boundary` | `last` | Pindahkan kolom ke posisi paling akhir |

### 3.4. Window State & Canvas Display
| Shortcut | Semantic Intent | Aksi / State | Deskripsi |
| :--- | :--- | :--- | :--- |
| `$MOD + q` | `window:action` | `close` | Tutup window aktif secara aman |
| `$MOD + f` | `window:action` | `maximize_column` | Maksimalkan lebar kolom aktif |
| `$MOD + Shift + f` | `window:action` | `fullscreen` | Toggle fullscreen sejati |
| `$MOD + Ctrl + f` | `window:action` | `expand_column_available` | Perluas kolom mengisi ruang layar yang tersisa (fill available space) |
| `$MOD + Ctrl + v` | `window:action` | `toggle_float` | Toggle mode floating pada window aktif |
| `$MOD + Shift + v` | `window:action` | `switch_focus_floating_tiling` | Tukar fokus antara layer floating & tiling |
| `$MOD + Shift + p` | `window:sticky_float` | `toggle_follow` | Tandai window floating agar ikut pindah ke workspace yang difokuskan (PiP / webcam). Tiled window otomatis difloatkan dulu |
| `$MOD + Shift + x` | `focus:new_window_guard` | `toggle` | Cegah window baru otomatis mengambil fokus; window yang sudah terbuka tidak berubah |
| `$MOD + Shift + o` | `canvas:action` | `toggle_overview` | Buka / tutup tampilan overview kanvas |

> *Catatan Focus Guard:* `$MOD + Shift + x` memanggil [`scripts/niri-focus-guard.sh`](../scripts/niri-focus-guard.sh) yang menulis [`niri/focus-guard.kdl`](../niri/focus-guard.kdl), memvalidasi config penuh, lalu meminta Niri reload. Saat OFF file kosong; saat ON berisi `window-rule { open-focused false }`. Ini hanya menahan fokus otomatis saat window dibuka; bukan pembekuan fokus, dan aplikasi masih bisa meminta aktivasi lewat xdg-activation. Window yang sudah terbuka tidak terpengaruh.

> *Catatan Sticky Float:* Niri belum punya pinned/sticky window native ([issue #932](https://github.com/niri-wm/niri/issues/932)); tiap workspace punya floating layer sendiri. `$MOD + Shift + p` memanggil [`scripts/niri-sticky.sh`](../scripts/niri-sticky.sh) yang menyimpan id window dan memindahkannya ke workspace aktif lewat IPC niri (daemon dijalankan via `spawn-sh-at-startup`). Batasan: window hanya diikuti selama tetap floating dan hanya antar-workspace di monitor yang sama; window fullscreen tetap menutupinya di atas floating layer.

### 3.5. Layout & Sizing Adjustments
| Shortcut | Semantic Intent | Parameter | Deskripsi |
| :--- | :--- | :--- | :--- |
| `$MOD + r` | `size:preset` | `switch_width_preset`| Rotasi preset lebar kolom (1/3, 1/2, 2/3) |
| `$MOD + Ctrl + r` | `size:reset` | `reset_window_height`| Reset tinggi window ke default |
| `$MOD + [` | `column:group` | `consume_or_expel_left`| Masukkan / keluarkan window dari kolom kiri |
| `$MOD + ]` | `column:group` | `consume_or_expel_right`| Masukkan / keluarkan window dari kolom kanan |
| `$MOD + ,` | `column:group` | `consume_into_column`| Tarik window kanan ke bawah kolom aktif |
| `$MOD + .` | `column:group` | `expel_from_column`| Lepas window paling bawah ke kolom baru |
| `$MOD + -` / `$MOD + =` | `size:adjust_width` | `-10%` / `+10%` | Kecilkan / lebarkan kolom sebesar 10% |
| `$MOD + Shift + -` / `=` | `size:adjust_height`| `-10%` / `+10%` | Pendekkan / tinggikan window sebesar 10% |

### 3.6. Workspace Navigation & Organization
| Shortcut | Semantic Intent | Target | Deskripsi |
| :--- | :--- | :--- | :--- |
| `$MOD + 1..9` | `workspace:goto` | `index 1..9` | Pindah fokus ke workspace nomor 1..9 |
| `$MOD + Shift + 1..9`| `workspace:send` | `index 1..9` | Pindahkan kolom/window ke workspace 1..9 |
| `$MOD + Page_Down` / `u` | `workspace:cycle` | `down / next` | Pindah fokus ke workspace bawah/berikutnya |
| `$MOD + Page_Up` / `i` | `workspace:cycle` | `up / prev` | Pindah fokus ke workspace atas/sebelumnya |
| `$MOD + Shift + Page_Down` / `Shift + u` | `workspace:move_item` | `down / next` | Pindahkan kolom ke workspace bawah |
| `$MOD + Shift + Page_Up` / `Shift + i` | `workspace:move_item` | `up / prev` | Pindahkan kolom ke workspace atas |
| `$MOD + Ctrl + Page_Down` / `Ctrl + u` | `workspace:reorder` | `down` | Geser urutan workspace ke arah bawah |
| `$MOD + Ctrl + Page_Up` / `Ctrl + i` | `workspace:reorder` | `up` | Geser urutan workspace ke arah atas |

### 3.7. Quick Recent Windows Switcher
Popup switcher berbasis riwayat fokus baru-baru ini:
| Shortcut | Semantic Intent | Deskripsi |
| :--- | :--- | :--- |
| `$MOD + Tab` / `$MOD + n` | `recent_windows:next` | Pilih window berikutnya di daftar recent |
| `$MOD + Shift + Tab` / `$MOD + p` | `recent_windows:prev` | Pilih window sebelumnya di daftar recent (`$MOD + c` kini milik `$MINIMAP`) |

### 3.8. System, Session, & Hardware Fallbacks
Hanya aksi level sistem fundamental yang dipertahankan di level flat:

| Shortcut | Semantic Intent | Target / Payload | Deskripsi |
| :--- | :--- | :--- | :--- |
| `Print` | `screenshot:screen_file` | `file` | Tombol hardware fallback: tangkap layar penuh ke file |
| `$MOD + Escape` | `system:input` | `toggle_key_inhibit` | Toggle keyboard shortcuts inhibitor. Juga jalan keluar dari panel shell yang macet (§5.2.2) |
| `Ctrl + $MOD + Delete`| `session:quit` | `confirm_exit` | Tampilkan konfirmasi keluar sesi |

> **Catatan Mnemonic Chord:**
> - Aksi **Screenshot** (Area, Full, Window) dipindahkan ke `$LEADER ➜ [s]`.
> - Aksi **Lock Screen** dan **Suspend** dipindahkan ke `$LEADER ➜ [p]` (agar `$MOD + l` mutlak untuk Vim Focus Right).
> - Aksi **Power off monitors** dipindahkan ke `$LEADER ➜ [p] ➜ [m]`.

---

## 4. Mouse & Touchpad Bindings

| Event / Gesture | Semantic Intent | Deskripsi |
| :--- | :--- | :--- |
| `MiddleClick` | `canvas:action:toggle_overview` | Klik tengah mouse membuka overview |
| `$MOD + WheelDown` / `WheelUp` | `workspace:cycle:down` / `up` | Ganti workspace lewat scroll |
| `$MOD + Ctrl + WheelDown` / `WheelUp` | `workspace:move_item:down` / `up`| Pindahkan kolom ke workspace via scroll |
| `$MOD + WheelRight` / `WheelLeft` | `focus:direction:right` / `left` | Pindah kolom horizontal via scroll |
| `$MOD + Ctrl + WheelRight` / `WheelLeft`| `move:direction:right` / `left` | Pindahkan kolom horizontal via scroll |

---

## 5. Hierarchical Chord / Leader Key Tree

> **Trigger:** `$MOD + e` (`$LEADER`)
> **Instruksi untuk AI:**
> - Jika target mendukung GUI helper (seperti `wlr-which-key`), hasilkan format menu/submenu YAML yang sesuai.
> - Jika target adalah WM native tanpa helper (Hyprland / Sway / i3), terjemahkan hirarki ini menjadi rantai `submap` / `mode` native.
> - Pastikan tombol `Escape` di setiap level mengembalikan state ke default.

```
$LEADER ($MOD + e)
├── [e] ➜ Launch (Apps)
│   ├── [b] ➜ Web Browser: launch($BROWSER)
│   ├── [a] ➜ Ask AI: launch($AI_PROMPT)
│   ├── [p] ➜ Productivity: launch_or_focus($TASK_TRACKER)
│   ├── [w] ➜ WhatsApp: launch_or_focus($IM_MESSENGER)
│   ├── [o] ➜ Obsidian: launch_or_focus($NOTE_APP)
│   └── [v] ➜ Document Viewer: launch_or_focus($DOC_VIEWER)
│
├── [s] ➜ Screenshot
│   ├── [a] ➜ Area: screenshot:area (seleksi interaktif ke clipboard)
│   ├── [s] ➜ Screen: screenshot:screen (seluruh layar ke clipboard)
│   └── [w] ➜ Window: screenshot:window (jendela aktif ke clipboard)
│
├── [f] ➜ Files & Search
│   ├── [m] ➜ File Manager (Yazi): launch($FILE_MANAGER)
│   ├── [M] ➜ File Manager GUI (Thunar): launch(thunar)
│   └── [p] ➜ File Picker Fuzzy: launch($FILE_PICKER)
│
├── [r] ➜ Rename
│   ├── [w] ➜ Rename Window: launch($WINDOW_RENAMER)
│   ├── [s] ➜ Rename Workspace: launch($WORKSPACE_RENAMER)
│   └── [t] ➜ Rename Tab: launch($TAB_RENAMER)
│
├── [t] ➜ Toggle UI & Layout
│   ├── [b] ➜ Toggle Status Bar: toggle($BAR_TOGGLER)
│   ├── [m] ➜ Bar Mode Dock ↔ Float: switch($BAR_MODE)
│   ├── [c] ➜ Theme (Colours): launch($THEME_PICKER)
│   └── [t] ➜ Toggle Tabbed Column: layout:action(toggle_tabbed_display)
│
├── [d] ➜ Dictation (STT)
│   ├── [e] ➜ English (Fast): toggle($DICTATION_EN)
│   └── [i] ➜ Multilingual Auto (Accurate): toggle($DICTATION)
│
├── [n] ➜ Notifications: toggle($NOTIFICATION_CENTER)
│
├── [c] ➜ Clipboard History: launch($CLIPBOARD)
│
├── [u] ➜ Utilities
│   ├── [k] ➜ Kill Process: launch($PROCESS_KILLER)
│   ├── [t] ➜ Now (Tasks): launch($TODO_MANAGER)
│   ├── [p] ➜ Park a Thought: launch($QUICK_CAPTURE)
│   └── [c] ➜ Calendar: toggle($CALENDAR)
│
├── [p] ➜ Power & Session
│   ├── [l] ➜ Lock: system:lock
│   ├── [s] ➜ Sleep / Suspend: system:suspend
│   ├── [m] ➜ Monitors Off: system:power(power_off_monitors)
│   └── [o] ➜ Danger Layer (Critical)
│       ├── [r] ➜ Reboot: system:reboot
│       └── [o] ➜ Power Off: system:poweroff
│
└── [l] ➜ Laptop Display Controls (eDP-1)
    └── [s] ➜ Display Scale
        ├── [1] ➜ Scale 1.0 (100%)
        ├── [2] ➜ Scale 1.1 (110%)
        ├── [3] ➜ Scale 1.2 (120%)
        └── [4] ➜ Scale 1.3 (130%)
```

### 5.1. Perintah Eksekusi Leader

Perintah persis yang dijalankan tiap aksi di tree atas. Kolom *Implementasi Default* di Section 2 ditulis untuk manusia (boleh berisi catatan); tabel ini dibaca mesin, jadi isinya harus perintah shell murni.

> **Aturan:** `wlr-which-key/config.yaml` dan menu Quickshell harus menjalankan perintah yang sama. `tests/leader-parity.test.mjs` gagal jika keduanya berbeda.

| Aksi | Perintah |
| :--- | :--- |
| `launch($BROWSER)` | `vivaldi-stable --remote-debugging-port=9222` |
| `launch($AI_PROMPT)` | `vivaldi-stable --remote-debugging-port=9222 --new-window "https://chatgpt.com/?temporary-chat=true"` |
| `launch_or_focus($TASK_TRACKER)` | `~/scripts/launch-or-focus.sh superProductivity "/usr/bin/superproductivity"` |
| `launch_or_focus($IM_MESSENGER)` | `~/scripts/launch-or-focus.sh brave-web.whatsapp.com__-Default "brave-browser --app=https://web.whatsapp.com/"` |
| `launch_or_focus($NOTE_APP)` | `~/scripts/launch-or-focus.sh md.obsidian.Obsidian "$HOME/.local/bin/obsidian"` |
| `launch_or_focus($DOC_VIEWER)` | `~/scripts/launch-or-focus.sh lektra "lektra"` |
| `screenshot:area` | `~/scripts/area-screenshot.sh` |
| `screenshot:screen` | `sh -c "grim - \| wl-copy && notify-send --transient --hint=boolean:swaync-bypass-dnd:true -t 2500 \"Screenshot copied\""` |
| `screenshot:window` | `niri msg action screenshot-window` |
| `launch($FILE_MANAGER)` | `kitty -o confirm_os_window_close=0 --class yazi yazi` |
| `launch(thunar)` | `thunar` |
| `launch($FILE_PICKER)` | `~/scripts/menus.sh file-explorer` |
| `launch($WINDOW_RENAMER)` | `~/scripts/menus.sh rename-window` |
| `launch($WORKSPACE_RENAMER)` | `~/scripts/menus.sh rename-workspace-current` |
| `launch($TAB_RENAMER)` | `~/scripts/menus.sh rename-tab` |
| `toggle($BAR_TOGGLER)` | `~/scripts/bar.sh toggle` |
| `switch($BAR_MODE)` | `~/scripts/bar.sh mode` |
| `launch($THEME_PICKER)` | `~/scripts/theme.sh pick` |
| `layout:action(toggle_tabbed_display)` | `niri msg action toggle-column-tabbed-display` |
| `toggle($DICTATION_EN)` | `hyprwhspr record toggle` |
| `toggle($DICTATION)` | `hyprwhspr-id record toggle` |
| `toggle($NOTIFICATION_CENTER)` | `~/scripts/notifications.sh toggle` |
| `launch($CLIPBOARD)` | `~/scripts/menus.sh cliphist` |
| `launch($PROCESS_KILLER)` | `~/scripts/menus.sh pkill` |
| `launch($TODO_MANAGER)` | `~/scripts/menus.sh focus` |
| `launch($QUICK_CAPTURE)` | `~/scripts/menus.sh park` |
| `toggle($CALENDAR)` | `~/scripts/menus.sh calendar` |
| `system:lock` | `swaylock --grace 1` |
| `system:suspend` | `swaylock --grace 0; systemctl suspend` |
| `system:power(power_off_monitors)` | `niri msg action power-off-monitors` |
| `system:reboot` | `reboot` |
| `system:poweroff` | `poweroff` |
| `scale:1.0` | `wlr-randr --output eDP-1 --scale 1` |
| `scale:1.1` | `wlr-randr --output eDP-1 --scale 1.1` |
| `scale:1.2` | `wlr-randr --output eDP-1 --scale 1.2` |
| `scale:1.3` | `wlr-randr --output eDP-1 --scale 1.3` |

### 5.2. Tombol di Dalam Shell (gaya Vim)

Berlaku saat permukaan itu memegang keyboard. Tombol panah, `Tab`, `Home`/`End`, dan `Esc` tetap berfungsi sama; tombol Vim hanya tambahan. Implementasi: `quickshell/utils/KeyNames.js` (`vim`) dan `quickshell/utils/PickerKeys.js`.

| Tempat | Tombol | Aksi |
| :--- | :--- | :--- |
| Sidebar | `j` / `k` | Baris berikutnya / sebelumnya |
| Sidebar | `gg` / `G` | Baris pertama / terakhir |
| Sidebar | `Ctrl + d` / `Ctrl + u` | Lima baris turun / naik (juga `Page_Down` / `Page_Up`) |
| Sidebar | `J` / `K` | Grup berikutnya / sebelumnya (mis. Needs you → Notifications → Sessions). Huruf besar = arah yang sama, tapi lebih jauh |
| Sidebar | `H` / `L` | Pindah antara Waiting dan System (juga `Tab`) |
| Sidebar, tab Waiting | `Enter` | Lompat ke sesi, atau aksi bawaan notifikasi. Pada aplikasi dengan beberapa notifikasi dan pada baris bertanda `›`: buka isinya **di tempat** |
| Sidebar, tab Waiting, notifikasi | `x` / `Space` / `1`–`9` | Tutup (juga `Delete` / `Backspace`); pada baris aplikasi: semua isinya, kecuali yang datang dalam satu detik terakhir, karena itu belum sempat terbaca / baca teks panjangnya / tombolnya |
| Sidebar, tab Waiting | `C` / `D` | Hapus semua notifikasi / do not disturb |
| Sidebar, tab System | `Enter` | Melakukan fungsi baris itu; baris bawah sidebar menyebut apa (mute, turn on, open, choose). Baris bertanda `›` membuka isinya **di tempat**, tepat di bawahnya, dan menutupnya lagi |
| Sidebar, tab System | `h` / `l` | Kecilkan / besarkan nilai; pada baris bertanda `›`: keluar / masuk |
| Sidebar, tab System | `v` / `b` / `w` / `t` | Langsung ke volume / brightness / wifi / tray |
| Sidebar, tab System | `m` | Mixer (volume dan mikrofon) |
| Kalender | `h` / `l` atau `k` / `j` | Bulan sebelumnya / berikutnya; `gg` atau `t` = bulan ini |
| Apps, Windows, Clipboard, Now | `Ctrl + j` / `Ctrl + k` | Baris berikutnya / sebelumnya. Huruf biasa tetap untuk mencari. `Ctrl + k` tetap menghapus sisa teks jika kursor tidak di akhir (bawaan fuzzel) |
| Sama | `Tab` / `Shift + Tab` | Baris berikutnya / sebelumnya, berputar. Tidak pernah menjalankan apa pun, juga saat hanya satu baris tersisa |
| Apps | `Shift + Enter` | Jalankan yang diketik sebagai perintah. `Ctrl + s` tidak: di shell artinya simpan |
| Now, daftarnya | `Enter` | Mulai yang dipilih **sekarang**: tugas, yang dijeda, sesuatu yang baru, atau yang sudah selesai atau batal (ketik namanya; ia di bawah yang baru). Waktu yang sudah ada tetap. Yang sedang berjalan otomatis dijeda. Selama ada yang berjalan, belum ada baris yang terpilih; `↑` di baris pertama kembali ke keadaan itu |
| Now, kalimat perintah (§5.4) | `Enter` | Lakukan persis yang tertulis |
| Now, daftar `log`, `settings`, `reset` | `Enter` / `Esc` | Ubah baris itu / kembali ke daftar tugas. Di `not tracked`: isi itu tadi apa. Di `settings` hanya nilainya yang diketik; yang bukan nilai tidak melakukan apa-apa, dan simpan kembali ke daftarnya |
| Now, yang sedang berjalan | `$MOD + b` / `$MOD + f` | Jeda (*break*) / selesai (*finish*). **Selalu tentang yang berjalan**, baris apa pun yang dipilih atau diketik. `+` lalu `Enter`: tambah 10 menit |
| Now, tidak ada yang berjalan | `$MOD + f` | Selesai, untuk baris yang dipilih |
| Now, baris yang dipilih; tanpa itu yang sedang berjalan | `$MOD + l` / `$MOD + h` | Buka *more*: semua yang bisa dilakukan dengannya, beserta tombolnya / kembali. Seperti `$MOD + j` / `k`: ke dalam dan ke luar. Juga `→` di akhir teks dan `←` di awalnya. Menandai tugas lain selesai selagi ada yang berjalan hanya dari sini (`Mark as done`) |
| Now, sama | `$MOD + g` / `$MOD + x` | Buka catatannya / batal (`cancelled` di vault, catatannya tetap ada), tanpa membuka *more* |
| Now, sama | `$MOD + e` | Ubah: barisnya terisi dengan tugas itu, seperti yang bisa diketik di §5.4. `Enter` atau `Ctrl + s` menyimpan, `Esc` kembali selangkah. Di `log`, `not tracked`, dan `settings` sama dengan `Enter`; di mana tidak ada yang bisa diubah, tidak melakukan apa-apa |
| Now | `$MOD + z` | Batalkan yang terakhir dilakukan, sampai lima langkah ke belakang: mulai, jeda, selesai, batal, reset, ubah, tambah, atau koreksi di `log`. Tombolnya menyebut yang mana; selama ada yang diketik, tombolnya tidak tertulis tapi tetap jalan. Yang tadi berjalan jalan lagi dengan waktunya saat itu; waktu sejak itu tidak dihitung. Tugas yang baru ditambah menjadi `cancelled`, catatannya tetap ada. Mulai hanya bisa dibatalkan selama sepuluh menit, karena waktunya ikut hilang; sesudah itu langkah di belakangnya juga tidak |
| Now, yang punya waktu atau sudah selesai | `$MOD + r` | Reset, bertanya dulu: waktunya kembali nol dan statusnya kembali `open`. Yang terpilih "No"; `↓` lalu `Enter` = ya |
| Now, setelah ditanya "Doing what?" | `$MOD + s` / `$MOD + n` | Mulai yang dipilih sejak jam yang tertulis (sejak kamu duduk, atau sejak yang terakhir selesai) / tidak sedang kerja, jangan tanya selama satu jam |
| Now, kembali setelah lama pergi dari yang berjalan | `$MOD + s` | Jeda sejak jam kamu pergi, atau koreksi waktu jeda jika laptop sempat tidur. Saat tawaran ini muncul, daftar dibuka tanpa memilih baris. Ditawarkan selama satu jam |
| Now, baris yang baru diketik | `Ctrl + s` | Tambahkan sebagai tugas di vault, tanpa memulainya. Jika yang terpilih tugas yang sudah ada, tidak terjadi apa-apa: turun dulu ke yang baru |
| Kartu di bawah bar (kembali setelah pergi, lewat batas, istirahat habis, "Doing what?") | - | Tidak menangkap tombol apa pun, mengetik jalan terus. Jawab lewat `$MOD + t`, atau klik |

**Mouse di daftar:** lewat = hanya menyorot, klik kiri = `Enter`, klik kanan = pilih barisnya, roda = gulir. Tombol selalu tentang baris yang terpilih, bukan yang di bawah mouse.

Menahan tombol hanya mengulang gerak dan ketikan. `Enter`, `Esc`, dan aksi (§5.2.1) jalan sekali per tekanan, dan yang menyingkirkan baris (`$MOD + f`, `$MOD + x`) dua kali dalam setengah detik, tanpa mengetik atau pindah baris di antaranya, dihitung sekali: baris berikutnya langsung menempati tempat yang hilang. Di Now, `$MOD + x`, dan `$MOD + f` saat tidak ada yang berjalan, pada baris yang tidak kamu pilih (baris pertama saat panel baru dibuka, atau setelah yang berjalan selesai) hanya menyebut dirinya di baris itu, "super+f again to finish", dan baru jalan saat ditekan lagi. Memilih = bergerak ke situ, klik kanan, atau mengetik namanya.

Menu leader tidak punya tombol gerak: tiap huruf langsung menjalankan pilihannya. **Huruf yang tidak ada di menu menghentikannya**: judulnya menyebut huruf itu dan huruf berikutnya tidak memilih apa-apa, sampai `Backspace` (lanjut di tempat yang sama) atau `Esc`. Yang menyusul biasanya sisa sebuah kata, dan "proposal" memuat `p`, `o`, `o` = Power Off.

#### 5.2.1. Aksi di Daftar, dan Tombolnya Sendiri

Selain `Enter`, tiap aksi punya nama dan satu tombol yang artinya sama di semua daftar (Now, Windows, Clipboard, dan awalan §5.3). **Polanya: `$MOD` + huruf pertama dari katanya.** Huruf yang membuka panel (`t`, `d`, `w`, `v`, `a`) tidak dipakai, jadi artinya tetap sama di mana-mana; hanya `e` yang dipakai bersama (§5.2.2). `o` dan `p` juga tidak, karena kanata memakainya untuk menghapus (§0.2). Bawaannya di `quickshell/utils/ShellConfig.js`; `tests/modes.test.mjs` gagal jika tabel ini berbeda.

| Nama | Tombol | Artinya |
| :--- | :--- | :--- |
| `finish` | `Super + F` | *Finish*: tugasnya selesai |
| `break` | `Super + B` | *Break*: jeda yang sedang berjalan |
| `edit` | `Super + E` | *Edit*: ubah tugas, ganti nama window atau tab |
| `copy` | `Super + C` | *Copy*: salin nama atau path |
| `go` | `Super + G` | *Go to*: buka catatannya, atau foldernya di yazi |
| `move` | `Super + M` | *Move here*: bawa window ke sini |
| `reset` | `Super + R` | *Reset*: seolah belum pernah dimulai, bertanya dulu |
| `since` | `Super + S` | *Since*: pakai jam yang tertulis: mulai sejak itu, atau jeda sejak kamu pergi |
| `no` | `Super + N` | *Not working*: jangan tanya selama satu jam |
| `remove` | `Super + X` | Coret, seperti `x` pada notifikasi di sidebar: batalkan tugas, tutup window, hapus dari clipboard |
| `clear` | `Super + Shift + X` | Coret semuanya: kosongkan clipboard, bertanya dulu |
| `undo` | `Super + Z` | *Undo*: batalkan yang terakhir dilakukan |

Mengubahnya untuk satu mesin: `~/.config/dotfiles-shell/keys.json`, isinya hanya yang diganti, misalnya `{ "finish": "ctrl+d", "go": "alt+o" }`. Perlu `super`, `ctrl`, atau `alt`, dan dua aksi tidak boleh sama; yang tidak bisa dipakai diabaikan dan alasannya ada di log shell. `super+q` dan `super+h`/`j`/`k`/`l` selalu milik panel. Perubahan langsung dibaca, kecuali jika foldernya baru dibuat (restart shell sekali). Tanpa file ini tidak ada yang berubah.

#### 5.2.2. `$MOD` Selama Shell Memegang Keyboard

Selama panel terbuka, `$MOD` milik panel itu, bukan milik jendela di bawahnya. Panel: Now, parkir, Apps, Windows, Clipboard dan daftar lain, kalender, jendela password. Menu leader tidak punya fase kedua: di sana `$MOD` yang masih tertahan diabaikan. Aturannya di `quickshell/utils/PanelKeys.js`; `tests/modes.test.mjs` gagal jika isinya berbeda dari `niri/config.kdl`.

**`$MOD` masih tertahan sejak panel dibuka:** huruf dan angka adalah ketikan biasa, sampai `$MOD` dilepas. Jadi `$MOD + t` lalu cepat-cepat `quiz` menghasilkan `quiz`.

**Bisa diganti:** dengan `{ "held": "super" }` di `keys.json` (§5.2.1), `$MOD` yang masih tertahan langsung berarti `$MOD` di daftar (Now, Apps, Windows, Clipboard): `$MOD` ditahan, `t`, `f` = selesai, dan `$MOD` ditahan, `t`, `t` menutupnya lagi. **Satu aksi per tahan:** setelah aksi pertama huruf tidak melakukan apa-apa sampai `$MOD` dilepas, kecuali bergerak (`j`/`k`, `l`/`h`). Setelah `l` juga, karena di dalamnya aksinya lebih dekat: pilih dengan `j`/`k` dan `Enter`. Kalau tidak, `fix` dengan jempol yang telat menyelesaikan satu tugas dan membatalkan yang berikutnya. `$MOD` yang ditekan di dalam panel boleh dipakai berkali-kali. Bawaannya `"typing"`, seperti di atas. Tempat yang hanya untuk menulis (mengubah tugas, nama baru, parkir) dan jendela password selalu seperti di atas.

**`$MOD` ditekan lagi:**

| Tombol | Panel | Sidebar yang memegang keyboard |
| :--- | :--- | :--- |
| `$MOD + q` | Menutup panel, dari tingkat mana pun (`Esc` mundur satu tingkat). Password: batal | Menutup sidebar, juga pinnya |
| `$MOD + j` / `k` (juga panah) | Baris berikutnya / sebelumnya; kalender: bulan | Baris berikutnya / sebelumnya |
| `$MOD + l` / `h` (juga panah) | Now: masuk ke *more* sebuah tugas / keluar lagi. Yang lain: tidak melakukan apa-apa | Kolom niri, lihat di bawah |
| `$MOD` + tombol aksi (§5.2.1) | Aksinya, kalau tombolnya ada di layar | - |
| `$MOD + t` / `Shift + t` / `d` / `w` / `v` / `e` | Yang sama menutup, yang lain mengganti | Terbuka; sidebar menutup, atau tetap tampil tanpa keyboard jika di-pin |
| `$MOD + a` / `Shift + a` | Panel menutup, sidebar terbuka | Tab yang sama menutup, tab lain berpindah |
| `$MOD + Return` / `s` / `Shift + s` | Tidak melakukan apa-apa | Terbuka, seperti baris `$MOD + t` |
| `$MOD + h` / `l`, `u` / `i`, `1`–`9`, `Tab` / `n`, `Home` / `End` | Tidak melakukan apa-apa, kecuali `h` / `l` di atas | Pindah seperti biasa; sidebar menutup, atau tetap tampil tanpa keyboard jika di-pin |
| `$MOD` + lainnya | Tidak melakukan apa-apa | Tidak melakukan apa-apa |

- **`$MOD + e` mengubah kalau `edit` atau `rename` bisa dilakukan, dan membuka leader kalau tidak.** Kecuali di Now: di situ ia tidak pernah membuka leader, juga jika baris itu tidak bisa diubah. Yang diketik sesudahnya dimaksud untuk panel, dan di leader tiap huruf langsung memilih. Selama mengubah ia tidak melakukan apa-apa, jadi yang sedang diketik tidak hilang.
- Setelah `$MOD + e` jempol boleh tetap menahan: yang diketik berikutnya adalah teks, seperti saat panel baru dibuka.
- Di jendela password hanya `$MOD + q` yang melakukan sesuatu: panel lain tidak boleh terbuka di atasnya.
- Sidebar tidak punya fase pertama, karena hurufnya bukan ketikan. Selama keyboard di jendela, juga di sebelah sidebar yang di-pin, shell tidak mengambil satu tombol pun.
- `$MOD + Tab` dari sidebar pindah ke jendela sebelumnya, sama dengan sekali ketuk; daftar jendelanya hanya bisa dibuka niri sendiri.
- **Selalu milik niri** (`allow-inhibiting=false`): volume, mikrofon, media, kecerahan, `Print`, dikte, dan `$MOD + Escape`.
- **`$MOD + Escape` di sini sama dengan `Esc`**, juga di menu leader: itulah yang sampai jika jempol masih menahan `$MOD` saat `Esc` ditekan. Jika shell macet, ia jalan keluarnya: niri langsung mengambil semua `$MOD` kembali.

### 5.3. Awalan di App Launcher (eksperimen, bawaannya mati)

Diketik di awal kotak pencarian `$APP_LAUNCHER`. Hidupkan dengan `~/scripts/menus.sh modes inline` (awalan tetap berupa teks) atau `modes chips` (awalan menjadi label); matikan dengan `modes off`. Implementasi: `quickshell/services/Modes.qml` (`.t` di `FocusMode.qml`); `tests/modes.test.mjs` gagal jika tabel ini berbeda.

| Awalan | Yang dicari | Enter | Tombol lain |
| :--- | :--- | :--- | :--- |
| `.` | Daftar awalan ini | Masuk ke pilihan itu | - |
| `..` | Everything: sesi AI, window, app, perintah (4 per kelompok) | Sesuai barisnya | Sesuai barisnya |
| `.a` | Agents: sesi AI. `.a!` menunggu kamu, `.a>` berjalan, `.a+` selesai | Lompat ke sesi | `Super+C` salin nama |
| `.w` | Windows, yang terakhir dipakai di atas | Pindah ke window | `Super+M` bawa ke sini, `Super+X` tutup |
| `.b` | Tabs: tab browser | Pindah ke tab | `Super+E` ganti nama |
| `.v` | Clipboard | Salin lagi | `Super+X` hapus |
| `.e` | Commands: semua isi `$LEADER` beserta tombolnya | Jalankan; yang berbahaya butuh Enter dua kali | - |
| `.s` | System: suara, layar, daya. `volume 40` mengatur nilainya | Fungsi baris itu | - |
| `.f` | Folders: dari zoxide | Terminal di situ | `Super+G` yazi, `Super+C` salin path |
| `.t` | Now: sama dengan `$MOD + t` | Mulai | `Super+B` jeda, `Super+S` mulai sejak, `Super+Z` batalkan yang terakhir, `Super+F` selesai, `Super+L` lainnya, `Super+G` buka catatan, `Super+E` ubah, `Super+R` reset, `Super+X` batal, `Ctrl+S` tambah ke vault |
| `.p` | Park: yang diparkir dan belum diproses; yang diketik jadi baris pertama. Sama dengan `$MOD + Shift + t` | Simpan yang diketik; di catatan lama: buka | - |
| `.x` | Kill: proses, bertanya dulu | Hentikan | - |
| `=` | Calculate: `=80+10%` | Salin hasilnya | - |

Awalan hanya berlaku jika setelah hurufnya ada spasi atau tidak ada apa-apa, jadi `.config` tetap pencarian biasa. Spasi di depan juga mematikannya. `Backspace` di label yang kosong keluar dari mode, `Esc` menutup semuanya, kecuali saat mengubah atau mereset tugas: di situ ia kembali ke daftar.

### 5.4. Yang Bisa Diketik di Panel Now

Nama saja mencari di daftar, dan `Enter` memulainya. Yang lain adalah perintah: daftarnya diganti kalimat yang menyebut apa yang akan terjadi. Tidak ada waktu yang mundur tanpa diminta.

Satu baris, dalam bahasa Inggris; nama tugasnya boleh bahasa apa saja. Tandanya mengikuti plugin TaskNotes. Yang dikenali diberi latar dan disebut lagi di bawah kotak ketik. Tanggal, jam, dan lama hanya dibaca di **akhir** baris, tanda di mana saja, dan teks di antara `"kutip"` tidak pernah: `read "monday"`, atau `"` di depan supaya sisanya menjadi nama. Tanggal dibaca oleh `chrono` (`quickshell/utils/vendor/chrono.js`, library yang juga dipakai TaskNotes); aturannya di `quickshell/utils/Compose.js`, contohnya di `tests/compose.test.mjs`.

| Ketik | Artinya |
| :--- | :--- |
| Nama saja, misalnya `relax` | Mulai, dan hanya waktunya yang dicatat (`time only`). Dengan proyek, tanggal, tag, konteks, atau prioritas: tugas baru di vault (`new task`). `Ctrl + s` menambahkannya ke vault tanpa memulai |
| `50m`, `1h30m`, `1h 30m`, `2 hours`, `until 16:00` | Batas waktu. Saat ada yang berjalan dan hanya ini yang diketik: batas baru, dihitung dari sekarang |
| `-20m`, `-14:20`, `-2pm` | Mulainya sudah dari tadi: selama itu, atau sejak jam itu. Yang sedang berjalan dijeda sejak saat itu juga, jadi waktunya pindah; yang sudah tercatat tidak ditimpa. Jamnya yang terakhir lewat, paling jauh 12 jam (`-23:00` setelah tengah malam adalah tadi malam). Harus menempel, dan angka saja (`covid -19`) adalah nama. `from 14:20`, `since 14:20`, `20m ago` juga dibaca |
| `now` | Baru sekarang, walau shell mengira sudah dari tadi |
| `tomorrow`, `friday 14:00`, `tomorrow at 2pm`, `in 3 weeks`, `january 1st`, `day after tomorrow`, `friday of next week` | Untuk nanti: ditambahkan ke vault, tidak dimulai. Tanpa kata lain ini batas akhir (`due`). Kalau namanya sama dengan tugas yang ada: tanggal tugas itu dipindah; yang hanya punya `scheduled` tetap `scheduled`. `3/1` adalah 3 Januari |
| `due monday`, `by friday`, `before friday`, `deadline 28 dec` | Batas akhir (`due`) |
| `scheduled monday`, `start tomorrow`, `on friday` | Kapan dikerjakan (`scheduled`). Boleh keduanya: `start tomorrow due friday`. Yang berulang selalu `scheduled` |
| `every monday`, `every day`, `every 2 weeks`, `every weekday 10:00` | Berulang |
| `+project`, `#tag`, `@context`, `!` / `!!` | Proyek (dengan pilihan saat mengetik), tag, konteks, prioritas tinggi / tertinggi |
| `/` di depan | Saring daftar, tidak pernah membuat tugas baru. `/` saja menampilkan pilihannya beserta jumlahnya. Boleh digabung: `/+thesis !`, `/late chapter` |
| `/late`, `/today`, `/this week`, `/this month` | Yang lewat tanggalnya; sampai hari ini, Minggu, atau akhir bulan, termasuk yang telat |
| `/next week`, `/next month` | Senin sampai Minggu depan; seluruh bulan depan |
| `/tomorrow`, `/28 dec`, `/!`, `/+project`, `/#tag`, `/word` | Hari itu saja, prioritas tinggi, proyek, tag, atau kata di nama, proyek, dan tag |
| `+`, `+25m`, `add 15m`, `15m more` | Tambah waktu untuk yang berjalan |
| `-`, `-10m`, `-14:20` | Hanya ini, saat ada yang berjalan: mulainya 10 menit lebih awal, atau sejak jam itu. Tidak pernah masuk ke waktu yang sudah tercatat |
| `break`, `break 15m`, `pause: figure 3` | Jeda, dengan lama istirahat atau satu baris untuk nanti. Juga `break 15`, `break for 15m`, `break until 15:30` |
| `go on` / `done` / `drop` | Lanjut dari sekarang / selesai / batal |
| `done -20m`, `pause -14:20`, `break 15m -20m` | Lupa berhenti: sudah selesai atau jeda sejak 20 menit yang lalu, atau sejak jam itu. Juga `done 20m ago` dan `pause since 14:20` |
| `thesis 13:00-14:00`, `relax 1pm-2pm` | Lupa mencatat: waktu yang sudah lewat, tanpa menjalankan apa pun. Yang terakhir lewat, paling jauh 12 jam. Bagian yang sudah tercatat untuk hal lain tidak ditimpa. Dengan hari (`tomorrow 13:00-14:00`) jamnya adalah nama |
| `log` | Waktu yang tercatat hari ini, dan tadi malam. `Enter` atau `$MOD + e` mengubah nama atau jamnya, `$MOD + x` membuangnya, dan `Enter` di yang dibuang mengembalikannya. Klik baloknya di garis hari ini membuka hal yang sama. `not tracked` adalah waktu di antaranya yang tidak tercatat, dari 15 menit: `Enter`, lalu ketik apa itu tadi atau pilih tugasnya |
| `go on -14:20`, `go on -20m`, `go on 25m` | Lanjut sejak jam itu / dengan batas baru |
| `not working`, `not working 2 hours`, `not working until 20:00` | Tidak ditanya dulu selama itu (bawaannya satu jam) |
| `remind every 5m`, `ask after 30m`, `away after 15m`, `usually 45m`, `time format 1:20`, `activitywatch off`, `settings` | Pengaturan: jarak pengingat, kapan ditanya, setelah pergi berapa lama ditanya, batas bawaan (`off` mematikannya), cara waktu ditulis (`1h 20m` atau `1:20`), memakai ActivityWatch atau tidak, dan daftar semuanya |
| `reset` | Daftar yang bisa direset: yang berjalan, yang dijeda, dan yang selesai atau batal seminggu ini |
| `> teks` | Parkir ke `20-Inbox`, sama dengan `$MOD + Shift + t` |

---

## 6. Paradigm Translation Matrix for AI

Gunakan matriks ini saat menerjemahkan konsep unik antar paradigma window manager:

| Konsep di Dokumen Ini | Niri (Scrollable Ribbon) | Hyprland (Dynamic Tiling) | Sway / i3 (Manual Tiling) | DE Biasa (KDE/GNOME) |
| :--- | :--- | :--- | :--- | :--- |
| `focus:left / right` | `focus-column-left / right` | `movefocus, l / r` | `focus left / right` | Switch active window / cycle |
| `focus:up / down` | `focus-window-or-workspace-up/down` | `movefocus, u / d` | `focus up / down` | Switch active window |
| `column:group:consume` | `consume-or-expel-window` | `togglegroup` / move into group | `layout tabbed` / split | N/A (abaikan atau beri komentar) |
| `window:maximize_column` | `maximize-column` | `fullscreen, 1` (maximize) | `fullscreen toggle` | Maximize window toggle |
| `window:fullscreen` | `fullscreen-window` | `fullscreen, 0` (true full) | `fullscreen toggle` | Fullscreen toggle |
| `workspace:goto` | `focus-workspace <id>` | `workspace, <id>` | `workspace number <id>` | Switch virtual desktop |
| `$CHORD_HELPER` | Exec `wlr-which-key` | Native `submap = leader` atau `wlr-which-key` | Native `mode "leader"` | Rofi/Fuzzel dmenu script |
| `canvas:overview` | `toggle-overview` | Plugin Hyprspace / hycov | Workspace overview | Expose / Overview shortcut |
