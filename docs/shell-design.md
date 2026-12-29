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
- **Tengah bar = yang sedang kamu kerjakan. Kanan = semua yang menunggu kamu.** Selama kamu kerja, yang menunggu tidak boleh memotong.
- **Sidebar di kanan:** Waiting (siapa yang menunggu) dan System (suara, daya, jaringan, tray), pindah dengan Tab. Bawaannya menutupi window; saat di-pin, window ikut menyempit.
- Satu tool punya satu tempat.
- Panel dibuka lewat klik atau tombol, tidak pernah lewat hover.

**Siapa yang memakai tengah bar:**
1. Tool yang terbuka selalu menang.
2. Jam tepat di tengah dan tidak pernah bergeser. Di kirinya yang sedang dikerjakan, di kanannya tanggal, atau dikte sampai teksnya diketik ("Transcribing").
3. Pesan "sesi butuh kamu" muncul di sisi kanan bar, tidak mengambil fokus keyboard, dan tidak muncul jika sesi itu sedang dilihat atau ada yang sedang dikerjakan di panel Now. Sesi yang selesai hanya mengubah hitungan.

## Gaya

Pilihan pengguna: **lega, dengan hierarki huruf yang jelas**. Memperbaiki tampilan berarti merapikan dan mengurangi, bukan menambah isi.

- **Tiga tingkat teks** (`ShellText`): nama (`title`, 17 tebal), isi (15), keterangan (`small`, 13 redup). Satu-satunya yang lebih besar: angka di grup Load.
- **Ruang memisahkan, bukan garis atau kotak.**
- **Satu tepi teks.** Tanda, ikon, dan logo berdiri di `Tokens.margin`; semua teks mulai di `Tokens.textEdge`.
- **Ikon** selalu satu kolom, satu ukuran, dan redup, dengan kata di sebelahnya. Kecuali volume, mikrofon, brightness, dan lagu: ikonnya sudah cukup. Tab, nama grup, dan CPU/RAM tidak memakai ikon.
- **Keadaan dibedakan dari bentuk, bukan hanya warna** (`Mark`): `!` terisi, `▶`, `✓`.
- **Biru = kamu di sini.** Oranye dan merah = butuh perhatian. Hijau = baru selesai. Selain itu tidak ada warna.
- **Baris terpilih** berlatar lebih terang dengan garis biru; baris di bawah pointer hanya sedikit terang (`Ground`).
- **Tombol ditulis** sebagai huruf tebal dan artinya (`KeyButton`), dan bisa diklik.

## Isi bar

| Kelompok | Item |
| :--- | :--- |
| Selalu | menu, apps, workspace, ikon window, terminal cepat, yang sedang dikerjakan (atau "what now?"), jam, tanggal, tombol "waiting", dikte, volume, baterai |
| Saat perlu | media (ada pemutar), network (putus), CPU dan memori (terlalu tinggi), suhu (80°C ke atas), pencegah layar mati (aktif) |
| Di sidebar System | volume mic, brightness, power profile, tray, dan semua item "saat perlu" |
| Dibuang | judul window (muncul saat ikon di-hover) |

Klik jam (atau `$LEADER ➜ u ➜ c`) membuka kalender bulan di bawahnya; ia memakai tempat tengah seperti alat lain.

**Tombol "waiting"** menjumlahkan semua yang menunggu: `!` dan angka untuk sesi yang butuh jawaban, "3 waiting" untuk notifikasi yang belum dibaca dan sesi yang baru selesai. Tanpa yang menunggu hanya ada ikon. Panel Now memakai angka yang sama (`Waiting.count`), jadi keduanya selalu sama: notifikasi yang sudah terlihat di daftarnya tidak dihitung lagi, sesi sampai dijawab atau dibuka. Jawaban atas perbuatan sendiri (screenshot, dikte, tema) bukan sesuatu yang menunggu: lihat Notifikasi. Sesi yang berjalan (`▶`) hanya disebut saat tidak ada yang sedang dikerjakan.

**Selama ada yang dikerjakan** kedua sisi bar meredup, supaya hanya tengahnya yang terbaca. Terang lagi saat pointer di atasnya, saat sidebar atau tool terbuka, dan di kanan jika ada yang mendesak (baterai, suhu, jaringan putus, dikte).

