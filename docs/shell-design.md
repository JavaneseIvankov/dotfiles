# Desain Shell Quickshell

Keputusan yang sudah disetujui dan aturan kerja untuk siapa pun (termasuk AI agent) yang mengubah `quickshell/`. Struktur kode ada di [ADR-0001](adr/0001-quickshell-module-layout.md), cara pindah dan rollback di [ADR-0002](adr/0002-quickshell-provider-migration.md). Jika urutan kerjanya berbeda, dokumen ini yang berlaku.

## Tujuan

Kontrol cepat atas seluruh desktop, dengan sesi AI sebagai fitur utama. Semua hal bisa dilakukan **hanya dengan keyboard** dan juga **hanya dengan mouse**. Ini berlaku khusus untuk shell dan melengkapi prinsip keyboard-first di `AGENTS.md`.

## Aturan yang tidak boleh dilanggar

1. **Samakan dulu, baru tambah.** Pengganti sebuah tool harus punya perilaku bawaan yang sama persis dengan tool lama. Tambahan boleh, mengubah bawaan tidak.
2. **`specs/keymaps.md` satu-satunya sumber tombol dan perintah.** QML membaca `generated/*.json`, tidak pernah menebak perintah. Ubah spec, lalu jalankan `node scripts/gen-shell-model.mjs`.
3. **Warna, ukuran, dan durasi hanya dari `components/Tokens.qml`.**
4. **Tes harus membuktikan yang terlihat dan yang terjadi.** State IPC yang benar tidak cukup: menu leader pernah lolos semua tes padahal tidak punya window. Setiap surface butuh screenshot dan input asli di niri nested.
5. **Desktop aktif tidak disentuh.** Kembangkan dan uji di niri nested. Versi harian hanya berubah lewat `scripts/shell-release.sh promote`.

## Bentuk

- **Bar** penuh di atas dan tidak bergeser saat ada yang dibuka.
- **Tengah = pilih lalu tutup:** menu leader, Apps, Windows, Clipboard, panel Now. Panel turun dari tengah bar.
- **Kanan = pantau dan atur:** satu sidebar dengan tab Now, AI, Notif, System. Bawaannya menutupi window; saat di-pin, window ikut menyempit.
- Satu tool punya satu tempat.
- Panel dibuka lewat klik atau tombol, tidak pernah lewat hover.

**Siapa yang memakai tengah bar:**
1. Tool yang terbuka selalu menang. Pesan baru hanya memberi warna pada penanda AI.
2. Dikte mengalahkan pesan sesi AI, dari mulai merekam sampai teksnya diketik ("Transcribing").
3. Pesan "sesi butuh kamu" hanya melebar ke ruang kosong, tidak mengambil fokus keyboard, dan tidak muncul jika sesi itu sedang dilihat. Sesi yang selesai hanya mengubah hitungan.

## Gaya

Pilihan pengguna: **lega, dengan hierarki huruf yang jelas**. Memperbaiki tampilan berarti merapikan dan mengurangi, bukan menambah isi.

- **Tiga tingkat teks** (`ShellText`): nama (`title`, 17 tebal), isi (15), keterangan (`small`, 13 redup). Satu-satunya yang lebih besar: angka di grup Load.
- **Ruang memisahkan, bukan garis atau kotak.** Garis hanya muncul jika daftar di atas kontrol Now masih berlanjut.
- **Satu tepi teks.** Tanda, ikon, dan logo berdiri di `Tokens.margin`; semua teks mulai di `Tokens.textEdge`.
- **Ikon** selalu satu kolom, satu ukuran, dan redup, dengan kata di sebelahnya. Kecuali volume, mikrofon, brightness, dan lagu: ikonnya sudah cukup. Tab, nama grup, dan CPU/RAM tidak memakai ikon.
- **Keadaan dibedakan dari bentuk, bukan hanya warna** (`Mark`): `!` terisi, `▶`, `✓`.
- **Biru = kamu di sini.** Oranye dan merah = butuh perhatian. Hijau = baru selesai. Selain itu tidak ada warna.
- **Baris terpilih** berlatar lebih terang dengan garis biru; baris di bawah pointer hanya sedikit terang (`Ground`).
- **Tombol ditulis** sebagai huruf tebal dan artinya (`KeyButton`), dan bisa diklik.

