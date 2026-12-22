# Lektra Keymap Index

Keymap aktif untuk [lektra](https://lektra.readthedocs.io/) 0.8.1, didefinisikan di
[`config.toml`](file:///home/arundaya/dotfiles/lektra/config.toml) bagian `[keybindings]`.

- **Filosofi:** paritas [sioyek](file:///home/arundaya/dotfiles/sioyek/keys_user.config) (mnemonic vim), bukan namespace `Alt`.
- **Prefix mnemonic** untuk fitur khas lektra: `g` goto/global, `d` delete, `c` context/narrow, `s` layout, `z` view chrome, `a` annotation.
- `load_defaults = true` — default lektra tetap dimuat, lalu di-override per command (list = daftar penuh, bukan tambahan).
- Tidak ada binding ber-`Alt` sama sekali.

## Prefix

| Prefix | Domain | Contoh |
| :--- | :--- | :--- |
| `g` | goto / global | `g,g` first page, `g,b` bookmarks, `g,t` next tab |
| `d` | delete | `d,b` hapus bookmark, `d,m` hapus mark, `d,h` mode edit anotasi |
| `c` | context / narrow | `c,/` narrow ke section, `c,p` narrow ke halaman |
| `s` | layout | `s,v` vertical, `s,g` grid |
| `z` | view chrome | `z,p` thumbnail, `z,m` trim margins |
| `a` | annotation | `a,e` ellipse, `a,r` redact |

Chord ditulis dengan koma: tekan `g` lalu `t`.

Dua aturan Qt yang wajib dipatuhi (bug 2026-02 lahir dari sini):

1. **Huruf kapital TIDAK berarti Shift.** `"R"` == `"r"`, `"L,v"` == `"l,v"`. Selalu tulis `"Shift+R"`, `"Shift+H"`, `"g,Shift+M"`.
2. **Key pertama prefix tidak boleh punya binding tunggal.** Qt tak punya chord timeout: kalau key itu punya binding exact, binding tunggal menang instan dan chord-nya mati. Itu sebabnya layout pakai `s`, bukan `L` — `L` runtuh jadi `l` = `scroll_right`.

Akibat aturan 2, prefix yang dipakai sekarang (`g` `d` `c` `s` `z` `a`) semuanya tidak punya binding tunggal.

## Navigasi

| Key | Command | Asal |
| :--- | :--- | :--- |
| `j` / `Space` | `scroll_down` | sioyek `screen_down` |
| `k` / `Shift+Space` | `scroll_up` | sioyek `screen_up` |
| `h` / `l` | `scroll_left` / `scroll_right` | vim |
| `Ctrl+d` / `Ctrl+u` | half page | lektra default |
| `J` / `Ctrl+PgDn` / `PgDn` | `page_next` | sioyek `next_page` |
| `K` / `Ctrl+PgUp` / `PgUp` | `page_prev` | sioyek `previous_page` |
| `gg` / `Ctrl+Home` | `page_first` | sioyek `goto_beginning` |
| `G` | `page_last` | sioyek `goto_end` |
| `Ctrl+g` | `page_goto` | lektra default |
| `Backspace` / `Ctrl+Left` | `location_prev` | sioyek `prev_state` |
| `Shift+Backspace` / `Ctrl+Right` | `location_next` | sioyek `next_state` |

## Search

| Key | Command | Asal |
| :--- | :--- | :--- |
| `/` / `Ctrl+f` | `search` | sioyek |
| `n` / `N` | `search_next` / `search_prev` | sioyek |
| `Ctrl+Shift+f` | `search_regex` | lektra |
| `c,/` | `narrow_to_section` | sioyek `chapter_search` |
| `c,p` / `c,r` / `c,w` | `narrow_to_pages` / `narrow_to_region` / `widen_region` | lektra |

## Zoom / fit / rotate

| Key | Command | Asal |
| :--- | :--- | :--- |
| `+` / `-` | `zoom_in` / `zoom_out` | sioyek |
| `0` | `zoom_reset` | lektra |
| `=` / `F9` | `fit_width` | sioyek |
| `F10` | `fit_width_smart` | sioyek |
| `Ctrl+Shift+H` / `Ctrl+Shift+=` | `fit_height` / `fit_page` | lektra |
| `r` / `Shift+R` (`>` / `<`) | `rotate_clock` / `rotate_anticlock` | sioyek |
| `i` / `F8` | `invert_color` | sioyek dark mode |
| `F11` | `fullscreen` | sioyek |
| `F5` | `presentation_mode` | sioyek |

## View chrome (prefix `z`)

| Key | Command |
| :--- | :--- |
| `z,p` | `thumbnail_panel` |
| `z,o` | `toggle_minimap` |
| `z,m` | `trim_margins` |
| `z,s` | `statusbar` |
| `z,n` | `menubar` |
| `z,f` | `focus_mode` |

## File

| Key | Command | Asal |
| :--- | :--- | :--- |
| `o` / `Ctrl+Shift+O` | `file_picker` | sioyek `open_document` |
| `Ctrl+o` | `file_open_dwim` | sioyek `open_document_embedded` |
| `Shift+O` | `files_recent` | sioyek `open_prev_doc` |
| `Ctrl+s` | `file_save` | lektra default |

## Tab

| Key | Command |
| :--- | :--- |
| `]` / `[` | `tab_next` / `tab_prev` |
| `Ctrl+Tab` / `Ctrl+Shift+Tab` | `tab_next` / `tab_prev` |
| `x` | `close_smart` (init.lua): split dulu, tab kalau tinggal satu |
| `Shift+X` | `tabs_close_others` |
| `Ctrl+1` … `Ctrl+9` | `tab_1`, `tab_2`, `tab_3`, `tab_4`, `tab_5`, `tab_6`, `tab_7`, `tab_8`, `tab_9` |
| `g,i` | `tab_goto` |
| `g,m` / `g,Shift+M` | `tab_move_left` / `tab_move_right` |
| `g,u` | `reopen_last_closed_file` |

### Smart close (`init.lua`)

`x` tidak langsung memanggil `tab_close`. `init.lua` mendaftarkan command
`close_smart` dan me-rebind `x` ke sana:

| Kondisi | Aksi |
| :--- | :--- |
| Tab punya > 1 split | `container:close_view()` — tutup split aktif |
| Tab punya 1 split | `lektra.cmd.execute("tab_close")` — tutup tab |
| Tidak ada dokumen | `lektra.cmd.execute("tab_close")` |

`init.lua` dimuat **setelah** `[keybindings]` (`Lektra::construct()`: `initConfig()`
lalu `initLua()`), jadi binding di `init.lua` menang dan shortcut lama dicabut
otomatis. `tab_close = "x"` di `config.toml` tetap ada sebagai fallback untuk
`lektra -c config.toml` (jalur itu melewati `init.lua`).

## Split (vim `Ctrl+W`)

| Key | Command |
| :--- | :--- |
| `Ctrl+W,h/j/k/l` | `split_focus_left/down/up/right` |
| `Ctrl+W,v` / `Ctrl+W,s` | `split_vertical` / `split_horizontal` |
| `Ctrl+W,c` | `split_close` |
| `Ctrl+W,o` | `split_close_others` |
| `Ctrl+W,Shift+-` | `split_maximize` |
| `Ctrl+W,Shift+T` / `Ctrl+W,Shift+W` | `split_to_tabs` / `split_to_windows` |

## Page layout (prefix `s`)

| Key | Command |
| :--- | :--- |
| `s,s` | `layout_single` |
| `s,v` | `layout_vertical` |
| `s,h` | `layout_horizontal` |
| `s,b` | `layout_book` |
| `s,g` | `layout_grid` |
| `s,c` | `grid_columns` |

## Mark & bookmark

| Key | Command | Asal |
| :--- | :--- | :--- |
| `m` / `` ` `` | `mark_set` / `mark_goto` | sioyek |
| `d,m` | `mark_delete` | lektra (sioyek tak punya) |
| `b` | `bookmark_add` | sioyek |
| `d,b` | `bookmark_remove` | sioyek `delete_bookmark` |
| `g,b` | `bookmarks` | sioyek `goto_bookmark` |

## Anotasi

| Key | Command | Asal |
| :--- | :--- | :--- |
| `1` | `selection_mode_text` | lektra default |
| `2` / `Shift+H` | `annot_highlight_mode` | sioyek `add_highlight` |
| `3` | `annot_rect_mode` | lektra default |
| `4` | `selection_mode_region` | lektra default |
| `5` | `annot_popup_mode` | lektra default |
| `6` | `annot_underline_mode` | lektra default |
| `7` / `d,h` | `annot_edit_mode` | sioyek `delete_highlight` (approx) |
| `8` / `9` | `annot_strikeout_mode` / `annot_squiggly_mode` | lektra |
| `a,e` / `a,p` / `a,n` | `annot_ellipse_mode` / `annot_polygon_mode` / `annot_note_mode` | lektra |
| `a,r` / `a,i` | `annot_redact_mode` / `annot_image` | lektra |
| `a,c` / `a,m` | `picker_annot_comment_search` / `toggle_comment_markers` | lektra |
| `g,h` | `picker_highlight_search` | sioyek `goto_highlight` |
| `y` / `Ctrl+c` | `selection_copy` | sioyek `copy` |
| `p` | `portal` | sioyek |
| `t` / `f` / `:` | `picker_outline` / `link_hint_visit` / `command_palette` | sioyek |

## Caret mode (lektra-only)

| Key | Command | Catatan |
| :--- | :--- | :--- |
| `v` / `F7` | `caret_mode` | sioyek `keyboard_select` |
| `Shift+V` | `caret_visual_line` | lektra default |
| `w` / `Shift+B` | `caret_word_next` / `caret_word_prev` | `b` dipakai bookmark |
| `Shift+Left` / `Shift+Right` | `caret_select_left` / `caret_select_right` | `Shift+H`/`Shift+L` dilepas |

## Key yang sengaja dilepas

| Command | Alasan |
| :--- | :--- |
| `file_open_tab` | `o` sekarang `file_picker` (sioyek) |
| `caret_locate` | `F8` dipakai `invert_color` (sioyek) |
| `caret_doc_start` | `Ctrl+Home` dipakai `page_first` (sioyek) |
| `visual_line_mode` | `v` dipakai `caret_mode` (sioyek) |
| `print` | `Ctrl+p` memblokir UI (dialog print modal), bikin ngelag |

Dilepas lewat list kosong: `command = []` (lektra menghapus seluruh shortcut command itu).

## Palette-only

Command tanpa binding, dipanggil lewat `:`:

`bibtex`, `export_pages`, `export_outline`, `export_highlights`, `copy_page_image`,
`file_properties`, `open_config`, `open_containing_folder`, `generate_outline`, `print`,
`sync_view`, `sync_view_all`, `sync_view_stop`, `session_save`, `session_save_as`,
`session_load`, `tab_rename`, `tabs_close_left`, `tabs_close_right`, `tabs_select_all`,
`tabs_select_clear`, `tabs_select_toggle`, `tabs_merge_horizontal`, `tabs_merge_vertical`,
`tabs_move_to_window`, `tabs_split_out`, `color_eyedrop`, `set_dpr`,
`laser_pointer_cursor`, `file_encrypt`, `file_decrypt`, `show_tutorial_file`,
`flip_horizontal`, `flip_vertical`, `redo`, `run_last_command`, `zoom_to_selection`.

`llm_view` tidak ada di build ini (0.8.1 tanpa LLM); kalau build dengan LLM, tambahkan sendiri di palette.

## Gap vs sioyek

Tidak ada padanan di lektra: numeric prefix (`150gg`, `3j`), `next_chapter`/`prev_chapter`
(`gc`/`gC`), `goto_definition` (`Ctrl+]`), `overview_definition` (`l`),
`external_search` (`s`), `toggle_synctex` (`F4`), `toggle_mouse_drag_mode` (`F6`),
`toggle_visual_scroll` (`F7`), `delete_portal` (`dp`), `edit_portal` (`P`),
`goto_left_smart`/`goto_right_smart` (`^`/`$`), `zz`, `new_window` (`Ctrl+t`), `quit` (`q`).

Slot `s` di sioyek adalah `external_search`. Di sini `s` dipakai sebagai prefix layout,
jadi kalau `external_search` suatu saat dipetakan, jangan pakai `s` — pilih key lain.

## Verifikasi

Setiap perubahan keymap divalidasi 4 tahap:

1. `python3 -c 'import tomllib...'` + JSON Schema upstream `schema/lektra-config.schema.json` → 0 error.
2. Semua nama command dicek ke `lektra --list-commands` (220 command).
3. **Audit duplikat dengan normalisasi case**: bandingkan `QKeySequence(k).toString(PortableText)`,
   bukan string mentah — `"R"` dan `"r"` normalisasi sama. Sekaligus cek tiap key pertama prefix
   tidak punya binding tunggal.
4. Runtime probe offscreen: `XDG_CONFIG_HOME` sementara + `init.lua` yang memanggil `lektra.keymap.get()`,
   lalu bandingkan hasilnya dengan isi `config.toml`.

Catatan tahap 4: `lektra.keymap.get()` mengembalikan string apa adanya dari config (bukan hasil
normalisasi `QKeySequence`), jadi tahap 3 dan 4 wajib dilakukan keduanya.

Tahap 5 untuk `init.lua`: `luajit -bl init.lua /dev/null` (syntax), lalu cek
`lektra --list-commands | grep close_smart` setelah aplikasi dijalankan — command
dari Lua masuk registry yang sama, jadi muncul di command palette.
