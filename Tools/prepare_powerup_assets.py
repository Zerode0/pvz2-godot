"""Prepare PowerUp (金手指) sprites and packed DragonBones texture atlas from SourceAssets."""
from __future__ import annotations

import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ATLAS_JSON = ROOT / "reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_fingersPowerUp/atlas.json"
OUT_DIR = ROOT / "GodotPamDemo/assets/powerups"

ATLAS_SPRITES = {
    "power_fire/power_fire_tile": "SourceAssets/pvz2/images/sprite_004398_images_1536_initial_effects_power_up_fire_impact_power_up_fire_impact_90x94.png",
    "power_fire/power_fire_finger1": "SourceAssets/pvz2/images/sprite_004402_images_1536_initial_effects_power_up_fire_power_up_fire_93x93.png",
    "power_fire/power_fire_finger2": "SourceAssets/pvz2/images/sprite_004403_images_1536_initial_effects_power_up_fire_power_up_fire_93x93_2.png",
    "power_fire/power_fire_finger3": "SourceAssets/pvz2/images/sprite_004404_images_1536_initial_effects_power_up_fire_power_up_fire_93x93_3.png",
    "power_fire/power_fire_finger_par1": "SourceAssets/pvz2/images/sprite_004400_images_1536_initial_effects_power_up_fire_power_up_fire_38x55.png",
    "power_fire/power_fire_finger_par2": "SourceAssets/pvz2/images/sprite_004401_images_1536_initial_effects_power_up_fire_power_up_fire_40x49.png",
    "power_fire/power_fire_finger_par1Light": "SourceAssets/pvz2/images/sprite_004405_images_1536_initial_effects_power_up_fire_power_up_fire_96x111.png",
    "power_fire/power_fire_finger_parLight2": "SourceAssets/pvz2/images/sprite_004399_images_1536_initial_effects_power_up_fire_power_up_fire_114x125.png",
    "power_zap/power_zap_finger": "SourceAssets/pvz2/images/sprite_004375_images_1536_initial_effects_power_up_lightning_power_up_lightning_181x181.png",
    "power_zap/power_zap_fingerLight": "SourceAssets/pvz2/images/sprite_004377_images_1536_initial_effects_power_up_lightning_power_up_lightning_93x93.png",
    "power_zap/power_zap_fingerArc": "SourceAssets/pvz2/images/sprite_004370_images_1536_initial_effects_power_up_lightning_power_up_lightning_132x54.png",
    "power_zap/power_zap_point1": "SourceAssets/pvz2/images/sprite_004371_images_1536_initial_effects_power_up_lightning_power_up_lightning_159x65.png",
    "power_zap/power_zap_point2": "SourceAssets/pvz2/images/sprite_004372_images_1536_initial_effects_power_up_lightning_power_up_lightning_161x62.png",
    "power_zap/power_zap_point3": "SourceAssets/pvz2/images/sprite_004373_images_1536_initial_effects_power_up_lightning_power_up_lightning_164x65.png",
    "power_zap/power_zap_point4": "SourceAssets/pvz2/images/sprite_004374_images_1536_initial_effects_power_up_lightning_power_up_lightning_168x56.png",
    "toss": "SourceAssets/pvz2/images/sprite_004378_images_1536_initial_effects_power_up_zombie_flick_power_up_zombie_flick_232x62.png",
}