## Isi bar

| Kelompok | Item |
| :--- | :--- |
| Selalu | menu, apps, workspace, ikon window, terminal cepat, jam, hitungan sesi AI, dikte, CPU, memori, volume, baterai |
| Saat perlu | media (ada pemutar), notifikasi (belum dibaca), network (putus), suhu (80°C ke atas), pencegah layar mati (aktif) |
| Di sidebar System | volume mic, brightness, power profile, tray, dan semua item "saat perlu" |
| Dibuang | judul window (muncul saat ikon di-hover) |

Klik jam (atau `$LEADER ➜ u ➜ c`) membuka kalender bulan di bawahnya; ia memakai tempat tengah seperti alat lain.

Jam selalu tepat di tengah dan tidak pernah bergeser: tanggal di kirinya, atau yang sedang dikerjakan beserta waktunya (tanggalnya lalu muncul saat jam di-hover); hitungan sesi AI, pesan "needs you", atau dikte di kanannya. Hitungan memakai tanda yang sama dengan daftar: `!` butuh kamu, `▶` berjalan, `✓` selesai **dan belum dilihat**. Sesi selesai yang sudah dilihat tetap ada di daftar; tooltip menyebut keduanya ("6 finished (0 new)"). Tanpa sesi aktif hanya tertulis "AI".

CPU dan RAM memakai kata, karena ikonnya terlalu mirip. Angka tanpa tanda `%`, dan tiap item menyisakan tempat untuk angka terpanjang, jadi tidak ada yang bergeser. Oranye dan garis di atasnya berarti di luar batas wajar (CPU atau memori di atas 85% selama 10 detik, baterai di bawah 30%). Lagu hanya berupa ikon: not saat diputar, tanda play saat di-pause, supaya bisa dilanjutkan dari bar. Judulnya muncul saat di-hover, karena teks yang berganti tiap lagu menarik mata; klik = play/pause, klik kanan = berikutnya, klik tengah = sebelumnya. Yang dikendalikan selalu pemutar yang terakhir berbunyi. Item sementara muncul di sisi dalam.

## Keyboard

- **Menu leader:** satu huruf langsung jalan. Esc menutup dari level mana pun, Backspace naik satu level. `Super` yang masih ditahan diabaikan, jadi `Super+E` lalu `e` tetap membuka Launch.
- **Mengetik tidak menunggu tampilan.** `Super+E` lalu huruf berikutnya sering lebih cepat dari gambarnya. Karena itu keyboard ditangkap surface kecil yang selalu ada, dan perintah langsung jalan begitu cocok. Hanya screenshot yang menunggu menunya hilang dulu.
- **Apps, Windows, Clipboard:** huruf untuk mencari. Panah (atau Caps + h/j/k/l) bergerak, Enter memilih, Esc langsung menutup.
- **Shortcut yang sama** menutup tool; shortcut lain langsung berpindah. Tidak berlaku saat menu leader terbuka.
- **Sidebar:** dibuka lewat shortcut mengambil fokus, lewat klik tidak. Tab mengganti tab, `p` untuk pin, Esc mengembalikan fokus tanpa menutup sidebar yang di-pin. Tanpa pin, sidebar tertutup sendiri begitu fokus pindah: ke window lain, workspace lain, dropdown terminal, atau menu lain. Klik di bar tidak dihitung, karena tombolnya sendiri yang menentukan.
- **Tombol Vim** (`keymaps.md` §5.2) selalu tambahan: panah dan tombol lama tetap jalan. Di daftar yang memakai huruf untuk mencari, geraknya `Ctrl+j`/`Ctrl+k`.
- **Shortcut baru** (masuk ke `keymaps.md` saat fiturnya dibuat): `Super+A` sidebar (tab Now), `Super+Shift+A` lompat ke sesi yang paling lama menunggu, `Super+V` clipboard.

