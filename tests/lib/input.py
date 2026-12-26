#!/usr/bin/env python3
"""Real key presses and clicks for a nested compositor.

Speaks to $WAYLAND_DISPLAY through the virtual keyboard and pointer protocols.
wtype is not enough: it invents its own key codes, which a compositor running
inside another one reads as the wrong keys.

    input.py down:super tap:e until:"test -e file" tap:e up:super tap:shift+m click:400,81 rclick:400,81 mclick:400,81 move:9,9 wheel:3
"""
import ctypes, os, socket, struct, subprocess, sys, time

CODES = {name: code + 1 for code, name in enumerate(
    "esc 1 2 3 4 5 6 7 8 9 0 minus equal backspace tab q w e r t y u i o p lbracket rbracket "
    "enter ctrl a s d f g h j k l semicolon quote grave shift backslash z x c v b n m".split())}
CODES.update({"alt": 56, "super": 125, "up": 103, "down": 108, "left": 105, "right": 106, "end": 107, "home": 102,
              "comma": 51, "dot": 52, "slash": 53, "space": 57, "pagedown": 109, "volumeup": 115})
MODIFIERS = {"shift": 1, "ctrl": 4, "alt": 8, "super": 64}


def keymap():
    """The plain US layout, so key codes mean what they do on a real keyboard."""
    xkb = ctypes.CDLL("libxkbcommon.so.0")
    for name in ("xkb_context_new", "xkb_keymap_new_from_names", "xkb_keymap_get_as_string"):
        getattr(xkb, name).restype = ctypes.c_void_p
    context = ctypes.c_void_p(xkb.xkb_context_new(0))
    names = (ctypes.c_char_p * 5)(b"evdev", b"pc105", b"us", b"", b"")
    compiled = ctypes.c_void_p(xkb.xkb_keymap_new_from_names(context, names, 0))
    return ctypes.string_at(xkb.xkb_keymap_get_as_string(compiled, 1)) + b"\0"


class Wayland:
    def __init__(self):
        self.socket = socket.socket(socket.AF_UNIX)
        self.socket.settimeout(5)
        self.socket.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
        self.last_id, self.buffer, self.globals = 1, b"", {}
        self.registry = self.new_id()
        self.send(1, 1, struct.pack("I", self.registry))
        self.sync()

    def new_id(self):
        self.last_id += 1
        return self.last_id

    def send(self, target, opcode, body=b"", fds=()):
        socket.send_fds(self.socket, [struct.pack("II", target, (len(body) + 8) << 16 | opcode) + body], fds)

    def sync(self):
        """Return once the compositor has handled everything sent so far."""
        done = self.new_id()
        self.send(1, 0, struct.pack("I", done))
        while True:
            while len(self.buffer) < 8 or len(self.buffer) < struct.unpack_from("I", self.buffer, 4)[0] >> 16:
                data = self.socket.recv(65536)
                if not data:
                    sys.exit("input: the compositor closed the connection")
                self.buffer += data
            target, word = struct.unpack_from("II", self.buffer)
            body, self.buffer = self.buffer[8:word >> 16], self.buffer[word >> 16:]
            if target == 1 and word & 0xFFFF == 0:
                sys.exit(f"input: protocol error {body!r}")
            if target == self.registry and word & 0xFFFF == 0:
                name, length = struct.unpack_from("II", body)
                self.globals[body[8:8 + length - 1].decode()] = name
            if target == done:
                return

    def bind(self, interface):
        new = self.new_id()
        text = interface.encode() + b"\0"
        self.send(self.registry, 0, struct.pack("II", self.globals[interface], len(text))
                  + text.ljust(-(-len(text) // 4) * 4, b"\0") + struct.pack("II", 1, new))
        return new


def now():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


def main(steps):
    # What `until` commands see: the compositor under test, not the one typed into.
    own = {name: os.environ[f"INNER_{name}"] for name in ("XDG_RUNTIME_DIR", "WAYLAND_DISPLAY") if f"INNER_{name}" in os.environ}
    wayland = Wayland()
    seat = wayland.bind("wl_seat")
    keyboards = wayland.bind("zwp_virtual_keyboard_manager_v1")
    pointers = wayland.bind("zwlr_virtual_pointer_manager_v1")
    # Wayland wants new ids in the order they are used.
    keyboard = wayland.new_id()
    wayland.send(keyboards, 0, struct.pack("II", seat, keyboard))
    pointer = wayland.new_id()
    wayland.send(pointers, 0, struct.pack("II", seat, pointer))
    text = keymap()
    memory = os.memfd_create("keymap")
    os.write(memory, text)
    wayland.send(keyboard, 0, struct.pack("II", 1, len(text)), [memory])
    wayland.sync()
    held = 0

    def press(name, state):
        nonlocal held
        wayland.send(keyboard, 1, struct.pack("III", now(), CODES[name], state))
        if name in MODIFIERS:
            held = held | MODIFIERS[name] if state else held & ~MODIFIERS[name]
            wayland.send(keyboard, 2, struct.pack("IIII", held, 0, 0, 0))
        wayland.sync()
        time.sleep(0.01)

    for step in steps:
        action, _, value = step.partition(":")
        if action == "wait":
            time.sleep(int(value) / 1000)
        elif action == "until":  # a shell command that has to succeed first
            for _ in range(100):
                if subprocess.run(["bash", "-c", value], env={**os.environ, **own}).returncode == 0:
                    break
                time.sleep(0.05)
            else:
                sys.exit(f"input: still waiting for {value}")
        elif action in ("down", "up"):
            press(value, int(action == "down"))
        elif action == "tap":
            names = value.split("+")
            for name in names:
                press(name, 1)
            for name in reversed(names):
                press(name, 0)
        elif action in ("click", "rclick", "mclick", "move"):
            x, y = (int(part) for part in value.split(","))
            width, height = (int(part) for part in os.environ["SCREEN_SIZE"].split("x"))
            wayland.send(pointer, 1, struct.pack("IIIII", now(), x, y, width, height))
            wayland.send(pointer, 4)
            wayland.sync()
            time.sleep(0.05)
            button = {"rclick": 0x111, "mclick": 0x112}.get(action, 0x110)
            for state in (1, 0) if action != "move" else ():
                wayland.send(pointer, 2, struct.pack("III", now(), button, state))
                wayland.send(pointer, 4)
                wayland.sync()
                time.sleep(0.02)
        elif action == "wheel":  # notches, down when positive
            for _ in range(abs(int(value))):
                step = 1 if int(value) > 0 else -1
                wayland.send(pointer, 5, struct.pack("I", 0))
                wayland.send(pointer, 7, struct.pack("IIii", now(), 0, step * 15 * 256, step))
                wayland.send(pointer, 4)
                wayland.sync()
                time.sleep(0.05)
        elif action == "drag":  # from and to: x,y,x,y
            x, y, to_x, to_y = (int(part) for part in value.split(","))
            width, height = (int(part) for part in os.environ["SCREEN_SIZE"].split("x"))
            for i, pressed in ((0, None), (0, 1), (1, None), (2, None), (3, None), (4, None), (4, 0)):
                at = (x + (to_x - x) * i // 4, y + (to_y - y) * i // 4)
                wayland.send(pointer, 1, struct.pack("IIIII", now(), *at, width, height))
                if pressed is not None:
                    wayland.send(pointer, 2, struct.pack("III", now(), 0x110, pressed))
                wayland.send(pointer, 4)
                wayland.sync()
                time.sleep(0.05)
        else:
            sys.exit(f"input: unknown step {step}")


main(sys.argv[1:])
