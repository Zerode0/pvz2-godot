"""Prepare PowerUp (金手指) sprites and packed DragonBones texture atlas from SourceAssets."""
from __future__ import annotations

import json
import shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance

ROOT = Path(__file__).resolve().parent.parent
ATLAS_JSON = ROOT / "reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_fingersPowerUp/atlas.json"
MINT_FX_ATLAS_JSON = ROOT / "reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_ParticleAnimate_MintFX/atlas.json"
EXPLOSION_ATLAS_TEX = ROOT / "reference/pam-resources/pvzge-actors-462f116/textures/e97f6be7509187067232d53e62d2c0884fc783a265434606641596f7eb4b836c.png"
PEA_MEGA_ATLAS_TEX = ROOT / "reference/research/pvzge_web-readonly/docs/assets/resources/native/74/74e13133-a9d5-410c-a555-3ddb8a88947c.png"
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

MINT_FX_SPRITES = {
    "base": "SourceAssets/pvz2/images/sprite_002854_images_1536_initial_empowermints_plant_mint_fx_mint_fx_110x110.png",
    "fog": "SourceAssets/pvz2/images/sprite_002855_images_1536_initial_empowermints_plant_mint_fx_mint_fx_25x13.png",
    "icon": "SourceAssets/pvz2/images/sprite_002857_images_1536_initial_empowermints_plant_mint_fx_mint_fx_37x34.png",
    "ray": "SourceAssets/pvz2/images/sprite_002858_images_1536_initial_empowermints_plant_mint_fx_mint_fx_85x148.png",
}

BOMBARDMINT_PORTRAIT = "SourceAssets/pvz2/images/sprite_049827_images_1536_full_UI_plantimages_Bombardmint.png"
POWERUP_BORDER = "SourceAssets/pvz2/images/sprite_047792_images_1536_initial_UI_powerups_powerup_border.png"

MINT_ICON_SPECS = [
    # (filename_stem, portrait_rel_path, center_rgb, edge_rgb)
    ("power_mint", "SourceAssets/pvz2/images/sprite_049827_images_1536_full_UI_plantimages_Bombardmint.png", (252, 172, 38), (194, 76, 16)),
    ("power_mint_ail", "SourceAssets/pvz2/images/sprite_049805_images_1536_full_UI_plantimages_ailmint.png", (184, 96, 252), (92, 32, 148)),
    ("power_mint_appease", "SourceAssets/pvz2/images/sprite_049808_images_1536_full_UI_plantimages_Appeasemint.png", (132, 232, 82), (48, 134, 34)),
    ("power_mint_arma", "SourceAssets/pvz2/images/sprite_049811_images_1536_full_UI_plantimages_Armamint.png", (152, 198, 72), (76, 108, 30)),
    ("power_mint_conceal", "SourceAssets/pvz2/images/sprite_049851_images_1536_full_UI_plantimages_Concealmint.png", (134, 108, 248), (44, 32, 118)),
    ("power_mint_contain", "SourceAssets/pvz2/images/sprite_049852_images_1536_full_UI_plantimages_Containmint.png", (98, 224, 214), (30, 122, 128)),
    ("power_mint_enchant", "SourceAssets/pvz2/images/sprite_049869_images_1536_full_UI_plantimages_Enchantmint.png", (252, 118, 212), (146, 36, 118)),
    ("power_mint_enforce", "SourceAssets/pvz2/images/sprite_049871_images_1536_full_UI_plantimages_Enforcemint.png", (252, 152, 74), (164, 68, 24)),
    ("power_mint_enlighten", "SourceAssets/pvz2/images/sprite_049872_images_1536_full_UI_plantimages_Enlightenmint.png", (255, 228, 86), (192, 134, 18)),
    ("power_mint_fila", "SourceAssets/pvz2/images/sprite_049876_images_1536_full_UI_plantimages_Filamint.png", (86, 222, 255), (26, 112, 188)),
    ("power_mint_pepper", "SourceAssets/pvz2/images/sprite_049941_images_1536_full_UI_plantimages_Peppermint.png", (255, 110, 62), (176, 34, 18)),
    ("power_mint_reinforce", "SourceAssets/pvz2/images/sprite_049960_images_1536_full_UI_plantimages_Reinforcemint.png", (196, 162, 108), (108, 76, 38)),
    ("power_mint_spear", "SourceAssets/pvz2/images/sprite_049982_images_1536_full_UI_plantimages_Spearmint.png", (96, 232, 156), (28, 132, 76)),
    ("power_mint_winter", "SourceAssets/pvz2/images/sprite_050022_images_1536_full_UI_plantimages_Wintermint.png", (134, 232, 255), (42, 132, 198)),
]