CPU dan RAM memakai kata, karena ikonnya terlalu mirip. Angka tanpa tanda `%`, dan tiap item menyisakan tempat untuk angka terpanjang. Oranye dan garis di atasnya berarti di luar batas wajar (CPU atau memori di atas 85% selama 10 detik, baterai di bawah 30%). Lagu hanya berupa ikon: not saat diputar, tanda play saat di-pause, supaya bisa dilanjutkan dari bar. Judulnya muncul saat di-hover, karena teks yang berganti tiap lagu menarik mata; klik = play/pause, klik kanan = berikutnya, klik tengah = sebelumnya. Yang dikendalikan selalu pemutar yang terakhir berbunyi. Item sementara muncul di sisi dalam.

## Keyboard

- **Menu leader:** satu huruf langsung jalan. Esc menutup dari level mana pun, Backspace naik satu level. `Super` yang masih ditahan diabaikan, jadi `Super+E` lalu `e` tetap membuka Launch. Huruf yang tidak ada menghentikannya sampai Backspace atau Esc, dan judulnya menyebut huruf itu: dulu ia dilewati, dan "proposal" berakhir di Power Off.
- **Mengetik tidak menunggu tampilan.** `Super+E` lalu huruf berikutnya sering lebih cepat dari gambarnya. Karena itu keyboard ditangkap surface kecil yang selalu ada, dan perintah langsung jalan begitu cocok. Hanya screenshot yang menunggu menunya hilang dulu.
- **Selama panel terbuka, `Super` milik panel itu** (`keymaps.md` §5.2.2), bukan jendela di bawahnya: `Super+Q` menutup panel, `Super+J`/`K` bergerak, yang tidak dikenal diam. Jempol yang masih menahan `Super` dari saat membuka hanya mengetik. Aturannya di `utils/PanelKeys.js`, untuk panel lewat `modules/PanelKeys.qml` dan `Keys.forwardTo`.
- **Di sidebar yang menentukan siapa yang memegang keyboard, bukan pin.** Keyboard di jendela: shell tidak mengambil satu tombol pun. Pindah dan membuka yang lain diteruskan shell ke niri, jadi tertulis dua kali; `tests/modes.test.mjs` membandingkannya. Tombol tutup bertuliskan `super+q` saat di-pin, karena `Esc` di situ hanya mengembalikan keyboard.
- **Caranya `modules/HoldsSuper.qml`** (`ShortcutInhibitor`). Tiap permukaan baru yang memegang keyboard butuh itu, dan sebuah panel juga `PanelKeys`. `Super+Escape` selalu diambil niri, supaya ada jalan keluar jika shell macet; `Esc` dengan jempol yang masih menahan `Super` juga sampai sebagai itu, jadi dihitung sebagai `Esc`. Quickshell lalu mematikan inhibitor-nya untuk seterusnya, dan `HoldsSuper` menyalakannya lagi. Yang harus selalu jalan diberi `allow-inhibiting=false` di `niri/config.kdl`.
- **Apps, Windows, Clipboard:** huruf untuk mencari. Panah (atau Caps + h/j/k/l) bergerak, Enter memilih, Esc langsung menutup.
- **Mouse yang lewat tidak memilih apa-apa**, di semua daftar. Baris di bawahnya hanya disorot tipis; tombol tetap tentang baris bergaris biru, atau di panel Now tentang yang sedang berjalan. Dulu lewat saja sudah memilih, dan `Super+F` menyelesaikan tugas yang salah. Klik kiri = Enter. Klik kanan memilih baris itu, supaya tombol di bawahnya bisa diklik; di Now sekali lagi melepasnya. Roda hanya menggulir: jika baris yang terpilih sedang tidak terlihat, tombol pertama menunjukkannya dulu dan baru yang kedua melakukannya.
- **Shortcut yang sama** menutup tool; shortcut lain langsung berpindah, juga ke sidebar. Tidak berlaku saat menu leader terbuka.
- **Sidebar:** dibuka lewat shortcut mengambil fokus, lewat klik tidak. Tab mengganti tab, `p` untuk pin, Esc mengembalikan fokus tanpa menutup sidebar yang di-pin. Tanpa pin, sidebar tertutup sendiri begitu fokus pindah: ke window lain, workspace lain, dropdown terminal, atau menu lain. Klik di bar tidak dihitung, karena tombolnya sendiri yang menentukan.
- **Tombol Vim** (`keymaps.md` §5.2) selalu tambahan: panah dan tombol lama tetap jalan. Di daftar yang memakai huruf untuk mencari, geraknya `Ctrl+j`/`Ctrl+k`.
- **Shortcut baru** (masuk ke `keymaps.md` saat fiturnya dibuat): `Super+A` sidebar (tab Waiting), `Super+Shift+A` atau kedua jempol + `A` tab System, `Super+V` clipboard.

