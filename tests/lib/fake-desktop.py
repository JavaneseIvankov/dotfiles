#!/usr/bin/env python3
"""A tray icon with a menu and a music player, on the private session bus of a test.
What is done to them is written to $COMMAND_LOG."""
import os
import dbus, dbus.bus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
PROPERTIES = "org.freedesktop.DBus.Properties"
ITEM, MENU = "org.kde.StatusNotifierItem", "com.canonical.dbusmenu"
PLAYER, ROOT = "org.mpris.MediaPlayer2.Player", "org.mpris.MediaPlayer2"


def record(text):
    with open(os.environ["COMMAND_LOG"], "a") as file:
        file.write(text + "\n")


class Thing(dbus.service.Object):
    values = {}

    @dbus.service.method(PROPERTIES, in_signature="ss", out_signature="v")
    def Get(self, interface, name):
        if name not in self.values.get(interface, {}):
            raise dbus.exceptions.DBusException("no such property", name="org.freedesktop.DBus.Error.UnknownProperty")
        return self.values[interface][name]

    @dbus.service.method(PROPERTIES, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return self.values.get(interface, {})

    @dbus.service.signal(PROPERTIES, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, gone):
        pass


class Tray(Thing):
    """An icon that can be opened as well, though its menu comes first."""
    values = {ITEM: {"Id": "fake-tray", "Title": "Fake Tray", "Status": "Active", "Category": "ApplicationStatus",
                     "IconName": "kitty", "ItemIsMenu": False, "Menu": dbus.ObjectPath("/Menu")}}

    @dbus.service.method(ITEM, in_signature="ii")
    def Activate(self, x, y):
        record("tray activated")


class Indicator(Thing):
    """As libappindicator makes them: a name for programs, a menu, and nothing to activate."""
    values = {ITEM: {"Id": "systray", "Title": "tray_linux_release", "Status": "Active", "Category": "ApplicationStatus",
                     "IconName": "kitty", "Menu": dbus.ObjectPath("/Second")}}


class Menu(Thing):
    values = {MENU: {"Version": dbus.UInt32(3), "Status": "normal", "TextDirection": "ltr"}}
    entries = {1: {"label": "_Sync now"}, 2: {"type": "separator"}, 3: {"label": "More", "children-display": "submenu"},
               4: {"label": "Deep choice"}, 5: {"label": "Not now", "enabled": False}}
    children = {0: [1, 2, 3, 5], 3: [4]}

    def __init__(self, bus, path, entries=None, children=None):
        super().__init__(bus, path)
        self.entries, self.children, self.revision = entries or self.entries, children or self.children, 1

    @dbus.service.signal(MENU, signature="a(ia{sv})a(ias)")
    def ItemsPropertiesUpdated(self, changed, gone):
        pass

    def node(self, number, depth):
        below = [dbus.Struct(self.node(n, depth - 1), signature="ia{sv}av", variant_level=1)
                 for n in self.children.get(number, [])] if depth else []
        return dbus.Int32(number), dbus.Dictionary(self.entries.get(number, {}), signature="sv"), dbus.Array(below, signature="v")

    @dbus.service.method(MENU, in_signature="iias", out_signature="u(ia{sv}av)")
    def GetLayout(self, parent, depth, names):
        return dbus.UInt32(1), self.node(parent, depth if depth >= 0 else 9)

    @dbus.service.method(MENU, in_signature="aias", out_signature="a(ia{sv})")
    def GetGroupProperties(self, numbers, names):
        return dbus.Array([(n, dbus.Dictionary(self.entries.get(n, {}), signature="sv")) for n in numbers], signature="(ia{sv})")

    @dbus.service.method(MENU, in_signature="i", out_signature="b")
    def AboutToShow(self, number):
        return False

    @dbus.service.method(MENU, in_signature="isvu")
    def Event(self, number, kind, data, when):
        if kind == "clicked":
            entry = self.entries[number]
            record(f"tray chose {entry['label']}")
            if "toggle-type" in entry:
                entry["toggle-state"] = 1 - entry["toggle-state"]
                self.ItemsPropertiesUpdated([(number, dbus.Dictionary({"toggle-state": entry["toggle-state"]}, signature="sv"))], dbus.Array([], signature="(ias)"))


class Player(Thing):
    values = {
        ROOT: {"Identity": "Fake Player", "CanQuit": False, "CanRaise": False, "HasTrackList": False, "DesktopEntry": "",
               "SupportedUriSchemes": dbus.Array([], signature="s"), "SupportedMimeTypes": dbus.Array([], signature="s")},
        PLAYER: {"PlaybackStatus": "Playing", "CanPlay": True, "CanPause": True, "CanControl": True, "CanGoNext": True,
                 "CanGoPrevious": True, "CanSeek": False, "Rate": 1.0, "MinimumRate": 1.0, "MaximumRate": 1.0, "Volume": 1.0,
                 "Position": dbus.Int64(0), "Metadata": dbus.Dictionary({
                     "mpris:trackid": dbus.ObjectPath("/track"), "xesam:title": "A Song With <b>Tags</b>",
                     "xesam:artist": dbus.Array(["Someone"], signature="s")}, signature="sv")}}

    def __init__(self, bus, path, name="player"):
        super().__init__(bus, path)
        self.name, self.values = name, {interface: dict(values) for interface, values in self.values.items()}

    def status(self, new):
        self.values[PLAYER]["PlaybackStatus"] = new
        self.PropertiesChanged(PLAYER, {"PlaybackStatus": new}, [])
        record(f"{self.name} {new}")

    @dbus.service.method(PLAYER)
    def Pause(self):
        self.status("Paused")

    @dbus.service.method(PLAYER)
    def Play(self):
        self.status("Playing")

    @dbus.service.method(PLAYER)
    def PlayPause(self):
        self.status("Paused" if self.values[PLAYER]["PlaybackStatus"] == "Playing" else "Playing")

    @dbus.service.method(PLAYER)
    def Next(self):
        record(f"{self.name} next")

    @dbus.service.method(PLAYER)
    def Previous(self):
        record(f"{self.name} previous")


# A paused player that is there first: nobody should start this one by accident.
other_bus = dbus.bus.BusConnection(os.environ["DBUS_SESSION_BUS_ADDRESS"])
other = Player(other_bus, "/org/mpris/MediaPlayer2", "other")
other.values[PLAYER]["PlaybackStatus"] = "Paused"
other_name = dbus.service.BusName("org.mpris.MediaPlayer2.other", other_bus)
second = Menu(bus, "/Second", {1: {"label": "9Router (Port 1)", "enabled": False}, 2: {"label": "Dashboard"},
                                3: {"label": "Auto-start", "toggle-type": "checkmark", "toggle-state": 0}}, {0: [1, 2, 3]})
things = [Tray(bus, "/StatusNotifierItem"), Indicator(bus, "/Other"), Menu(bus, "/Menu"), second, Player(bus, "/org/mpris/MediaPlayer2")]
watcher = bus.get_object("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher")
watcher.RegisterStatusNotifierItem(bus.get_unique_name(), dbus_interface="org.kde.StatusNotifierWatcher")
# As libappindicator: only the path, the watcher knows who calls.
watcher.RegisterStatusNotifierItem("/Other", dbus_interface="org.kde.StatusNotifierWatcher")
# Later, so that the other one is surely the first in the list.
GLib.timeout_add(300, lambda: things.append(dbus.service.BusName("org.mpris.MediaPlayer2.fake", bus)))
GLib.MainLoop().run()
