#!/usr/bin/env python3
"""A stand-in for polkit on the private bus of a test. "Ask" makes it want a password,
"Withdraw" takes that back; how each ends is written to $COMMAND_LOG."""
import os
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
bus = dbus.SessionBus()
AUTHORITY, AGENT = "org.freedesktop.PolicyKit1.Authority", "org.freedesktop.PolicyKit1.AuthenticationAgent"


def record(text):
    with open(os.environ["COMMAND_LOG"], "a") as file:
        file.write(text + "\n")


class Authority(dbus.service.Object):
    agent = None
    asked = 0

    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return {"BackendName": "fake", "BackendVersion": "1", "BackendFeatures": dbus.UInt32(0)}

    def register(self, path, sender):
        if self.agent:
            raise dbus.DBusException("An authentication agent already exists for the given subject", name="org.freedesktop.PolicyKit1.Error.Failed")
        self.agent = (sender, path)
        record("polkit registered")

    @dbus.service.method(AUTHORITY, in_signature="(sa{sv})ss", sender_keyword="sender")
    def RegisterAuthenticationAgent(self, subject, locale, path, sender=None):
        self.register(path, sender)

    @dbus.service.method(AUTHORITY, in_signature="(sa{sv})ssa{sv}", sender_keyword="sender")
    def RegisterAuthenticationAgentWithOptions(self, subject, locale, path, options, sender=None):
        self.register(path, sender)

    @dbus.service.method(AUTHORITY, in_signature="(sa{sv})s")
    def UnregisterAuthenticationAgent(self, subject, path):
        self.agent = None
        record("polkit unregistered")

    def call(self, method, *args, **handlers):
        dbus.Interface(bus.get_object(self.agent[0], self.agent[1], introspect=False), AGENT).get_dbus_method(method)(*args, **handlers)

    @dbus.service.method("test.Polkit", in_signature="s")
    def Ask(self, message):
        self.asked += 1
        name = f"request {self.asked}"
        # Two administrators, and this user is not the first.
        people = [dbus.Struct(("unix-user", dbus.Dictionary({"uid": dbus.UInt32(uid)}, signature="sv")), signature="sa{sv}") for uid in (0, os.getuid())]
        self.call("BeginAuthentication", "org.example.change-things", message, "", dbus.Dictionary({}, signature="ss"),
                  f"cookie-{self.asked}", dbus.Array(people, signature="(sa{sv})"), timeout=300,
                  reply_handler=lambda: record(f"{name} answered"), error_handler=lambda error: record(f"{name} refused"))

    @dbus.service.method("test.Polkit")
    def Occupy(self):
        self.agent = ("another", "/")
        record("polkit occupied")

    @dbus.service.method("test.Polkit")
    def Withdraw(self):
        self.call("CancelAuthentication", f"cookie-{self.asked}", reply_handler=lambda: None, error_handler=lambda error: None)


name = dbus.service.BusName("org.freedesktop.PolicyKit1", bus)
authority = Authority(name, "/org/freedesktop/PolicyKit1/Authority")
GLib.MainLoop().run()
