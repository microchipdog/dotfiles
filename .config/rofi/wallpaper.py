import sys
from pathlib import Path
from subprocess import run
from tempfile import NamedTemporaryFile

from PIL import Image, ImageOps, PngImagePlugin

from gallery import gallery, tab_style, title
from theme import lock_image, update_accent

home = Path.home()
locations = (home / "Pictures/wallpapers", home / "Pictures/wallpaper",
             Path(__file__).resolve().parents[2] / "wallpapers")
folder = next((path for path in locations if path.is_dir()), locations[0])
current = home / ".local/state/i3/wallpaper.png"
cache = home / ".cache/rofi/wallpaper"
previews = cache / "previews"
art_locations = (home / "Pictures/art", Path(__file__).resolve().parents[2] / "art",
                 Path(__file__).resolve().parent / "art")
art = next((path for path in art_locations if path.is_dir()), art_locations[0])
choices = current.parent / "rofi-art"
extensions = {".png", ".jpg", ".jpeg", ".webp"}


def frame(path, size):
    with Image.open(path) as image:
        image.draft("RGB", size)
        return ImageOps.fit(ImageOps.exif_transpose(image).convert("RGB"), size)


def wallpaper():
    try:
        with Image.open(current) as image:
            source = Path(image.info.get("source", ""))
            if not source.is_absolute() and ".." not in source.parts and source.name:
                return folder / source
    except OSError:
        pass

    return folder / "f/level-zero.png"


def portrait(source):
    return frame(source, (680, 720))


def save_png(image, target, info=None):
    target.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=target.parent, suffix=".png", delete=False) as tmp:
        path = Path(tmp.name)
    try:
        image.save(path, format="PNG", pnginfo=info, compress_level=1)
        if target == current:
            run(["feh", "--no-fehbg", "--bg-fill", path], check=True)
        path.replace(target)
    finally:
        path.unlink(missing_ok=True)


def update_art(path):
    link = choices / path.relative_to(folder)
    for source in (link, current):
        try:
            image = portrait(source)
        except OSError:
            continue
        save_png(image, current.with_name("rofi.png"))
        return


def refresh(path):
    update_art(path)
    success = update_accent(current)
    save_png(lock_image(current, success), current.with_name("lock.png"))


def apply(path):
    from Xlib import display

    screen = display.Display().screen()
    image = frame(path, (screen.width_in_pixels, screen.height_in_pixels))
    info = PngImagePlugin.PngInfo()
    info.add_text("source", str(path.relative_to(folder)))
    save_png(image, current, info)
    refresh(path)


def choose_art():
    path = wallpaper()
    link = choices / path.relative_to(folder)
    thumbs = cache / "art"
    thumbs.mkdir(parents=True, exist_ok=True)
    auto = thumbs / "auto.png"
    try:
        image = portrait(current if current.is_file() else path)
    except OSError:
        run(["dunstify", "Choose a wallpaper first", "Ctrl+Super+W"])
        return
    image.save(auto)
    rows = [f"Auto\0icon\x1f{auto}"]
    paths = []
    for source in sorted(art.glob("*")):
        if source.suffix.lower() not in extensions or not source.is_file():
            continue
        thumb = thumbs / (source.name + ".jpg")
        try:
            if not thumb.exists() or thumb.stat().st_mtime_ns < source.stat().st_mtime_ns:
                portrait(source).resize((204, 216)).save(thumb, quality=92)
        except OSError:
            continue
        paths.append(source)
        rows.append(f"{title(source.stem)}\0icon\x1f{thumb}")
    selected = link.readlink() if link.is_symlink() else None
    row = paths.index(selected) + 1 if selected in paths else 0
    action, index = gallery(rows, row, """
        window { width: 934px; }
        entry { placeholder: "Rofi artwork..."; }
        listview { columns: 4; }
        element-icon { size: 216px; }
        @media (max-width: 960px) {
            window { width: 724px; }
            listview { columns: 3; }
        }
    """)
    if action != 0 or index is None or wallpaper() != path:
        return
    link.parent.mkdir(parents=True, exist_ok=True)
    if index:
        tmp = link.with_suffix(".tmp")
        tmp.unlink(missing_ok=True)
        tmp.symlink_to(paths[index - 1])
        tmp.replace(link)
    else:
        link.unlink(missing_ok=True)

    update_art(path)


def collections():
    directories = sorted((p for p in folder.glob("*") if not p.name.startswith(".") and p.is_dir()),
                         key=lambda p: p.name.casefold())
    groups = {}
    for directory in [folder, *directories]:
        files = [p for p in directory.glob("*") if not p.name.startswith(".")
                 and p.suffix.lower() in extensions and p.is_file()]
        if files:
            files.sort(key=lambda p: p.name.casefold())
            if directory == folder:
                files.sort(key=lambda p: p.stat().st_ctime_ns, reverse=True)
            groups[directory] = files
    return groups


def preview_path(path):
    return previews / (str(path.relative_to(folder)) + ".png")


def collection(files):
    paths, rows = [], []
    for path in files:
        thumb = preview_path(path)
        try:
            if not thumb.exists() or thumb.stat().st_mtime_ns < path.stat().st_ctime_ns:
                thumb.parent.mkdir(parents=True, exist_ok=True)
                with Image.open(path) as image:
                    preview = ImageOps.fit(ImageOps.exif_transpose(image).convert("RGB"),
                                           (288, 162), method=Image.Resampling.LANCZOS)
                    preview.save(thumb)
        except OSError:
            continue
        rows.append(f"{title(path.stem)}\0icon\x1f{thumb}")
        paths.append(path)

    return paths, rows


def choose():
    groups = collections()
    expected = {preview_path(path) for group in groups.values() for path in group}
    for thumb in previews.rglob("*.png"):
        if thumb not in expected and thumb.is_file():
            thumb.unlink(missing_ok=True)
    if not groups:
        run(["dunstify", "No wallpapers", str(folder)])
        return
    selected = wallpaper()
    active = selected.parent if selected.parent in groups else next(iter(groups))
    positions = {active: selected}
    keys = ("-kb-element-next", "", "-kb-element-prev", "", "-kb-custom-1", "Tab",
            "-kb-custom-2", "ISO_Left_Tab")
    while groups:
        tabs = list(groups)
        paths, rows = collection(groups[active])
        if not paths:
            del groups[active]
            active = next(iter(groups), None)
            continue
        selected = positions.get(active)
        row = paths.index(selected) if selected in paths else 0
        style, visible = tab_style(tabs, active, folder)
        if len(paths) <= 2:
            style += """
                window { width: 646px; }
                listview { columns: 2; lines: 1; }
                @media (max-height: 900px) { listview { lines: 1; } }
            """
        action, index = gallery(rows, row, style, keys)
        if index is not None:
            positions[active] = paths[index]
        if action in (10, 11):
            step = 1 if action == 10 else -1
            active = tabs[(tabs.index(active) + step) % len(tabs)]
        elif 12 <= action < 12 + len(visible):
            active = visible[action - 12]
        elif action == 0 and index is not None:
            apply(paths[index])
            return
        else:
            return
    run(["dunstify", "No readable wallpapers", str(folder)])



def restore():
    if current.is_file():
        result = run(["feh", "--no-fehbg", "--bg-fill", current])
        if result.returncode == 0:
            refresh(wallpaper())
            return

    path = wallpaper()
    if path.is_file():
        apply(path)
    elif groups := collections():
        apply(next(iter(groups.values()))[0])


if __name__ == "__main__":
    if "--art" in sys.argv:
        choose_art()
    elif "--restore" in sys.argv:
        restore()
    else:
        choose()
