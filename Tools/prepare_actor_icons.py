"""Render card icons from officially evaluated actor parts, using Pillow affine transforms.

Run after compile_actor_library.mjs. Runtime actors keep their independent animated parts.
"""
import hashlib
import json
import shutil
from functools import lru_cache
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "GodotPamDemo"
OUTPUT = PROJECT / "assets/actor_library"


def resource_path(resource):
    return PROJECT / resource.removeprefix("res://")


@lru_cache(maxsize=48)
def texture(resource):
    return Image.open(resource_path(resource)).convert("RGBA")


def render(entry):
    width, height = 192, 192
    canvas = Image.new("RGBA", (width, height))
    left, top, extent_x, extent_y = entry["bounds"]
    scale = min((width - 12) / max(1, extent_x), (height - 12) / max(1, extent_y))
    offset = ((width - extent_x * scale) / 2 - left * scale,
              (height - extent_y * scale) / 2 - top * scale)
    for part in entry["parts"]:
        if part["color"][3] < 0.001:
            continue
        x, y, w, h = part["region"]
        crop = texture(part["texture"]).crop((x, y, x + w, y + h))
        if part["rotated"]:
            crop = crop.transpose(Image.Transpose.ROTATE_90)
        color = part["color"]
        if color != [1, 1, 1, 1]:
            channels = crop.split()
            crop = Image.merge("RGBA", tuple(channel.point(lambda v, factor=factor: round(v * factor))
                                             for channel, factor in zip(channels, color)))
        a, b, c, d, x, y = part["transform"]
        a, b, c, d = a * scale, b * scale, c * scale, d * scale
        x, y = x * scale + offset[0], y * scale + offset[1]
        determinant = a * d - b * c
        if abs(determinant) < 1e-10:
            continue
        inverse = (d / determinant, -c / determinant, (c * y - d * x) / determinant,
                   -b / determinant, a / determinant, (b * x - a * y) / determinant)
        canvas.alpha_composite(crop.transform(canvas.size, Image.Transform.AFFINE, inverse, Image.Resampling.BICUBIC))
    return canvas


def main():
    previews = json.loads((OUTPUT / "previews.json").read_text(encoding="utf-8"))
    rendered = {}
    empty = []
    for index, (actor_id, entry) in enumerate(previews.items(), 1):
        target = resource_path(entry["icon"])
        key = hashlib.sha256(json.dumps({"bounds": entry["bounds"], "parts": entry["parts"]}, sort_keys=True).encode()).hexdigest()
        if key in rendered:
            shutil.copyfile(rendered[key], target)
        else:
            canvas = render(entry)
            if not canvas.getbbox():
                empty.append(actor_id)
            canvas.save(target, optimize=True)
            rendered[key] = target
        if index % 100 == 0:
            print(f"Rendered {index}/{len(previews)} actor icons", flush=True)
    print(json.dumps({"icons": len(previews), "unique_renders": len(rendered), "empty": empty}, ensure_ascii=False))
    if empty:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