STANDALONE_SPRITES = {
    "power_shock.png": "SourceAssets/pvz2/images/sprite_047780_images_1536_initial_UI_powerups_power_shock.png",
    "power_shock_down.png": "SourceAssets/pvz2/images/sprite_047781_images_1536_initial_UI_powerups_power_shock_down.png",
    "power_sweep.png": "SourceAssets/pvz2/images/sprite_047782_images_1536_initial_UI_powerups_power_sweep.png",
    "power_sweep_down.png": "SourceAssets/pvz2/images/sprite_047783_images_1536_initial_UI_powerups_power_sweep_down.png",
    "power_flamethrower.png": "SourceAssets/pvz2/images/sprite_047776_images_1536_initial_UI_powerups_power_flamethrower.png",
    "power_flamethrower_down.png": "SourceAssets/pvz2/images/sprite_047777_images_1536_initial_UI_powerups_power_flamethrower_down.png",
    "power_ice.png": "SourceAssets/pvz2/images/sprite_047778_images_1536_initial_UI_powerups_power_ice.png",
    "power_ice_down.png": "SourceAssets/pvz2/images/sprite_047779_images_1536_initial_UI_powerups_power_ice_down.png",
    "powerup_border.png": "SourceAssets/pvz2/images/sprite_047792_images_1536_initial_UI_powerups_powerup_border.png",
    "powerup_snowball_1.png": "SourceAssets/pvz2/images/sprite_004380_images_1536_initial_effects_Power_Up_Ice_Projectile1.png",
    "powerup_snowball_2.png": "SourceAssets/pvz2/images/sprite_004381_images_1536_initial_effects_Power_Up_Ice_Projectile2.png",
    "powerup_snowball_3.png": "SourceAssets/pvz2/images/sprite_004382_images_1536_initial_effects_Power_Up_Ice_Projectile3.png",
    "snow_splat_arc.png": "SourceAssets/pvz2/images/sprite_004341_images_1536_initial_effects_T_splat_snow_pea_T_splat_snow_pea_154x147.png",
    "snow_splat_glow.png": "SourceAssets/pvz2/images/sprite_004356_images_1536_initial_effects_T_splat_snow_pea_T_splat_snow_pea_98x98.png",
    "fire_ground_strip.png": "SourceAssets/pvz2/images/sprite_004391_images_1536_initial_effects_power_up_fire_impact_power_up_fire_impact_302x89.png",
    "zombie_shock_bone.png": "SourceAssets/pvz2/images/sprite_004264_images_1536_initial_effects_zombie_shock_zombie_shock_bone.png",
    "zombie_shock_glow.png": "SourceAssets/pvz2/images/sprite_004265_images_1536_initial_effects_zombie_shock_zombie_shock_glow.png",
}


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    atlas = json.loads(ATLAS_JSON.read_text(encoding="utf-8"))
    canvas = Image.new("RGBA", (int(atlas["width"]), int(atlas["height"])), (0, 0, 0, 0))
    for st in atlas["SubTexture"]:
        name = st["name"]
        src_path = ROOT / ATLAS_SPRITES[name]
        im = Image.open(src_path).convert("RGBA")
        fx = -int(st.get("frameX", 0))
        fy = -int(st.get("frameY", 0))
        w = int(st["width"])
        h = int(st["height"])
        cropped = im.crop((fx, fy, fx + w, fy + h))
        canvas.paste(cropped, (int(st["x"]), int(st["y"])))
    atlas_out = OUT_DIR / atlas["imagePath"]
    canvas.save(atlas_out)

    for target_name, rel_src in STANDALONE_SPRITES.items():
        im = Image.open(ROOT / rel_src).convert("RGBA")
        im.save(OUT_DIR / target_name)

    lines = [
        "# PowerUp (金手指) 素材来源",
        "",
        "以下贴图由 `Tools/prepare_powerup_assets.py` 从 `SourceAssets/pvz2/images/`（1536 分辨率原图）与 `rigs_fingersPowerUp/atlas.json` 打包/复制生成：",
        "",
        "## 骨骼图集 `fingersPowerUp_tex.png`",
        "- 图集配置：`reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_fingersPowerUp/atlas.json`",
        "- 骨架数据：`reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_fingersPowerUp/skeleton.json`",
        "",
    ]
    for k, v in ATLAS_SPRITES.items():
        lines.append(f"- `{k}` <- `{v}`")
    lines.append("")
    lines.append("## 界面图标与补充特效图")
    for k, v in STANDALONE_SPRITES.items():
        lines.append(f"- `{k}` <- `{v}`")
    (OUT_DIR / "SOURCE.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Prepared {atlas_out.name} ({canvas.size}) and {len(STANDALONE_SPRITES)} standalone sprites.")


if __name__ == "__main__":
    main()