**App launcher mengikuti fuzzel:** Enter selalu membuka baru, Shift+Enter menjalankan teks sebagai perintah, pencarian fuzzy. Hasil pencarian hanya berisi app, tanpa baris window, supaya tidak ambigu. Ide tambahan dibahas lagi menjelang implementasi.

**Windows** harus mendukung alias dan tab browser seperti `fuzzel-utils switch`.

## Tema

- Satu tema = satu file di `themes/`, isinya hanya yang berbeda dari `components/Tokens.qml`. `flexoki-dark` (kosong) adalah tampilan bawaan. Menyimpan file yang sedang dipakai langsung terlihat, tanpa restart.
- Pilih lewat `$LEADER ➜ t ➜ c` atau `scripts/theme.sh use NAMA`. Pilihannya ada di `~/.local/state/dotfiles-shell/theme`.
- Salah satu nilai salah: hanya nilai itu yang diabaikan. File rusak: tampilan bawaan. `theme.sh status` menyebut kesalahannya, juga warna yang sulit dibaca.
- Hanya untuk shell ini. niri, kitty, nvim, dan swaylock punya warna sendiri.

| Yang bisa diatur | Nama |
| :--- | :--- |
| Warna dasar | `bg` `bg2` `ui` `ui2` `ui3` `tx` (nama) `tx2` (keterangan) `tx3` |
| Warna | `red` `orange` `yellow` `green` `cyan` `blue` `purple` `magenta` |
| Makna (`#rrggbb` atau nama warna) | `body` (isi; bawaannya campuran `tx` dan `tx2`) `accent` `attention` `recording` `success` |
| Font | `fontFamily`, `fontSize`, `fontSizeName`, `fontSizeSmall`. Baris, ikon, dan lebar panel ikut membesar |
| Bentuk | `radius` (panel, popup, bar melayang), `radiusSmall` (tombol, setengahnya), `border`, `mark` |
| Jarak dan ukuran | `margin` `gap` `gapSmall` `gapTiny` `rowHeight` `barHeight` `trackHeight` `centerWidth` `sidebarWidth` |
| Tekstur | `texture`: `plain` atau `dots` (halftone). Dengan `dots`: `picture` (file gambar gelap dengan bagian terang) dan `pictureArea` (`[kiri, atas, lebar, tinggi]`, 0–1) |
| Lainnya | `backdrop` (0–0.9), `motion` (milidetik) |

**Tekstur `dots`** (tema `halftone`): semua yang berupa jumlah dihitung dengan titik (slider, progres, dan 100 titik untuk CPU, RAM, suhu), tepi baris terpilih dan yang butuh perhatian dicetak dengan titik, panel punya bayangan titik, dan sesi yang berjalan menjadi sembilan titik yang bergelombang. Letak dan ukuran apa pun tidak berubah. Hitungan titik ada di `utils/Dots.js`; digambar sekali per perubahan (`Dots`), bukan per frame. Yang bergerak berbagi satu ketukan (`Wave`), karena tiap ketukan menggambar ulang bar. Gambar dilukis sekali setelah sidebar selesai bergeser, lalu hasil jadinya dipakai ulang (`DotPicture`): melukisnya lebih lama daripada animasi sidebar. Gambar hanya muncul di tab Now jika tempatnya cukup, tidak pernah di belakang teks.

Baris yang selebar panel sengaja tetap lurus. Batas nilainya ada di `utils/Theme.js`. Tema yang ikut di repo harus lolos tes keterbacaan (`tests/theme.test.mjs`).

## Tab Now

- Isinya hanya yang penting saat ini, dari tab lain (`utils/Overview.js`): sesi yang butuh kamu, berjalan, atau baru selesai (paling banyak 4), 3 notifikasi terbaru (satu baris per aplikasi), dan di bagian bawah yang tidak pernah bergeser: volume, brightness, musik, dan di atasnya item sistem yang sedang bermasalah.
- Bukan salinan hitungan di bar: tiap baris bisa langsung dipakai, dengan tombol yang sama seperti di tab asalnya. Sisanya satu baris `›` yang membuka tab lengkapnya.
- `Super+A` membuka Now. Tombol di bar tetap membuka tabnya sendiri, jadi tidak ada langkah tambahan.
- Notifikasi yang terlihat utuh di Now dianggap sudah dibaca. Yang baru datang tetap muncul sebagai popup.