**App launcher mengikuti fuzzel:** Enter selalu membuka baru, Shift+Enter menjalankan teks sebagai perintah, pencarian fuzzy. Dua tombolnya sengaja tidak ikut: `Tab` hanya berpindah (di fuzzel ia membuka yang tersisa satu), dan `Ctrl+S` tidak menjalankan teks. Di tempat lain artinya pindah dan simpan, jadi di sini tidak boleh menjalankan sesuatu. Hasil pencarian hanya berisi app, tanpa baris window, supaya tidak ambigu. Ide tambahan dibahas lagi menjelang implementasi.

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

**Tekstur `dots`** (tema `halftone`): semua yang berupa jumlah dihitung dengan titik (slider, progres, dan 100 titik untuk CPU, RAM, suhu), tepi baris terpilih dan yang butuh perhatian dicetak dengan titik, panel punya bayangan titik, dan sesi yang berjalan menjadi sembilan titik yang bergelombang. Letak dan ukuran apa pun tidak berubah. Hitungan titik ada di `utils/Dots.js`; digambar sekali per perubahan (`Dots`), bukan per frame. Yang bergerak berbagi satu ketukan (`Wave`), karena tiap ketukan menggambar ulang bar. Gambar dilukis sekali setelah sidebar selesai bergeser, lalu hasil jadinya dipakai ulang (`DotPicture`): melukisnya lebih lama daripada animasi sidebar. Gambar hanya muncul di tab Waiting jika tempatnya cukup, tidak pernah di belakang teks.

Baris yang selebar panel sengaja tetap lurus. Batas nilainya ada di `utils/Theme.js`. Tema yang ikut di repo harus lolos tes keterbacaan (`tests/theme.test.mjs`).

## Tab Waiting

- **Satu daftar untuk semua yang menunggu** (`utils/Waiting.js`): yang butuh jawaban dulu, lalu notifikasi, lalu sesi yang baru selesai atau masih berjalan. Dulu tiga tab terpisah; dari mana kabarnya datang tidak penting, siapa yang menunggu iya.
- **Pendek dulu.** Notifikasi dari tiga aplikasi terbaru, satu baris per aplikasi; sesi yang sudah dilihat hanya "3 finished". Baris bertanda `›` membuka sisanya tepat di bawahnya, seperti di System. Menutup sidebar melipat semuanya lagi.
- Teks notifikasi tampil dua baris. Space, atau `more` saat pointer di atasnya, menampilkan semuanya beserta gambarnya.
- Notifikasi yang terlihat utuh dianggap sudah dibaca, dan popup-nya hilang saat sidebar dibuka. Yang baru datang tetap muncul sebagai popup, kecuali ada yang sedang dikerjakan.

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
- **Daftar `fuzzel-utils`** (switch, cliphist, todo, pkill) terbuka langsung, setinggi terakhir kali, dan barisnya menyusul. Yang sudah diketik tidak hilang. Enter setelah mengetik menunggu barisnya; Enter tanpa mengetik diabaikan, supaya tidak ada yang terpilih tanpa terlihat. Menu ganti nama tidak boleh begini: ia harus melihat window yang fokus sebelum panel mengambil fokus itu.
- **Bayangan `dots`** adalah dua strip tipis yang hanya bergeser saat tinggi panel berubah. Satu gambar sebesar panel butuh 80–100 ms.

## Apps, Windows, Clipboard, dan menu lain

- Semua menu `fuzzel-utils` memanggil program bernama `fuzzel`. `scripts/menus.sh` menaruh `scripts/menu-bin/fuzzel` di depan `PATH`, dan pengganti ini meminta shell menampilkan daftarnya lewat socket (`services/MenuRequests.qml`). Logika alias, tab browser, dan clipboard tetap satu tempat di `fuzzel-utils`. Daftar todo lamanya hanya muncul jika shell mati.
- Hasil cari dan urutannya sama dengan fuzzel 1.14 (`utils/Match.js`), tombolnya juga (`utils/PickerKeys.js`), kecuali `Tab` dan `Ctrl+S`. Jumlah pemakaian aplikasi dipakai bersama lewat `~/.cache/fuzzel`.
- Jika shell mati, macet, atau tidak kenal opsinya, fuzzel asli yang muncul. Kembali sepenuhnya: `scripts/menus.sh use fuzzel`.
- Tambahan di luar fuzzel: tombol klik untuk aksi yang punya shortcut, dan gambar clipboard tampil besar di sebelah kanan.

