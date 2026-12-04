"""Prepare the existing native PAM library with the upstream WASM converter.

Run from any directory. Afterwards import Godot resources and run
res://scripts/development/bake_pam_library_icons.gd to fit actors and bake icons.
"""
import json
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "GodotPamDemo"
CONVERTER = ROOT / ".agents/skills/pvz2-pam-convert/scripts/convert_pam.mjs"
WORKER = ROOT / "reference/pam-tooling/web/assets/assets/worker/pkg"

EXISTING = {"SUNFLOWER": "sunflower", "PEASHOOTER": "peashooter",
            "WALLNUT": "wallnut", "ZOMBIE_SNOWPEA": "snowpea_test"}
# Identity follows actual image resources and clips, rather than source filenames.
NAMES = {
    "ZOMBIE_ICEAGE_WEASELHOARDER": ("pam_iceage_weasel", "冰鼬（PAM）", "zombies", "walk"),
    "SPORESHROOM_PROJECTILE": ("pam_sporeshroom", "孢子菇（PAM）", "plants", "idle"),
    "CHOMPER": ("pam_chomper", "大嘴花（PAM）", "plants", "idle"),
    "CRAZYDAVE": ("pam_crazydave", "疯狂戴夫（PAM）", "auxiliary", "anim_idle"),
    "VASE_BROWN": ("pam_vase_brown", "棕色花瓶（PAM）", "auxiliary", "idle"),
    "ALOE": ("pam_aloe", "芦荟（PAM）", "plants", "idle"),
    "NIGHTSHADE": ("pam_nightshade", "暗影茄子（PAM）", "plants", "idle"),
}


def resource(path):
    return "res://" + path.relative_to(PROJECT).as_posix()


def main():
    records = json.loads((ROOT / "reference/pam-resources/native-pam-textures.json").read_text(encoding="utf-8"))
    original = json.loads((PROJECT / "data/actors.json").read_text(encoding="utf-8"))
    catalog = {"schema_version": 1, "plants": {}, "zombies": {}, "auxiliary": {}, "sources": [], "unavailable": []}
    # The misleading ALOE_HEAL_EFFECT source decodes to the exact same PAM and
    # compiled timeline as aloe.pam. Both source hashes map to one runtime asset.
    records.sort(key=lambda item: Path(item["pam_path"]).stem.upper() == "ALOE_HEAL_EFFECT")
    for record in records:
        source = ROOT / record["pam_path"]
        stem = source.stem.upper()
        if record["status"] != "complete":
            catalog["unavailable"].append({"source": record["pam_path"], "reason": record["reason"],
                                           "missing_images": record.get("missing_images", [])})
            continue
        if stem == "ALOE_HEAL_EFFECT":
            kind, group = "pam_aloe", "plants"
            definition = catalog[group][kind]
        elif stem in EXISTING:
            kind = EXISTING[stem]
            group = "plants" if kind in original["plants"] else "zombies"
            definition = original[group][kind]
        else:
            kind, title, group, default_clip = NAMES[stem]
            output = PROJECT / "assets/pam_library" / kind
            images = output / "images"
            images.mkdir(parents=True, exist_ok=True)
            source_images = ROOT / record["image_directory"]
            subprocess.run(["node", str(CONVERTER), "--worker-dir", str(WORKER), "--input", str(source),
                            "--output-dir", str(output), "--png-dir", str(source_images), "--require-images"],
                           cwd=ROOT, check=True)
            pam_json = output / (source.stem + ".pam.json")
            pam = json.loads(pam_json.read_text(encoding="utf-8"))
            available = {p.stem.casefold(): p for p in source_images.glob("*.png")}
            for image in pam["image"]:
                aliases = [v.replace("\\", "/").split("/")[-1] for v in image["name"].split("|")]
                matched = next((available[v.casefold()] for v in aliases if v.casefold() in available), None)
                if matched is None:
                    raise RuntimeError("Missing image: " + image["name"])
                shutil.copyfile(matched, images / (aliases[0] + ".png"))
            animation = PROJECT / "data/animations" / (kind + ".tres")
            animation.write_text(
                '[gd_resource type="Resource" script_class="PamAnimationAsset" load_steps=2 format=3]\n\n'
                '[ext_resource type="Script" path="res://scripts/pam_animation_asset.gd" id="1"]\n\n'
                '[resource]\nscript = ExtResource("1")\n'
                f'pam_path = "{resource(pam_json)}"\n'
                f'compiled_path = "{resource(output / (source.stem + ".compiled.json"))}"\n'
                f'texture_directory = "{resource(images)}"\n'
                f'default_clip = "{default_clip}"\n'
                'hidden_sprite_prefixes = PackedStringArray("custom_", "_custom")\n'
                'hidden_sprite_names = PackedStringArray("butter", "ground_swatch", "ground_swatch_plane")\n', encoding="utf-8")
            definition = {"title": title, "animation": resource(animation), "display_scale": 0.7,
                          "health": 300 if group == "zombies" else 150, "height": 100, "idle_clip": default_clip,
                          "animation_test": True, "animation_format": "pam", "source_name": source.name}
            if group == "plants":
                definition.update(cost=0, recharge=0.1, behavior="display")
            elif group == "zombies":
                definition.update(speed=20.0, bite_damage=30, bite_interval=0.8,
                                  walk_clip="walk", bite_clip="eat_loop", death_clip="weasel_die")
            definition["icon"] = f"res://assets/pam_library/icons/{kind}.png"
            catalog[group][kind] = definition
        catalog["sources"].append({"id": kind, "group": group, "source": record["pam_path"],
                                   "sha256": record["sha256"], "animation": definition["animation"],
                                   "existing": stem in EXISTING or stem == "ALOE_HEAL_EFFECT"})
    (PROJECT / "data/pam_library.json").write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Prepared {len(catalog['sources'])} PAM animations; unavailable: {len(catalog['unavailable'])}")


if __name__ == "__main__":
    main()
