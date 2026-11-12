"""Copy the sandbox's original PvZ2 UI subset and record its provenance."""
from pathlib import Path
import csv
import hashlib
import json
import shutil
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "GodotPamDemo/assets/ui/sandbox"
SELECTION = {
    "paper_panel.png": "IMAGE_UI_ALMANAC_ALMANAC_STAT_BACKGROUND",
    "paper_card.png": "IMAGE_UI_ALMANAC_ALMANAC_STAT_SEGMENT_FRAME_1",
    "plant_packet.png": "IMAGE_UI_PACKETS_READY",
    "zombie_packet.png": "IMAGE_UI_ALMANAC_PACKETS_ZOMBIES_READY",
    "button_green.png": "IMAGE_UI_GENERIC_GREENBUTTON",
    "button_green_down.png": "IMAGE_UI_GENERIC_GREENBUTTON_DOWN",
    "button_brown.png": "IMAGE_UI_GENERIC_BROWNBUTTON",
    "button_brown_down.png": "IMAGE_UI_GENERIC_BROWNBUTTON_DOWN",
    "arrow_left.png": "IMAGE_UI_GENERIC_ARROW_LEFT_GREEN",
    "arrow_right.png": "IMAGE_UI_GENERIC_ARROW_RIGHT_GREEN",
}


def main():
    catalog = ROOT / "SourceAssets/pvz2/images_by_category/image_catalog.csv"
    with catalog.open(encoding="utf-8-sig", newline="") as handle:
        rows = {row["resource_id"]: row for row in csv.DictReader(handle)
                if row["resolution"] == "1536" and row["type"] == "sprite"}
    OUTPUT.mkdir(parents=True, exist_ok=True)
    sources = {}
    for name, resource_id in SELECTION.items():
        row = rows[resource_id]
        original = ROOT / row["original_path"]
        target = OUTPUT / name
        preparation = "copy"
        if name.startswith("button_"):
            with Image.open(original) as image:
                image.resize((69, 40), Image.Resampling.LANCZOS).save(target)
            preparation = "resize 225x130 to 69x40 with Lanczos for compact nine-slice buttons"
        else:
            shutil.copyfile(original, target)
        sources[name] = {
            **row, "preparation": preparation,
            "source_sha256": hashlib.sha256(original.read_bytes()).hexdigest(),
            "sha256": hashlib.sha256(target.read_bytes()).hexdigest(),
        }
    (OUTPUT / "sources.json").write_text(
        json.dumps(sources, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Prepared {len(sources)} original UI sprites in {OUTPUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
