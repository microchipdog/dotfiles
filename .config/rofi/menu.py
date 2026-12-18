import json
import sys
from pathlib import Path
from subprocess import CalledProcessError, TimeoutExpired, check_output, run


def choose(prompt, labels, width=540):
    rows = [" ".join(label.replace("\0", "").split()) for label in labels]
    menu = run(["rofi", "-no-config", "-dmenu", "-no-custom", "-i", "-format", "i",
                "-theme", Path(__file__).with_suffix(".rasi"), "-p", prompt,
                "-theme-str", f"window {{ width: {width}px; }}"],
               input="\n".join(rows) + "\n", text=True, capture_output=True)
    if menu.returncode == 0 and menu.stdout.strip().isdigit():
        return int(menu.stdout)


def notifications():
    paused = check_output(["dunstctl", "is-paused"], text=True).strip() == "true"
    entries = json.loads(check_output(["dunstctl", "history"]))["data"][0]
    rows = ["Resume notifications" if paused else "Do not disturb"]
    for item in entries:
        rows.append(f"{item['appname']['data']}  ·  {item['summary']['data']}  {item['body']['data']}")
    if entries:
        rows.append("Clear history...")
    index = choose(f"Inbox ({len(entries)})", rows, 760)
    if index is None:
        return
    if index == 0:
        run(["dunstctl", "set-paused", "toggle"], check=True)
    elif index <= len(entries):
        run(["dunstctl", "history-pop", str(entries[index - 1]["id"]["data"])], check=True)
    elif choose("Clear notifications?", ["Cancel", "Clear"], 400) == 1:
        run(["dunstctl", "history-clear"], check=True)


def power():
    actions = {
        "Lock": ["loginctl", "lock-session"],
        "Suspend": ["systemctl", "suspend"],
        "Logout": ["i3-msg", "exit"],
        "Reboot": ["systemctl", "reboot"],
        "Shutdown": ["systemctl", "poweroff"],
    }
    index = choose("Power", actions, 320)
    if index is None:
        return
    action = list(actions)[index]
    if action in ("Logout", "Reboot", "Shutdown"):
        if choose(action + "?", ["Cancel", action], 320) != 1:
            return
    run(actions[action], check=True)


def audio():
    labels = []
    devices = []
    for kind, title in [("sink", "Output"), ("source", "Input")]:
        default = check_output(["pactl", "get-default-" + kind], text=True).strip()
        for device in json.loads(check_output(["pactl", "-f", "json", "list", kind + "s"])):
            name = device["name"]
            if name.endswith(".monitor"):
                continue
            mark = "*" if name == default else "-"
            labels.append(f"{title} {mark} {device['description']}")
            devices.append((kind, name))
    labels.append("Mixer...")
    index = choose("Audio", labels, 800)
    if index is None:
        return
    if index == len(devices):
        run(["pavucontrol"], check=True)
        return
    kind, name = devices[index]
    run(["pactl", "set-default-" + kind, name], check=True)


def bluetooth():
    def query(*args):
        return check_output(["bluetoothctl", *args], text=True, timeout=5)

    powered = "Powered: yes" in query("show")
    actions = {}
    if powered:
        connected = query("devices", "Connected")
        for line in query("devices", "Paired").splitlines():
            if not line.startswith("Device "):
                continue
            _, address, name = line.split(" ", 2)
            command = "disconnect" if address in connected else "connect"
            label = f"{command.title()}  {name}"
            if label in actions:
                label += f" ({address})"
            actions[label] = [command, address]
    actions["Turn off" if powered else "Turn on"] = ["power", "off" if powered else "on"]
    index = choose("Bluetooth", [*actions, "Pair / manage devices..."])
    if index is None:
        return
    if index == len(actions):
        run(["blueman-manager"], check=True)
        return
    command = list(actions.values())[index]
    run(["bluetoothctl", *command], check=True, timeout=30)


if __name__ == "__main__":
    try:
        {"power": power, "audio": audio, "bluetooth": bluetooth,
         "notifications": notifications}[sys.argv[1]]()
    except (CalledProcessError, TimeoutExpired, OSError) as error:
        run(["dunstify", sys.argv[1].title(), str(error)])
