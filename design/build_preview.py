import base64
from io import BytesIO
import json
from pathlib import Path

from PIL import Image

import render_boards as art


ROOT = Path(__file__).resolve().parent


def data_url(image_type, data):
    return f"data:image/{image_type};base64,{base64.b64encode(data).decode('ascii')}"


def preview_art():
    yield "home", art.home_screen()
    for mode in ("photo", "ready", "recording"):
        yield mode, art.capture_screen(mode, show_timer=False)
        yield f"{mode}-front", art.capture_screen(mode, "duck", show_timer=False)

    for source, mode in (("home", None), ("photo", "photo"), ("video", "video")):
        for empty in (False, True):
            image = art.gallery_screen(empty=empty, capture_mode=mode)
            if not empty:
                image.paste("#FAF4FE", (0, art.px(96), image.width, image.height))
            yield f"gallery-{source}-{'empty' if empty else 'grid'}", image

    for kind in ("rabbit", "kite", "duck", "sun", "flower", "house"):
        yield f"scene-{kind}", art.scene(kind)


def calculator_key_assets():
    return {
        "key-7": "7", "key-8": "8", "key-9": "9", "key-divide": "÷",
        "key-4": "4", "key-5": "5", "key-6": "6", "key-multiply": "×",
        "key-1": "1", "key-2": "2", "key-3": "3", "key-minus": "−",
        "key-clear": "清空", "key-0": "0", "key-equals": "=", "key-plus": "+",
    }


def build():
    assets = ROOT / "assets"
    assets.mkdir(exist_ok=True)
    icons = {name: art.icon(name) for name in ("photo", "video", "album", "home", "flip", "trash", "back", "play", "calculator")}
    icons["rabbit"] = art.rabbit()
    artwork = {}
    for name, image in icons.items():
        retina = assets / f"{name}@2x.png"
        image.save(retina, optimize=True)
        image.resize((image.width // 2, image.height // 2), Image.Resampling.LANCZOS).save(
            assets / f"{name}.png", optimize=True
        )
        if name in ("photo", "album", "home", "trash", "back", "play", "calculator", "rabbit"):
            artwork[f"icon-{name}"] = data_url("png", retina.read_bytes())

    app_icon = art.Canvas(180, 180, "#E9DDFA")
    app_icon.paste(art.rabbit(), 9, 9, 162, 162)
    for name, size in (("AppIcon60x60@2x.png", 120), ("AppIcon60x60@3x.png", 180),
                       ("AppIcon76x76.png", 76), ("AppIcon76x76@2x.png", 152),
                       ("AppIcon83.5x83.5@2x.png", 167)):
        app_icon.image.convert("RGB").resize((size, size), Image.Resampling.LANCZOS).save(
            ROOT.parent / "Resources" / name, optimize=True
        )

    for name, label in calculator_key_assets().items():
        size = 25 if name not in ("key-clear", "key-equals") else 19
        color = art.WHITE if name == "key-equals" else art.INK
        image = art.label_image(label, size, color)
        retina = assets / f"{name}@2x.png"
        image.save(retina, optimize=True)
        image.resize((image.width // 2, image.height // 2), Image.Resampling.LANCZOS).save(
            assets / f"{name}.png", optimize=True
        )

    for name, image in preview_art():
        with BytesIO() as buffer:
            image.convert("RGB").save(buffer, format="WEBP", lossless=True)
            artwork[name] = data_url("webp", buffer.getvalue())

    source = ROOT / "prototype"
    html = (source / "index.template.html").read_text(encoding="utf-8")
    for placeholder, content in {
        "FAVICON": artwork["icon-rabbit"],
        "STYLES": (source / "style.css").read_text(encoding="utf-8"),
        "ART": json.dumps(artwork, separators=(",", ":")),
        "SCRIPT": (source / "prototype.js").read_text(encoding="utf-8"),
    }.items():
        html = html.replace(f"@@{placeholder}@@", content)

    output = ROOT.parent / "docs" / "index.html"
    output.parent.mkdir(exist_ok=True)
    output.write_text(html, encoding="utf-8", newline="\n")
    print(output)


if __name__ == "__main__":
    build()