## Panel Now: satu hal yang sedang dikerjakan

Tujuannya kembali ke hal yang penting, melihat waktu berjalan, dan tahu kapan berhenti. **Ikut terlibat, tidak memaksa:** shell mengingatkan dan bertanya, tetapi tidak pernah menutup layar, mengunci, atau berbunyi.

- **Satu hal, tidak lebih.** `Super+T` memilihnya dari tugas di vault, atau dari apa pun yang diketik; yang tidak penting pun boleh, asal sengaja. Memulai yang lain menjeda yang berjalan, sejak saat yang baru itu mulai: `client -20m` memindahkan 20 menit, bukan menghitungnya dua kali atau hilang.
- **Jeda menyimpan waktunya**, dan boleh dengan satu baris untuk nanti (`pause: figure 3`). Laptop yang tidur atau mati lebih dari tiga menit = jeda sejak menit terakhir terlihat hidup. Paling banyak lima yang dijeda, dan hilang setelah seminggu.
- **Waktu berjalan naik**, ditulis dengan satuannya (`42m`, `1h 20m`): `0:05` terbaca seperti lima detik. Yang lebih suka jam:menit memilihnya lewat `settings`. Tanpa detik, karena angka yang terus bergerak menarik mata. Batasnya yang diketik, lama tugas di vault, atau 50 menit. Tidak ada siklus pomodoro: sesi kerja pengguna 15 sampai 100 menit.
- **Garis di bawah bar** (`TimeLine`): lurus dan tipis, seluruh lebarnya selalu dua jam, jadi jarak yang sama selalu waktu yang sama. Tanda kecil di batasnya, oranye setelah lewat, garis rambut redup saat jeda. Bar menyebut sampai jam berapa istirahatnya (`break until 14:20`), atau sudah berapa lama jika tanpa batas. Tidak ikut tekstur `dots`.
- **Kartu kecil di bawah jam** (`modules/focus/`), satu baris, tampil 55 detik lalu hilang sendiri: "11 min over" (`+10 min`, `break 10m`) saat lewat batas dan tiap 10 menit sesudahnya; "Break is over" (`go on`, `+5 min`); dan "Doing what?" setelah 20 menit di depan laptop tanpa ada yang dimulai. Jika judul window di depan mirip nama tugas, kartunya langsung menebak ("Thesis chapter 2?", `start now`, `since 14:20`).
- **Kartu tidak menangkap satu tombol pun**, jadi tidak pernah memotong ketikan. Keyboard menjawab lewat `Super+T`: Enter untuk tebakannya, `Super+S` untuk sejak jam itu, `Super+N` untuk "not working". Mouse langsung di kartunya. Tidak muncul saat mikrofon dipakai (rapat), ada tool terbuka, atau tidak ada orang.
- **`Enter` satu arti per tempat.** Di daftar: kerjakan ini, sekarang. Di bawah kalimat perintah: lakukan. Di `log`, `settings`, dan `reset`: ubah baris ini. Jadi yang sedang berjalan bukan baris, melainkan status di atas daftar dengan tombolnya sendiri (`Super+B`, `Super+F`), dan selama ada yang berjalan belum ada baris yang terpilih: `Super+T`, `Enter` tidak pernah memulai yang lain, dan `↑` di baris pertama kembali ke sana. Tanpa yang berjalan, baris pertama terpilih sendiri untuk `Enter`; *finish* dan *cancel it* meminta tombolnya sekali lagi di situ, karena belum tentu kamu melihat barisnya (`PickerModel.meant`). Satu pengecualian: memilih proyek atau saringan hanya melengkapi ketikan.
- **Satu tombol, satu sasaran.** *Break* dan *finish* selalu tentang yang berjalan. Dulu `Super+F` pindah ke baris yang dipilih sementara `Super+B` tidak, dan tugas yang salah selesai. Karena itu yang berjalan tetap terlihat selama kamu mengetik (tanpa garis harinya): yang tombolnya berlaku harus kelihatan.
- **Baris yang dipilih hanya menawarkan mulai dan *more*.** Tujuh tombol tentang tiga hal sekaligus terlalu banyak untuk satu pandangan. Sisanya (ubah, catatan, tandai selesai, reset, batal) satu langkah lebih dalam, di daftar yang menyebut tombolnya; yang sudah hafal tetap menekannya langsung. *More* tentang yang berjalan ada di barisnya sendiri. `Super+L` masuk dan `Super+H` keluar, seperti `Super+J`/`K` turun dan naik: arah, bukan huruf pertama.
- **Shell boleh menebak, tetapi tidak menjalankan tebakannya.** Yang dimulai dan yang dilanjutkan dihitung dari sekarang. Setelah pertanyaan tadi, `Super+S` menawarkan jam yang paling mungkin (`since 14:20 (35m)`): sejak kamu duduk, sejak yang terakhir selesai, atau sejak istirahat yang direncanakan habis, paling jauh tiga jam. Untuk yang dijeda tidak pernah dari sebelum jedanya. Tetap otomatis: memulai yang lain menjeda yang berjalan, dan waktu berhenti saat laptop tidur atau mati.
- **Pergi tanpa menjeda ditanyakan saat kembali**, sekali: "Away since 01:41" (`pause then`, `keep it`). Laptop yang tetap menyala tidak menghentikan waktu, dan pergi tidak selalu berarti berhenti: sesi AI bisa dijalankan dari HP. Jadi waktunya tidak pernah dipotong sendiri, dan tanpa jawaban tidak ada yang berubah. Kartunya hilang setelah satu menit, dan `Super+S` di panel masih menawarkannya selama satu jam. Hanya tentang kepergian yang terakhir, dari 15 menit (`away after 30m`); mampir kurang dari itu belum dihitung kembali. Dari `Presence`, tanpa ActivityWatch; saat perginya disimpan di `away.since`, jadi juga benar jika shell restart sementara tidak ada orang. Di baterai laptop tidur setelah 15 menit dan itu sudah menjeda; yang ditawarkan lalu akhir yang benar, saat kamu pergi (`end at 10:00, when you left`). Memulai sesuatu menutup pertanyaannya, karena waktu sebelumnya sudah dijelaskan.
- **Salah tekan dibalikkan dengan satu tombol** (`Super+Z`, `Focus.undo`), bukan dengan aturan khusus per kasus. Lima langkah, supaya satu tekanan lagi setelah salahnya tidak menghapus jalan kembali; juga di `log` dan di samping yang sedang diketik. Hasil ubahan ikut, dan hanya kolom yang berubah yang ditulis kembali. Waktu di antara kesalahan dan pembatalannya tidak dihitung, kecuali jika yang berjalan memang tidak terhenti olehnya. Tugas berulang yang sudah selesai tidak kembali di vault, dan tombolnya menyebut itu.
- **`-` mundur, `+` maju.** `-20m` dan `-14:20` adalah mulainya, dan sendirian memajukan mulai yang sedang berjalan. Satu tanda, bukan daftar kata yang terus bertambah. Waktu yang lewat (`since`, `ago`) tidak pernah menjadi batas akhir, karena itu membuat tugas yang tidak dimaksud.
- **Jarak dan batasnya bisa diatur** dengan mengetik di panel (`remind every 5m`, `ask after 30m`, `usually 45m`, `time format 1:20`, `settings`), dan `not working 2 hours` membuatnya diam dulu.
- **Tanggal tanpa kata lain adalah batas akhir (`due`)**, karena itu yang biasanya dimaksud. `start tomorrow`, `scheduled wednesday`, `on friday` berarti `scheduled`, dan satu baris boleh punya keduanya. Memindah tugas yang hanya punya `scheduled` tetap mengubah `scheduled`; kalau tidak, tugasnya tetap terlambat. Yang berulang selalu `scheduled`.
- **Satu tombol, satu arti, di semua daftar**: `Super` dan huruf pertama dari katanya (`Super+F` *finish*, `Super+B` *break*), bukan nomor urut. Huruf yang membuka panel tidak dipakai, kecuali `Super+E`: *edit* kalau bisa, kalau tidak leader (di Now tidak pernah leader). Di baris tombol `super` ditulis sekali (`super+f`, lalu `+g`, `+e`); enam kali penuh tidak muat. `Super` yang masih tertahan sejak membuka daftar bawaannya ketikan; `"held": "super"` di file yang sama membuatnya langsung berlaku, untuk satu aksi: sisanya mungkin kata yang diketik dengan jempol yang telat. Namanya di `utils/ShellConfig.js` (`KEYS`), dan tiap mesin boleh menggantinya di `~/.config/dotfiles-shell/keys.json` (specs §5.2.1). Semuanya cukup satu jempol; `Alt` di shell hanya untuk menyunting teks, seperti di fuzzel.
- **Mengubah tugas = barisnya lagi** (`Super+E`): tugasnya ditulis seperti cara mengetiknya, jadi tidak ada formulir dan tidak ada yang baru untuk dihafal. Hanya yang berbeda dari baris awal yang ditulis ke vault, jadi yang tidak bisa diketik (irama yang rumit, tanda kutip di nama) tidak ikut berubah. Mengganti nama juga memindahkan catatannya, dan `taskforge` membetulkan semua link ke sana, termasuk di catatan harian.
- **Reset = seolah belum pernah dimulai** (`Super+R`): waktunya nol, hilang dari garis hari ini, dan statusnya `open`. Bertanya dulu; "No" yang terpilih, supaya `Enter` dua kali tidak menghapus apa pun, dan baris "Yes" menyebut apa yang hilang ("25m → 0m, stops"). Yang selesai atau batal diingat seminggu supaya salah tekan bisa dikembalikan: ketik namanya, lalu `Enter` melanjutkannya **dengan waktunya** (`Focus.startAgain`), dan `Super+R` mereset. Yang hilang juga dari catatan tugasnya hanya waktu yang ditulis panel ini untuk hitungan itu; `timeEntries` dari TaskNotes tidak disentuh.
- **Satu langkah lebih dalam, satu Esc kembali** (`Mode.step`): *more*, mengubah, mengatur, dan bertanya terjadi di panel yang sama, lalu kembali ke baris asalnya. Yang ditulis di sana hanya berlaku untuk itu: nilai pengaturan yang kosong atau salah tidak pernah menjadi nama sesuatu yang dimulai. Klik di luar panel tetap menutup semuanya.
- **Shell berbahasa Inggris**, yang tampil maupun yang diketik; nama tugas dan nama proyek boleh bahasa apa saja.
- **Satu baris dimengerti** (`utils/Compose.js`): bahasa Inggris, dengan tanda dari TaskNotes. Tanggalnya dibaca `chrono` (`utils/vendor/`), yang membaca jauh lebih banyak bentuk daripada pola sendiri tetapi juga melihat tanggal di "the money", jadi `Compose.js` yang menentukan mana yang dihitung. Yang dikenali diberi latar dan disebut lagi di bawahnya, supaya salah tangkap langsung terlihat. Daftarnya di `keymaps.md` §5.4.
- **Yang lain menunggu.** Selama ada yang berjalan, notifikasi tidak muncul sebagai popup dan pesan "needs you" tidak tampil; hanya angkanya di bar yang naik. Notifikasi kritis tetap muncul. Yang tertahan tidak muncul sekaligus: setelah selesai panel ini hanya menyebut jumlahnya ("3 waiting for you", atau "1 needs you, 2 waiting"), dan `Super+A` atau klik membukanya di sidebar. Aturannya sama dengan do not disturb, tanpa harus menyalakannya (`Notifications.held`, `AiSessions.apply`). Hanya berlaku jika notifikasi dipegang shell, bukan swaync.
- **Atas = status, bawah = yang bisa dikerjakan.** Di atas: yang berjalan (atau yang terakhir), waktunya, dan hari ini sebagai garis (apa, dari jam berapa sampai jam berapa). Di bawah: enam tugas berikutnya, sisanya dengan turun. Tombol di bawah tugas yang berjalan redup sampai ditunjuk (`KeyButton.quiet`): ada untuk dicari, bukan untuk dibaca tiap kali panel dibuka.
- **Parkir** (`Super+Shift+T`): satu baris menjadi satu catatan di `20-Inbox` dengan tag `parked`, supaya bisa dicari terpisah dari isi inbox yang lain, lalu fokus kembali ke window tadi. Jika gagal, notifikasinya memuat teks yang diketik. Yang belum selesai diketik tidak hilang saat panel lain menggantikannya atau saat diklik di luar: ia ada lagi saat dibuka, dengan kursor di belakangnya. Hanya `Enter` dan `Esc` yang mengakhirinya (`PickerModel.draft`); shell yang restart juga. Di `.p` launcher tidak begitu. Memecah tugas juga lewat sini, dirapikan nanti di Obsidian. Yang belum diproses (`item_status`) terdaftar di bawah kotak ketik, terbaru di atas; tanpa mengetik tidak ada yang terpilih. Tidak ada angka atau pengingat di luar panel ini, dan daftar ini tidak menghapus atau mengubah catatan.
- **Batal** = `cancelled` di vault, catatannya tetap ada. `skipped` bukan untuk ini: itu milik habit.
- Yang tampil hanya tugas yang bisa dimulai: tanpa habit, tanpa yang masih menunggu tugas lain. Yang lewat tanggal di atas, lalu menurut tanggal (due atau scheduled, mana yang lebih dulu), lalu prioritas.
- Tugas hanya dibaca dan ditulis lewat `taskforge` (`scripts/tasks.sh`), supaya aturan vault tetap satu tempat. Satu kali baca hampir satu detik, jadi panel menampilkan daftar terakhir dulu dan memperbaruinya di belakang. Jika vault gagal dibaca, daftar itu tetap ada dan panel menyebut dari jam berapa ("Your tasks as of 14:05. They cannot be read now"); tiap kali dibuka ia mencoba lagi. Tanpa `taskforge` atau vault, mengetik sendiri tetap bisa.
- **Yang tidak tercatat ada di `log`, bukan di garis hari.** Di `log` ia satu baris redup (`not tracked`, dari 15 menit) yang bisa diisi: `Enter`, lalu ketik atau pilih. Di garis hari hanya garis rambut yang menerus; baru disebut saat ditunjuk, dan diklik membuka barisnya. Titik-titik yang dulu ada di sana menarik mata ke waktu yang hilang, padahal garis itu untuk melihat apa yang sudah dikerjakan.
- **ActivityWatch boleh ada, tidak harus** (`services/Activity.qml`, `scripts/activity.sh`). Dari sana hanya dibaca kapan ada orang di laptop, supaya makan siang dan malam tidak muncul sebagai `not tracked`; tidak pernah judul window, alamat, atau nama aplikasi. Jika ia diam di antara dua waktu yang ia tahu, laptopnya tidur atau mati. Tanpa itu celah di atas tiga jam dianggap bukan kerja, kecuali kamu masih di sini sejak itu. Ditanya saat panel dibuka, tidak terus-menerus. Ke sana dikirim waktu yang tercatat, ke bucket sendiri (`aw-watcher-tasks_<host>`, di sana terbaca `tasks`), jadi tugas dan aplikasi terlihat berdampingan di timeline-nya, dan melihat ke belakang tidak perlu layar di shell. Isinya selalu sama dengan file harinya, juga setelah koreksi; yang masih berjalan baru terlihat setelah berhenti. Yang dikirim hari yang berubah, dan seminggu terakhir saat shell mulai, karena servernya bisa mati beberapa hari. Nama tugas jadi ada di databasenya, di laptop ini saja. `activitywatch off` mematikan dua arah. Tidak dipakai untuk menebak tugas: dari judul window hampir tidak pernah cocok.
- Semuanya ada di `~/.local/state/dotfiles-shell/`: `now.json` (yang berjalan), `focus.json` (yang dijeda, yang baru ditutup, istirahat, pengaturan), `days/2026-12-24.json` (satu file per hari, tidak dihapus), `now.seen` (menit terakhir), `away.since` (sejak kapan tidak ada orang). Jadi tetap ada setelah shell restart. Yang melewati tengah malam masuk ke hari selesainya.
- **Vault adalah sumber untuk tugas, shell untuk waktu**, disambung lewat `id`. Tidak semua yang dikerjakan harus menjadi tugas: `relax` hanya punya waktu, dan panel menyebutnya `time only` (balok rendah di garis hari ini). Tugas tidak diberi tanda. Yang kemudian menjadi tugas membawa waktunya hari itu.
- **Mengoreksi waktu lewat baris yang sama**, tanpa layar tersendiri: `done -20m` untuk lupa berhenti, `thesis 13:00-14:00` untuk lupa mencatat, dan `log` untuk yang salah catat (`Enter` mengubah barisnya, `Super+X` membuang, `Enter` lagi mengembalikan). Yang baru dikoreksi tetap terpilih, juga jika pindah tempat. Tidak pernah dua hal di waktu yang sama: yang sudah tercatat tetap, dan panel menyebut sisanya. Jam yang belum lewat ("15:00 is still to come") atau yang selesai sebelum mulai ditolak dengan alasannya, bukan dianggap kemarin. Hanya hari ini dan tadi malam; merapikan minggu lalu bukan pekerjaan shell.
- **Waktu sebuah tugas juga ditulis ke `timeEntries` catatannya** (`tasks.sh track`), saat dijeda, diganti, atau selesai. Tidak selama berjalan, karena TaskNotes mengira timernya sendiri yang menyala, dan tidak jika kurang dari satu menit. Hanya bagian itu yang berubah, dan jika catatannya berubah bersamaan, tidak ada yang ditimpa. Yang gagal disimpan di `focus.json` (`owed`) dan dicoba lagi; menulis dua kali tidak menggandakan.
- Tesnya (`tests/focus-nested.sh`, `tests/change-nested.sh`, `tests/reminders-nested.sh`, `tests/time-nested.sh`) memakai tugas dan vault buatan (`tests/lib/fake-taskforge.py`). Isi vault yang asli tidak boleh muncul di tes atau screenshot: repo ini publik.