def _pack_atlas(atlas_path: Path, sprite_map: dict[str, str]) -> tuple[Path, tuple[int, int]]:
    atlas = json.loads(atlas_path.read_text(encoding="utf-8"))
    canvas = Image.new("RGBA", (int(atlas["width"]), int(atlas["height"])), (0, 0, 0, 0))
    for st in atlas["SubTexture"]:
        name = st["name"]
        src_path = ROOT / sprite_map[name]
        im = Image.open(src_path).convert("RGBA")
        fx = -int(st.get("frameX", 0))
        fy = -int(st.get("frameY", 0))
        w = int(st["width"])
        h = int(st["height"])
        cropped = im.crop((fx, fy, fx + w, fy + h))
        canvas.paste(cropped, (int(st["x"]), int(st["y"])))
    atlas_out = OUT_DIR / atlas["imagePath"]
    canvas.save(atlas_out)
    return atlas_out, canvas.size


def _build_mint_powerup_icon(portrait_rel: str, center_rgb: tuple[int, int, int], edge_rgb: tuple[int, int, int], down: bool) -> Image.Image:
    border = Image.open(ROOT / POWERUP_BORDER).convert("RGBA")
    portrait = Image.open(ROOT / portrait_rel).convert("RGBA")
    size = border.size
    w, h = size
    cx, cy = w * 0.5, h * 0.5
    inner_r = min(w, h) * 0.445

    badge = Image.new("RGBA", size, (0, 0, 0, 0))
    px = badge.load()
    cr, cg, cb = center_rgb
    er, eg, eb = edge_rgb
    for y in range(h):
        for x in range(w):
            dist = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if dist <= inner_r:
                t = dist / inner_r
                r = int(cr + (er - cr) * (t ** 1.3))
                g = int(cg + (eg - cg) * (t ** 1.25))
                b = int(cb + (eb - cb) * (t ** 1.2))
                if down:
                    r, g, b = int(r * 0.72), int(g * 0.72), int(b * 0.72)
                px[x, y] = (r, g, b, 255)

    gloss = Image.new("RGBA", size, (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gloss)
    gdraw.ellipse((int(w * 0.14), int(h * 0.08), int(w * 0.86), int(h * 0.62)), fill=(255, 248, 224, 45 if not down else 20))
    mask = Image.new("L", size, 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.ellipse((cx - inner_r, cy - inner_r, cx + inner_r, cy + inner_r), fill=255)
    badge = Image.composite(Image.alpha_composite(badge, gloss), Image.new("RGBA", size, (0, 0, 0, 0)), mask)

    target_w = int(w * 0.74)
    target_h = int(portrait.height * (target_w / portrait.width))
    scaled = portrait.resize((target_w, target_h), Image.Resampling.LANCZOS)
    if down:
        scaled = ImageEnhance.Brightness(scaled).enhance(0.82)
    icon_layer = Image.new("RGBA", size, (0, 0, 0, 0))
    offset_y = 3 if down else 0
    icon_layer.paste(scaled, ((w - target_w) // 2, (h - target_h) // 2 - 4 + offset_y), scaled)
    icon_layer = Image.composite(icon_layer, Image.new("RGBA", size, (0, 0, 0, 0)), mask)

    composed = Image.alpha_composite(badge, icon_layer)
    return Image.alpha_composite(composed, border)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    atlas_out, atlas_size = _pack_atlas(ATLAS_JSON, ATLAS_SPRITES)
    mint_fx_out, mint_fx_size = _pack_atlas(MINT_FX_ATLAS_JSON, MINT_FX_SPRITES)

    shutil.copy2(EXPLOSION_ATLAS_TEX, OUT_DIR / "mint_explosion_tex.png")
    shutil.copy2(PEA_MEGA_ATLAS_TEX, OUT_DIR / "pea_mega_tex.png")
    for stem, portrait_rel, center_rgb, edge_rgb in MINT_ICON_SPECS:
        _build_mint_powerup_icon(portrait_rel, center_rgb, edge_rgb, down=False).save(OUT_DIR / f"{stem}.png")
        _build_mint_powerup_icon(portrait_rel, center_rgb, edge_rgb, down=True).save(OUT_DIR / f"{stem}_down.png")

    for target_name, rel_src in STANDALONE_SPRITES.items():
        im = Image.open(ROOT / rel_src).convert("RGBA")
        im.save(OUT_DIR / target_name)

    lines = [
        "# PowerUp (金手指) 素材来源",
        "",
        "以下贴图由 `Tools/prepare_powerup_assets.py` 从 `SourceAssets/pvz2/images/`（1536 分辨率原图）与 DragonBones 图集打包/复制生成：",
        "",
        "## 骨骼图集 `fingersPowerUp_tex.png`",
        "- 图集配置：`reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_fingersPowerUp/atlas.json`",
        "- 骨架数据：`reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_fingersPowerUp/skeleton.json`",
        "",
    ]
    for k, v in ATLAS_SPRITES.items():
        lines.append(f"- `{k}` <- `{v}`")
    lines.extend([
        "",
        "## 薄荷光环图集 `ParticleAnimate_tex.png`",
        "- 图集配置：`reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_ParticleAnimate_MintFX/atlas.json`",
        "- 骨架数据：`reference/pam-resources/additional-animation-research-20261111/dragonbones/gardendless-plus-art/rigs_ParticleAnimate_MintFX/skeleton.json`",
        "",
    ])
    for k, v in MINT_FX_SPRITES.items():
        lines.append(f"- `{k}` <- `{v}`")
    lines.extend([
        "",
        "## 爆裂薄荷爆炸图集 `mint_explosion_tex.png`",
        f"- 贴图来源：`{EXPLOSION_ATLAS_TEX.relative_to(ROOT).as_posix()}`",
        "- 骨架数据：`reference/pam-resources/pvzge-actors-462f116/skeletons/c0be64d4-65a8-4732-8f07-a7dfc6aa1033.json`（`Explosion`）",
        "- 图集配置：`reference/pam-resources/pvzge-actors-462f116/atlases/f1a0a2e3-fda1-4121-9bc6-e9bddb2f30b9.json`",
        "",
        "## 平射薄荷巨型豌豆图集 `pea_mega_tex.png`",
        f"- 贴图来源：`{PEA_MEGA_ATLAS_TEX.relative_to(ROOT).as_posix()}`",
        "- 骨架数据：`reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export/skeletons/ff4ea709-95f2-4f10-a8f9-52e256f1795d.json`（`pea_g`、`par_g`、`pea2`）",
        "- 图集配置：`reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export/atlases/95ec2a8a-dace-42de-a76b-3d056c5adeee.json`",
        "",
        "## 14 种薄荷金手指图标",
    ])
    for stem, portrait_rel, _, _ in MINT_ICON_SPECS:
        lines.append(f"- `{stem}.png` / `{stem}_down.png` <- 由 `{POWERUP_BORDER}` 与 `{portrait_rel}` 合成")
    lines.extend([
        "",
        "## 界面图标与补充特效图",
    ])
    for k, v in STANDALONE_SPRITES.items():
        lines.append(f"- `{k}` <- `{v}`")
    (OUT_DIR / "SOURCE.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Prepared {atlas_out.name} ({atlas_size}), {mint_fx_out.name} ({mint_fx_size}), mint_explosion_tex.png, {len(MINT_ICON_SPECS)} mint icon pairs, and {len(STANDALONE_SPRITES)} standalone sprites.")


if __name__ == "__main__":
    main()
