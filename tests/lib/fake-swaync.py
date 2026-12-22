#!/usr/bin/env python3
"""Holds the D-Bus name swaync would, for as long as its $RUNNING file exists."""
import os, sys
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
name = dbus.service.BusName("org.freedesktop.Notifications", dbus.SessionBus())
GLib.timeout_add(50, lambda: os.path.exists(os.environ["RUNNING"] + "/swaync") or sys.exit(0))
GLib.MainLoop().run()