## Notifikasi

- `scripts/notifications.sh` memilih antara shell dan swaync, dengan pola yang sama seperti `bar.sh`. Hanya satu program bisa memegang nama D-Bus-nya, jadi kembali ke swaync me-restart shell.
- Perilaku bawaan disamakan dengan `swaync/config.json`: 5 detik untuk rendah, 10 detik untuk biasa, yang kritis tetap sampai ditutup dan menembus "do not disturb". Aturannya ada di `utils/Notices.js`. Menutup satu aplikasi menyisakan yang datang dalam satu detik terakhir (`closing`): yang ditutup hanya yang sempat dilihat.
- Baterai di 15% dan 5% menjadi notifikasi kritis, masing-masing sekali sampai isinya jelas bertambah (`daemons/BatteryWarning.qml`). Warnanya di bar tidak terlihat saat layar penuh atau saat bar disembunyikan. Dikirim lewat `notify-send`, jadi swaync juga menampilkannya.
- **Jawaban atas yang baru saja dilakukan sendiri** (screenshot, dikte, sticky, touchpad) dikirim dengan `--transient --hint=boolean:swaync-bypass-dnd:true`: muncul langsung, juga selama ada yang dikerjakan, lalu hilang tanpa dihitung. Yang lain dari skrip sendiri harus kritis; `tests/own-answers.test.mjs` menjaganya. Screenshot dari niri dikenali dari pengirimnya. `fuzzel-utils` belum begini ("Window renamed").
- Klik kiri = aksi bawaan aplikasi, klik kanan atau tengah = tutup. Di tab Waiting: Enter, 1–9 untuk tombol, `x` tutup, Space untuk teks panjang, `C` hapus semua, `D` do not disturb.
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

Mencakup Claude Code dan Pi, di Orca maupun terminal biasa, dimulai dari Orca. Memilih sesi berarti pindah ke sana. Orca menjawab "ok" tetapi mengabaikan permintaan chat di workspace yang tidak tampil, jadi workspace-nya dibuka dulu; uji lompatan selalu ke chat **lain**. Workspace folder dibuka dengan `terminal.reveal`, karena `worktree.activate` menolaknya. **Yang memanggil adalah yang dituju.** Selama pesan "… needs you" terlihat, `Super+A` memilih sesi itu dan klik (kiri atau kanan) pada pesannya langsung ke sana; tanpa pesan yang terpilih adalah yang paling lama menunggu. Urutan daftarnya tidak berubah. Selama panel atau menu leader terbuka pesannya menunggu, dan sepuluh detiknya baru mulai setelah itu (`AiSessions.busy`); jika sementara itu ada yang mulai dikerjakan, atau kamu sudah ke sana sendiri, ia tidak muncul lagi. Pesan yang muncul kurang dari 0,4 detik sebelum tombolnya ditekan belum terbaca, jadi tidak dihitung.

Menjawab atau memberi izin langsung dari panel belum dibuat, karena terlalu mudah menyetujui sesuatu yang belum dibaca.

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
