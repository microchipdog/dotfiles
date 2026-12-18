import ctypes
import json
import os
import select
import signal
import subprocess


class XkbState(ctypes.Structure):
    _fields_ = [
        ("group", ctypes.c_ubyte),
        ("locked_group", ctypes.c_ubyte),
        ("base_group", ctypes.c_ushort),
        ("latched_group", ctypes.c_ushort),
        ("modifiers", ctypes.c_ubyte * 9),
        ("pointer_buttons", ctypes.c_ushort),
    ]


def main():
    signal.signal(signal.SIGPIPE, signal.SIG_DFL)
    x11 = ctypes.CDLL("libX11.so.6")
    x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
    x11.XOpenDisplay.restype = ctypes.c_void_p
    x11.XkbGetState.argtypes = [
        ctypes.c_void_p, ctypes.c_uint, ctypes.POINTER(XkbState),
    ]
    display = x11.XOpenDisplay(None)
    state = XkbState()

    query = subprocess.run(["setxkbmap", "-query"], capture_output=True, text=True)
    layouts = next(
        (line.split()[1].split(",") for line in query.stdout.splitlines()
         if line.startswith("layout:")),
        [],
    )
    labels = ["en" if layout in {"us", "gb"} else layout for layout in layouts]

    pending = b""
    status = {}
    previous_label = None
    while True:
        updated = False
        if select.select([0], [], [], 0.25)[0]:
            chunk = os.read(0, 65536)
            if not chunk:
                return
            lines = (pending + chunk).split(b"\n")
            pending = lines.pop()
            for line in lines:
                line = line.lstrip(b", ")
                if line.startswith(b"[") and line.rstrip().endswith(b"]"):
                    status = {block["name"]: block["full_text"] for block in json.loads(line)}
                    updated = True

        if not status:
            continue
        label = "?"
        if display and x11.XkbGetState(display, 0x0100, ctypes.byref(state)) == 0:
            if state.group < len(labels):
                label = labels[state.group]
        if updated or label != previous_label:
            status["keyboard_layout"] = label
            print(json.dumps(status), flush=True)
            previous_label = label


if __name__ == "__main__":
    main()
