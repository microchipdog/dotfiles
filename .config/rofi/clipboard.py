import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gio, Gtk

from menu import choose


history = []
private_targets = {"x-kde-passwordManagerHint", "application/x-kde-passwordManagerHint",
                   "application/x-keepassxc", "application/x-secret"}


def remember(clipboard, text, data):
    if not text or len(text) > 65536 or not text.strip():
        return
    if text in history:
        history.remove(text)
    history.insert(0, text)
    del history[50:]


def changed(clipboard, event):
    ok, targets = clipboard.wait_for_targets()
    if not ok or any(t.name() in private_targets for t in targets):
        return
    clipboard.request_text(remember, None)


def startup(app):
    app.hold()
    Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).connect("owner-change", changed)


def command(app, request):
    if "--watch" in request.get_arguments():
        return 0
    if not history:
        choose("Clipboard", ["History is empty"], 420)
        return 0
    rows = [text[:300] for text in history]
    index = choose("Clipboard", [*rows, "Clear history..."], 760)
    if index == len(history):
        if choose("Clear history?", ["Cancel", "Clear"], 340) == 1:
            history.clear()
    elif index is not None:
        Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(history[index], -1)
    return 0


if __name__ == "__main__":
    app = Gio.Application(application_id="local.i3.Clipboard",
                          flags=Gio.ApplicationFlags.HANDLES_COMMAND_LINE)
    app.connect("startup", startup)
    app.connect("command-line", command)
    sys.exit(app.run(sys.argv))