## Bar dan sidebar System

- `scripts/bar.sh` satu-satunya yang menulis pilihan bar (`~/.local/state/dotfiles-shell/bar`). Waybar muncul sendiri jika shell mati terus (`OnFailure`), tidak menjawab saat login, atau versi yang di-rollback belum punya bar.
- Semua baris tab System dan aksinya ada di `services/SystemControls.qml`. **Satu aturan:** Enter atau klik melakukan fungsi baris itu, dan `verb`-nya tertulis di baris bawah sidebar. Kiri/kanan mengubah nilai.
- **Baris bertanda `›` berisi baris lain** (ikon tray, submenu, jaringan) dan membukanya tepat di bawahnya. Tidak ada layar yang berganti. `l` masuk, `h` keluar, klik kiri dan kanan sama saja. Setelah memilih, isinya tertutup; saklar tetap terbuka supaya keadaannya terlihat. Yang membuka program lain (mixer) bertanda panah keluar, bukan `›`.
- Ikon tray **tidak** "diaktifkan" jika punya menu: banyak yang tidak bisa (semua yang memakai libappindicator), jadi Enter di situ dulu tidak melakukan apa pun. Hanya ikon tanpa menu yang diaktifkan.
- Baris Network membuka menu `nm-applet`, jadi ikon itu tidak muncul lagi di grup Tray. Ikon dengan nama yang hanya dimengerti program (`tray_linux_release`) memakai baris pertama menunya sebagai nama (`utils/Tray.js`).
- Tes nested memakai pengganti untuk Waybar, suara, layar, tray, dan pemutar musik (`tests/lib/nested.sh`), jadi tidak pernah menyentuh yang asli.

## Kecepatan muncul

Diukur di laptop pengguna (tema `halftone`), dari tombol sampai gambar pertama: `Super+D` dari 210–250 ms menjadi sekitar 20 ms. Cara mengukur, trik, dan jebakannya ada di skill [`shell-latency`](../.agents/skills/shell-latency/SKILL.md).

- **Tombol:** niri menjalankan `scripts/shell-key`, satu proses zsh yang menulis satu baris ke socket (6 ms; lewat bash dan Python 65 ms, 90 saat mesin sibuk). Jika shell diam selama satu detik, cadangannya yang muncul, dan permintaan yang sudah basi diabaikan shell.
- **Jendela:** membuat window dan gambar pertamanya butuh 90–180 ms. `modules/WarmWindow.qml` selalu ada sebagai satu piksel bening di layar yang sedang fokus, dan hanya membesar. Isinya tetap tergambar di sebelah piksel itu, jadi launcher muncul dalam satu frame. Dipakai picker, gambar menu leader, dan sidebar.
- **Isi sidebar tetap dibuat setiap kali**, karena hampir semuanya berubah. Surface keyboard-nya menyusul setelah gambar pertama.
- **Harganya memori:** sekitar 7 MB per jendela dan paling banyak 30 MB untuk isi launcher. Karena itu kalender dan jendela password tidak memakainya.
- **Daftar `fuzzel-utils`** (switch, cliphist, todo, pkill, park) terbuka langsung, setinggi terakhir kali, dan barisnya menyusul. Yang sudah diketik tidak hilang. Enter setelah mengetik menunggu barisnya; Enter tanpa mengetik diabaikan, supaya tidak ada yang terpilih tanpa terlihat. Menu ganti nama tidak boleh begini: ia harus melihat window yang fokus sebelum panel mengambil fokus itu.
- **Bayangan `dots`** adalah dua strip tipis yang hanya bergeser saat tinggi panel berubah. Satu gambar sebesar panel butuh 80–100 ms.

## Apps, Windows, Clipboard, dan menu lain

