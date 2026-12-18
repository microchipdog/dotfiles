import json
from pathlib import Path
from subprocess import run

theme = Path(__file__).with_name("wallpaper.rasi")

def gallery(rows, row, style="", keys=()):
    menu = run(["rofi", "-no-config", "-dmenu", "-i", "-no-custom", "-show-icons",
                "-theme", str(theme), "-format", "i", "-selected-row", str(row),
                "-kb-move-char-back", "Control+b", "-kb-move-char-forward", "Control+f",
                "-kb-row-left", "Left", "-kb-row-right", "Right", "-theme-str", style, *keys],
               input="\n".join(rows) + "\n", text=True, stdout=-1)
    index = int(menu.stdout) if menu.stdout.strip().isdigit() else None
    return menu.returncode, index


def title(name):
    return " ".join(name.replace("-", " ").replace("_", " ").split()).title() or name


def tab_style(tabs, active, folder):
    start = max(0, min(tabs.index(active) - 1, len(tabs) - 4))
    visible = tabs[start:start + 4]
    labels = {folder: "Photodump"}
    for directory in visible:
        if directory not in labels:
            labels[directory] = directory.name if len(directory.name) == 1 else title(directory.name)
    remaining = 46
    for count, directory in enumerate(sorted(visible, key=lambda d: len(labels[d]))):
        limit = remaining // (len(visible) - count)
        if len(labels[directory]) > limit:
            labels[directory] = labels[directory][:limit - 1] + "…"
        remaining -= len(labels[directory])
    widgets, rules = [], []
    for i, directory in enumerate(visible):
        label = labels[directory]
        widget = f"button-tab{i}"
        widgets.append(widget)
        action = f'action: "kb-custom-{3+i}"; cursor: pointer;'
        color = "text-color: #fabd2f;" if directory == active else ""
        rules.append(f"{widget} {{ content: {json.dumps(label, ensure_ascii=False)};\n"
                     f"expand: false; {action} {color} }}")
    style = """
            /* Rofi loads square icons. Reclaim 126px below each 288x162 preview. */
            element-icon { size: 288px; vertical-align: 0.0; }
            element { spacing: -120px; }
            inputbar { children: [ entry, TABS ]; spacing: 16px; }
        """.replace("TABS", ", ".join(widgets))
    return style + "\n".join(rules), visible
