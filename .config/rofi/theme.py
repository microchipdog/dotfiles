from subprocess import CalledProcessError, run
from PIL import Image, ImageDraw


def update_accent(current):
    try:
        run(["matugen", "image", current, "--fallback-color", "#d79921"], check=True)
    except (OSError, CalledProcessError) as error:
        run(["dunstify", "Could not generate wallpaper colors", str(error)])
        return False

    commands = (
        ["xrdb", "-merge", current.with_name("accent.Xresources")],
        ["i3-msg", "-q", "reload"],
        ["dunstctl", "reload"],
    )

    for command in commands:
        try:
            run(command, check=True)
        except (OSError, CalledProcessError) as error:
            run(["dunstify", f"Could not run {command[0]}", str(error)])
    return True


def lock_image(current, use_accent=True):
    with Image.open(current) as wallpaper:
        image = Image.blend(wallpaper.convert("RGB"), Image.new("RGB", wallpaper.size, "#1d2021"), 0.6)
    accent = current.with_name("accent.Xresources")
    color = "#d8a657"

    if use_accent and accent.is_file() and accent.stat().st_size:
        color = accent.read_text().split()[-1]
    x, y = image.width // 2, image.height * 3 // 4

    draw = ImageDraw.Draw(image)
    draw.arc((x - 10, y - 22, x + 10, y + 2), 180, 360, fill=color, width=4)
    draw.rectangle((x - 10, y - 11, x - 7, y - 5), fill=color)
    draw.rectangle((x + 7, y - 11, x + 10, y - 5), fill=color)
    draw.rounded_rectangle((x - 16, y - 6, x + 16, y + 18), radius=3, fill=color)
    draw.ellipse((x - 3, y + 2, x + 3, y + 8), fill="#1d2021")
    draw.rectangle((x - 1, y + 6, x + 1, y + 12), fill="#1d2021")
    return image
