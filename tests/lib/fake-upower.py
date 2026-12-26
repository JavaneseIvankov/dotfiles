#!/usr/bin/env python3
"""A stand-in for UPower on the private bus of a test: one battery, full enough at first.
"Drain" sets what is left in percent, "Plug" puts the charger in or takes it out."""
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
POWER, DEVICE, PROPERTIES = "org.freedesktop.UPower", "org.freedesktop.UPower.Device", "org.freedesktop.DBus.Properties"
PATH = "/org/freedesktop/UPower/devices/DisplayDevice"


class Thing(dbus.service.Object):
    def __init__(self, path, interface, values):
        super().__init__(name, path)
        self.interface, self.values = interface, values

    @dbus.service.method(PROPERTIES, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return self.values if interface == self.interface else {}

    @dbus.service.method(PROPERTIES, in_signature="ss", out_signature="v")
    def Get(self, interface, key):
        return self.values[key]

    @dbus.service.signal(PROPERTIES, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, gone):
        pass

    def set(self, **values):
        self.values.update(values)
        self.PropertiesChanged(self.interface, values, [])


class Power(Thing):
    @dbus.service.method(POWER, out_signature="ao")
    def EnumerateDevices(self):
        return dbus.Array([], signature="o")

    @dbus.service.method(POWER, out_signature="o")
    def GetDisplayDevice(self):
        return dbus.ObjectPath(PATH)

    @dbus.service.method("test.UPower", in_signature="d")
    def Drain(self, percent):
        battery.set(Percentage=dbus.Double(percent))

    @dbus.service.method("test.UPower", in_signature="b")
    def Plug(self, plugged):
        self.set(OnBattery=dbus.Boolean(not plugged))


name = dbus.service.BusName(POWER, bus)
battery = Thing(PATH, DEVICE, {"Type": dbus.UInt32(2), "PowerSupply": True, "IsPresent": True, "State": dbus.UInt32(2), "Percentage": 60.0,
                               "TimeToEmpty": dbus.Int64(1500), "TimeToFull": dbus.Int64(0), "NativePath": "fake", "Model": "fake"})
power = Power("/org/freedesktop/UPower", POWER, {"OnBattery": True, "DaemonVersion": "1"})
GLib.MainLoop().run()
