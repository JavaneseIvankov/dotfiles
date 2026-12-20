import QtQuick
import QtTest
import "../../quickshell/utils/Format.js" as F

TestCase {
  name: "BarFormat"

  // ------------------------------------------------------------- clock

  function test_clock_text() {
    compare(F.clockText(9, 5), "09:05");
    compare(F.clockText(0, 0), "00:00");
    compare(F.clockText(23, 59), "23:59");
  }

  function test_clock_alt_text() {
    var d = new Date(2026, 0, 3);
    compare(F.clockAltText(d), "2026-01-03");
    compare(F.clockAltText(null), "");
  }

  // -------------------------------------------------------- workspaces

  function test_workspace_label_prefers_name() {
    compare(F.workspaceLabel({ id: 1, idx: 1, name: "(1)main" }), "(1)main");
    compare(F.workspaceLabel({ id: 2, idx: 2, name: null }), "2");
    compare(F.workspaceLabel({ id: 3, idx: 3, name: "" }), "3");
    compare(F.workspaceLabel(null), "");
  }

  function test_sort_workspaces_by_idx() {
    var sorted = F.sortWorkspaces([
      { id: 4, idx: 2 }, { id: 1, idx: 1 }, { id: 5, idx: 3 }
    ]);
    compare(sorted.map(function (w) { return w.idx; }).join(","), "1,2,3");
  }

  function test_workspace_active_urgent() {
    verify(F.workspaceActive({ is_active: true }));
    verify(!F.workspaceActive({ is_active: false }));
    verify(F.workspaceUrgent({ is_urgent: true }));
    verify(!F.workspaceUrgent({}));
  }

  // ------------------------------------------------------------ window

  function test_window_label() {
    compare(F.windowLabel({ title: "Orca" }), "Orca");
    compare(F.windowLabel({ title: null }), "");
    compare(F.windowLabel(null), "");
  }

  // --------------------------------------------------------------- cpu

  function test_parse_proc_stat() {
    var s = F.parseProcStat("cpu  2662470 18883 1066909 22906522 145640 202395 116165 0 0 0");
    compare(s.idle, 22906522 + 145640);
    compare(s.total, 2662470 + 18883 + 1066909 + 22906522 + 145640 + 202395 + 116165);
    compare(F.parseProcStat("garbage"), null);
    compare(F.parseProcStat(""), null);
  }

  function test_cpu_usage_delta() {
    var a = { total: 1000, idle: 500 };
    var b = { total: 1100, idle: 550 };
    compare(F.cpuUsage(a, b), 50);
    compare(F.cpuUsage(a, a), 0);
    compare(F.cpuUsage(null, b), 0);
    // clamped
    compare(F.cpuUsage({ total: 1000, idle: 500 }, { total: 1100, idle: 400 }), 100);
  }

  function test_cpu_text() {
    compare(F.cpuText(37), "37% ");
    compare(F.cpuText(0), "0% ");
    compare(F.cpuText(100), "100% ");
  }

  // ------------------------------------------------------------ memory

  function test_parse_meminfo_and_percent() {
    var info = F.parseMeminfo("MemTotal: 1000 kB\nMemAvailable: 400 kB\n");
    compare(info.total, 1000);
    compare(info.available, 400);
    compare(F.memoryPercent(info), 60);
  }

  function test_meminfo_fallback_without_available() {
    var info = F.parseMeminfo("MemTotal: 1000 kB\nMemFree: 200 kB\nBuffers: 100 kB\nCached: 100 kB\n");
    compare(info.available, 400);
    compare(F.memoryPercent(info), 60);
  }

  function test_memory_text() {
    compare(F.memoryText(83), "83% ");
    compare(F.memoryText(0), "0% ");
  }

  // ------------------------------------------------------- temperature

  function test_parse_temp_milli() {
    compare(F.parseTempMilli("55850\n"), 56);
    compare(F.parseTempMilli("20000"), 20);
    compare(F.parseTempMilli(""), null);
    compare(F.parseTempMilli("abc"), null);
    compare(F.parseTempMilli(null), null);
  }

  function test_pick_temperature_takes_hottest() {
    compare(F.pickTemperature(["53850", "52000", "20000", "50"]), 54);
    compare(F.pickTemperature([]), null);
    compare(F.pickTemperature(null), null);
  }

  function test_temperature_text() {
    compare(F.temperatureText(56), "56\u00b0C \uF2C9");
    compare(F.temperatureText(null), "--\u00b0C \uF2C9");
  }

  function test_temperature_critical_threshold() {
    verify(F.temperatureCritical(80, 80));
    verify(F.temperatureCritical(95));
    verify(!F.temperatureCritical(79));
    verify(!F.temperatureCritical(null));
  }

  // ----------------------------------------------------------- battery

  function test_battery_icon_selection() {
    var icons = F.BATTERY_ICONS;
    compare(icons.length, 5);
    compare(F.batteryIcon(0), icons[0]);
    compare(F.batteryIcon(19), icons[0]);
    compare(F.batteryIcon(20), icons[1]);
    compare(F.batteryIcon(60), icons[3]);
    compare(F.batteryIcon(100), icons[4]);
    compare(F.batteryIcon(150), icons[4]);
    compare(F.batteryIcon(-5), icons[0]);
  }

  function test_battery_state() {
    compare(F.batteryState(50, "Charging"), "charging");
    compare(F.batteryState(50, "Full"), "full");
    compare(F.batteryState(50, "Not charging"), "plugged");
    compare(F.batteryState(50, "Discharging"), "normal");
    compare(F.batteryState(29, "Discharging"), "warning");
    compare(F.batteryState(30, "Discharging"), "normal");
  }

  function test_battery_critical() {
    verify(F.batteryCritical(14));
    verify(!F.batteryCritical(15));
  }

  function test_battery_text_variants() {
    compare(F.batteryText(100, "Full"), "100% " + F.batteryIcon(100));
    compare(F.batteryText(50, "Charging"), "50% " + String.fromCodePoint(0xF0084));
    compare(F.batteryText(50, "Not charging"), "50% \uF1E6");
    compare(F.batteryText(20, "Discharging"), "20% " + F.batteryIcon(20));
  }

  function test_parse_battery() {
    var b = F.parseBattery("100\nFull\n");
    compare(b.capacity, 100);
    compare(b.status, "Full");
    var bad = F.parseBattery("");
    compare(bad.capacity, null);
  }

  // -------------------------------------------------------- pulseaudio

  function test_parse_wpctl_volume() {
    var v = F.parseWpctlVolume("Volume: 1.00\n");
    compare(v.volume, 100);
    verify(!v.muted);
    var m = F.parseWpctlVolume("Volume: 0.40 [MUTED]\n");
    compare(m.volume, 40);
    verify(m.muted);
    compare(F.parseWpctlVolume("nope"), null);
  }

  function test_pulse_icon_selection() {
    compare(F.pulseIcon(0), F.PULSE_ICONS[0]);
    compare(F.pulseIcon(40), F.PULSE_ICONS[1]);
    compare(F.pulseIcon(100), F.PULSE_ICONS[2]);
  }

  function test_pulse_text() {
    compare(F.pulseText({ volume: 100, muted: false, sourceVolume: 100, sourceMuted: false }),
            "100% \uF028  100% \uF130");
    compare(F.pulseText({ volume: 0, muted: true, sourceVolume: 0, sourceMuted: true }),
            String.fromCodePoint(0xF075F) + " \uF131");
  }

  // ------------------------------------------------- power-profiles-daemon

  function test_power_profile_key() {
    compare(F.powerProfileKey("power-saver"), "power-saver");
    compare(F.powerProfileKey("PowerSaver"), "power-saver");
    compare(F.powerProfileKey("balanced"), "balanced");
    compare(F.powerProfileKey("performance"), "performance");
    compare(F.powerProfileKey("weird"), "default");
  }

  function test_power_profile_icon() {
    compare(F.powerProfileIcon("power-saver"), "\uF06C");
    compare(F.powerProfileIcon("balanced"), "\uF24E");
    compare(F.powerProfileIcon("performance"), "\uF0E7");
    compare(F.powerProfileIcon("unknown"), "\uF0E7");
  }

  // ------------------------------------------------------ idle inhibitor

  function test_idle_icon() {
    compare(F.idleIcon(true), "\uF06E");
    compare(F.idleIcon(false), "\uF070");
  }

  // --------------------------------------------------------------- mpd

  function test_parse_mpd_lines() {
    var map = F.parseMpdLines("state: play\nArtist: A\nsong: 3\nOK\n");
    compare(map.state, "play");
    compare(map.artist, "A");
    compare(map.song, "3");
  }

  function test_mpd_clock() {
    compare(F.mpdClock(0), "0:00");
    compare(F.mpdClock(65), "1:05");
    compare(F.mpdClock("75"), "1:15");
    compare(F.mpdClock(-1), "0:00");
  }

  function test_mpd_state_disconnected() {
    compare(F.mpdState({}).connected, false);
    compare(F.mpdText(F.mpdState({})), "Disconnected \uF001");
  }

  function test_mpd_state_playing() {
    var st = F.mpdState(F.parseMpdLines(
      "state: play\nArtist: A\nAlbum: B\nTitle: C\nelapsed: 65\nduration: 130\n"
      + "song: 2\nplaylistlength: 9\nvolume: 80\nOK\n"));
    verify(st.connected);
    verify(st.playing);
    verify(!st.paused);
    compare(F.mpdText(st),
      "\uF04B \uF074 A - B - C (1:05/2:10) \u2E282|9\u2E29 80% \uF001");
  }

  function test_mpd_state_paused_and_stopped() {
    var paused = F.mpdState({ state: "pause", artist: "A", album: "B", title: "C" });
    verify(paused.paused);
    compare(F.mpdText(paused).indexOf("\uF04C"), 0);
    var stopped = F.mpdState({ state: "stop" });
    verify(stopped.stopped);
    compare(F.mpdText(stopped), "\uF074 Stopped \uF001");
  }
}