- Semua menu `fuzzel-utils` memanggil program bernama `fuzzel`. `scripts/menus.sh` menaruh `scripts/menu-bin/fuzzel` di depan `PATH`, dan pengganti ini meminta shell menampilkan daftarnya lewat socket (`services/MenuRequests.qml`). Logika alias, tab browser, dan clipboard tetap satu tempat di `fuzzel-utils`. Daftar todo lamanya hanya muncul jika shell mati.
- Hasil cari dan urutannya sama dengan fuzzel 1.14 (`utils/Match.js`), tombolnya juga (`utils/PickerKeys.js`). Jumlah pemakaian aplikasi dipakai bersama lewat `~/.cache/fuzzel`.
- Jika shell mati, macet, atau tidak kenal opsinya, fuzzel asli yang muncul. Kembali sepenuhnya: `scripts/menus.sh use fuzzel`.
- Tambahan di luar fuzzel: tombol klik untuk aksi yang punya shortcut, dan gambar clipboard tampil besar di sebelah kanan.

## Panel Now: satu hal yang sedang dikerjakan

Tujuannya kembali ke hal yang penting dan melihat waktu berjalan, tanpa harus mengurus apa pun. Bukan tab Now di sidebar: yang itu berisi kabar dari tempat lain.

- **Satu hal, tidak lebih.** `Super+T` memilihnya dari tugas di vault, atau dari apa pun yang diketik; yang tidak penting pun boleh, asal sengaja. Memulai yang lain menggantikan yang berjalan.
- **Waktu berjalan naik.** Batas (`90m`) opsional, dan melewatinya hanya mengubah waktunya menjadi oranye. Tidak ada bunyi, popup, atau siklus pomodoro: sesi kerja pengguna 15 sampai 100 menit, dan memotong fokus ada ruginya. Yang dihitung adalah jam dinding, jadi laptop yang tidur ikut terhitung.
- **Enter memulai**, tidak lagi menyelesaikan seperti di daftar todo lama. Di baris pertama, yaitu yang sedang berjalan, Enter menyelesaikannya.
- **Parkir** (`Super+Shift+T`): satu baris menjadi satu catatan di `20-Inbox`, lalu fokus kembali ke window tadi. Jika gagal, notifikasinya memuat teks yang diketik.
- Yang tampil hanya tugas yang bisa dimulai: tanpa habit, tanpa yang masih menunggu tugas lain. Yang lewat tanggal di atas, lalu menurut tanggal (due atau scheduled, mana yang lebih dulu), lalu prioritas.
- Tugas hanya dibaca dan ditulis lewat `taskforge` (`scripts/tasks.sh`), supaya aturan vault tetap satu tempat. Satu kali baca hampir satu detik, jadi panel menampilkan daftar terakhir dulu dan memperbaruinya di belakang. Tanpa `taskforge` atau vault, mengetik sendiri tetap bisa.
- Yang berjalan ada di `~/.local/state/dotfiles-shell/now.json`, jadi tetap ada setelah shell restart. Lamanya belum dicatat ke tugasnya.
- Tesnya memakai tugas dan vault buatan (`tests/lib/fake-taskforge.py`). Isi vault yang asli tidak boleh muncul di tes atau screenshot: repo ini publik.

## Notifikasi

- `scripts/notifications.sh` memilih antara shell dan swaync, dengan pola yang sama seperti `bar.sh`. Hanya satu program bisa memegang nama D-Bus-nya, jadi kembali ke swaync me-restart shell.
- Perilaku bawaan disamakan dengan `swaync/config.json`: 5 detik untuk rendah, 10 detik untuk biasa, yang kritis tetap sampai ditutup dan menembus "do not disturb". Aturannya ada di `utils/Notices.js`.
- Klik kiri = aksi bawaan aplikasi, klik kanan atau tengah = tutup. Di tab Notif: Enter, 1–9 untuk tombol, Delete/Backspace tutup, `C` hapus semua, `D` do not disturb.
- Isi notifikasi tidak dipercaya: hanya tebal, miring, dan garis bawah yang ditampilkan. Tautan dan gambar dari internet dibuang.
- Daftar hilang saat shell restart, sama seperti swaync.

## Jendela password

- Muncul saat program butuh hak admin (`pkexec`, NetworkManager, dan lainnya lewat polkit). Mati sampai dipilih: `scripts/polkit.sh use quickshell`. Hanya satu program per sesi yang bisa terdaftar, jadi skrip itu juga mematikan `polkit-mate-agent.service`, dan menyalakannya lagi jika shell gagal terdaftar.
- Password hanya dikirim ke polkit, tidak pernah ke log atau IPC (`PasswordIpc` hanya menyebut keadaannya).
- Klik di luar panel tidak melakukan apa pun, tidak seperti panel lain: itu akan menolak permintaan tanpa sengaja. Esc atau `cancel` yang menolak.
- Quickshell 0.3.2 melupakan permintaan yang terbuka jika ada yang kedua. `services/Authorization.qml` menyimpan semuanya dan mendahulukan yang terbaru; urutan itu tidak boleh dibalik. Yang datang saat password lain sedang diperiksa tidak bisa diselamatkan, jadi ditolak (programnya mendapat jawaban).
- Jika permintaan lain menggantikan yang sedang tampil, ketikan diabaikan sampai Enter ("continue"): password tidak boleh menyetujui sesuatu yang belum dibaca. Launcher dan menu lain tidak bisa terbuka di atasnya.
- Tesnya (`tests/password-nested.sh`) memakai polkit dan pemeriksa password palsu di dalam `bwrap`. Yang asli menghitung password salah dan bisa mengunci akun.
- Jika shell mati, tidak ada yang bertanya. `sudo` di terminal tetap jalan.

## Sesi AI

Datanya dari `quickshell/bin/ai-sessions.py`: Orca lewat socket lokalnya (daftar metode di `OrcaLink.METHODS`, tidak didokumentasikan; memakai kunci di `orca-runtime.json`; cadangannya perintah `orca`), Claude Code di terminal lewat `~/.claude/sessions`. Pi di terminal biasa belum terbaca. Jika helper mati, shell menyalakannya lagi.

Mencakup Claude Code dan Pi, di Orca maupun terminal biasa, dimulai dari Orca. Memilih sesi berarti pindah ke sana. Orca menjawab "ok" tetapi mengabaikan permintaan chat di workspace yang tidak tampil, jadi workspace-nya dibuka dulu; uji lompatan selalu ke chat **lain**. Workspace folder dibuka dengan `terminal.reveal`, karena `worktree.activate` menolaknya. Menjawab atau memberi izin langsung dari panel belum dibuat, karena terlalu mudah menyetujui sesuatu yang belum dibaca.

## Urutan kerja

1. Fondasi
2. Menu leader, dipakai bersama Waybar
3. Sidebar AI dan pesan "sesi butuh kamu"
4. Bar baru dan tab System, lalu Waybar dimatikan
5. Notifikasi, menggantikan swaync
6. Apps, Windows, Clipboard, menggantikan fuzzel

Semua langkah selesai dan dipakai sehari-hari sejak 23 Desember 2026. swaylock dan nirimap tetap dipakai.

**Bagian baru boleh menggantikan yang lama jika:** semua fungsi lama jalan lewat keyboard dan mouse, sudah dipakai 3 hari tanpa masalah yang mengganggu, rollback satu perintah sudah diuji, total RAM di bawah 200 MB, dan CPU saat diam tidak lebih tinggi dari Waybar. Tool lama tetap disimpan sebagai cadangan.

## Perintah

```sh
bash tests/run-tests.sh --smoke     # semua tes, termasuk niri nested
scripts/shell-release.sh promote    # uji commit ini, lalu jadikan versi harian
scripts/shell-release.sh rollback   # kembali ke versi sebelumnya
scripts/leader-menu.sh on           # Super+E memakai menu Quickshell
scripts/leader-menu.sh off          # matikan seluruh shell: wlr-which-key dan Waybar kembali
scripts/bar.sh use quickshell       # bar baru menggantikan Waybar
scripts/bar.sh use waybar           # kembali ke Waybar
scripts/notifications.sh use quickshell  # atau: use swaync
scripts/menus.sh use quickshell          # atau: use fuzzel
scripts/polkit.sh use quickshell         # atau: use other
scripts/theme.sh use flexoki-light       # atau: pick, list, status
```
