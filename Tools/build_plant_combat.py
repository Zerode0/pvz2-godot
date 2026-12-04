#!/usr/bin/env python3
"""Generate reusable plant combat, projectile, status, and VFX definitions into GodotPamDemo/data/actor_combat.json.

Preserves the existing `zombies` section of `GodotPamDemo/data/actor_combat.json` and populates `plants`
using verified DragonBones clips/events from compiled rigs, official `assets/plant_vfx/manifest.json` VFX,
and PVZGE `PlantProps` / `PlantFeatures` stats where available.

Run: python -X utf8 Tools/build_plant_combat.py
"""
import gzip
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = ROOT / "GodotPamDemo"
ACTOR_LIBRARY_PATH = GODOT / "data/actor_library.json"
PAM_LIBRARY_PATH = GODOT / "data/pam_library.json"
COMBAT_CATALOG_PATH = GODOT / "data/actor_combat.json"
VFX_MANIFEST_PATH = GODOT / "assets/plant_vfx/manifest.json"
PLANT_FEATURES_PATH = ROOT / "reference/pam-resources/pvzge-actors-462f116/features/PlantFeatures.json"


def load_json(path: Path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def vfx(name: str) -> str:
    if name not in VFX_MANIFEST:
        raise KeyError(f"Unknown compiled VFX id: {name}")
    return VFX_MANIFEST[name]["actor"]


def auto_scale(vfx_id: str, target_px: float, axis: str = "h", lo: float = 0.22, hi: float = 0.65) -> float:
    b = VFX_MANIFEST[vfx_id]["bounds"]
    dim = b[2] if axis == "w" else (max(b[2], b[3]) if axis == "max" else b[3])
    if dim <= 1.0:
        return 0.42
    return round(max(lo, min(hi, target_px / dim)), 3)


def inspect_plant_clips(plant_def: dict) -> tuple[list[str], dict[str, list[str]]]:
    """Return (clip_names, clip_name -> non-sound event commands) from compiled rig or PAM list."""
    anim = plant_def.get("animation", "")
    if anim.endswith(".tres"):
        return list(plant_def.get("clips", [])), {}
    anim_path = GODOT / anim.replace("res://", "")
    if not anim_path.exists():
        return [], {}
    adata = load_json(anim_path)
    comps = adata.get("components", [])
    if not comps:
        return [], {}
    rig_path = GODOT / comps[0]["rig"].replace("res://", "")
    if str(rig_path).endswith(".gz"):
        with gzip.open(rig_path, "rt", encoding="utf-8") as f:
            rig = json.load(f)
    else:
        rig = load_json(rig_path)
    clips = list(rig.get("clips", {}).keys())
    ev_map: dict[str, list[str]] = {}
    for cn, cd in rig.get("clips", {}).items():
        cmds = []
        for fr, elist in sorted(cd.get("events", {}).items(), key=lambda kv: int(kv[0])):
            for e in elist:
                nm = e.get("name", "") if isinstance(e, dict) else str(e)
                if not nm:
                    continue
                low = nm.lower()
                if low in ("idle", "switchingfalse", "soundevent") or "sound" in low or low.startswith("say_"):
                    continue
                cmds.append(nm)
        ev_map[cn] = cmds
    return clips, ev_map


def pick_clip(clips: list[str], preferred: list[str]) -> str:
    for c in preferred:
        if c in clips:
            return c
    return ""


def pick_action_commands(ev_map: dict[str, list[str]], clip: str, preferred_exact: list[str] | None = None) -> list[str]:
    evs = ev_map.get(clip, [])
    if not evs:
        return []
    if preferred_exact:
        matched = [e for e in evs if e in preferred_exact]
        if matched:
            return list(dict.fromkeys(matched))
    # Prefer canonical gameplay fire/attack/lob/explode/produce commands
    good_tokens = (
        "shoot", "lob", "attack", "explode", "produce", "hit", "chomp", "bounce",
        "push", "freeze", "shrink", "magic", "heal", "summon", "throw", "fire",
        "blow", "kelp", "cloud", "absorb", "stab", "smash", "jump", "use_action", "head_"
    )
    bad_tokens = ("start", "end", "reload", "load", "charge", "ready", "sound", "sleep", "rest", "fade", "die", "kill", "judge", "switch", "shrink", "hide", "appear", "water", "burrow", "return", "open", "say")
    filtered = []
    for e in evs:
        el = e.lower()
        if any(bt in el for bt in bad_tokens) and el not in ("shrink", "blowstart", "shootstart", "absorbstart", "attackgoal", "attackair"):
            continue
        if any(gt in el for gt in good_tokens):
            filtered.append(e)
    if filtered:
        return list(dict.fromkeys(filtered))
    return []


def make_straight_prj(
    vfx_id: str,
    speed: float = 420.0,
    target_h: float = 34.0,
    impact_id: str = "par_pea",
    damage_type: str = "normal",
    **extra,
) -> dict:
    d = {
        "vfx_actor": vfx(vfx_id),
        "motion": "straight",
        "speed": speed,
        "scale": auto_scale(vfx_id, target_h, "h"),
        "hit_radius": 26.0,
        "despawn_x": 1360.0,
        "damage_type": damage_type,
    }
    if impact_id:
        d["impact_vfx"] = vfx(impact_id)
        d["impact_scale"] = auto_scale(impact_id, 52.0, "max", 0.25, 0.55)
    d.update(extra)
    return d


def make_lob_prj(
    vfx_id: str,
    speed: float = 360.0,
    target_h: float = 44.0,
    impact_id: str = "par_cabbage",
    damage_type: str = "normal",
    **extra,
) -> dict:
    d = {
        "vfx_actor": vfx(vfx_id),
        "motion": "lob",
        "speed": speed,
        "scale": auto_scale(vfx_id, target_h, "max", 0.24, 0.56),
        "hit_radius": 44.0,
        "despawn_x": 1380.0,
        "spin_speed": 4.2,
        "damage_type": damage_type,
    }
    if impact_id:
        d["impact_vfx"] = vfx(impact_id)
        d["impact_scale"] = auto_scale(impact_id, 72.0, "max", 0.28, 0.60)
    d.update(extra)
    return d


def make_bowling_prj(vfx_id: str, damage_type: str = "normal", **extra) -> dict:
    d = {
        "vfx_actor": vfx(vfx_id),
        "motion": "bowling",
        "speed": 430.0,
        "scale": auto_scale(vfx_id, 52.0, "max", 0.28, 0.55),
        "hit_radius": 34.0,
        "despawn_x": 1380.0,
        "bounce_count": 4,
        "spin_speed": 7.5,
        "damage_type": damage_type,
        "impact_vfx": vfx("vfx_phatbeet_hit"),
        "impact_scale": 0.42,
    }
    d.update(extra)
    return d


def attach_clip_and_commands(cfg: dict, clips: list[str], ev_map: dict[str, list[str]], preferred_clips: list[str], preferred_cmds: list[str] | None = None) -> dict:
    clip = pick_clip(clips, preferred_clips)
    if clip:
        cfg["action_clip"] = clip
        cmds = pick_action_commands(ev_map, clip, preferred_cmds)
        if cmds:
            cfg["action_commands"] = cmds
        else:
            cfg["allow_fallback_fire"] = True
            cfg.setdefault("action_fallback_progress", 0.45)
    else:
        cfg["allow_direct_action"] = True
    return cfg


def apply_damage_poses(cfg: dict, clips: list[str]) -> dict:
    if "Idle1" in clips:
        cfg["damage_clip"] = "Idle1"
    elif "Idle10" in clips:
        cfg["damage_clip"] = "Idle10"
    if "Idle2" in clips:
        cfg["heavy_damage_clip"] = "Idle2"
    elif "Idle3" in clips:
        cfg["heavy_damage_clip"] = "Idle3"
    elif "Idle20" in clips:
        cfg["heavy_damage_clip"] = "Idle20"
    return cfg


def build_plant_specs(all_plants: dict, clip_info: dict) -> dict:
    """Build verified combat definitions for every playable plant with example animations/VFX."""
    out: dict[str, dict] = {}

    def register(kind: str, cfg: dict, preferred_clips: list[str] | None = None, preferred_cmds: list[str] | None = None):
        if kind not in all_plants:
            return
        clips, ev_map = clip_info[kind]
        entry = dict(cfg)
        entry.setdefault("animation_test", False)
        if entry.get("behavior") in ("shoot", "sun", "instant") or (entry.get("behavior") == "block" and entry.get("also_shoot")):
            if preferred_clips is not None:
                attach_clip_and_commands(entry, clips, ev_map, preferred_clips, preferred_cmds)
        if entry.get("behavior") == "block":
            apply_damage_poses(entry, clips)
        out[kind] = entry

    # =========================================================================
    # 1. STRAIGHT / BURST / MULTI-LANE / ELEMENTAL PEA & SHOOTER PLANTS
    # =========================================================================
    register("library_peashooter", {
        "behavior": "shoot", "cost": 100, "recharge": 5.0, "interval": 1.45, "projectile_damage": 20.0,
        "projectile": make_straight_prj("prj_pea", 430.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("repeater", {
        "behavior": "shoot", "cost": 200, "recharge": 5.0, "interval": 1.45, "projectile_damage": 20.0,
        "projectile": make_straight_prj("prj_pea", 435.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("repeater_mgp", {
        "behavior": "shoot", "cost": 450, "recharge": 5.0, "interval": 1.35, "projectile_damage": 24.0, "burst_count": 2, "burst_interval": 0.08,
        "projectile": make_straight_prj("prj_pea", 460.0, 30.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("gatling", {
        "behavior": "shoot", "cost": 400, "recharge": 5.0, "interval": 1.45, "projectile_damage": 20.0,
        "projectile": make_straight_prj("prj_pea", 450.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("gatling_mgp", {
        "behavior": "shoot", "cost": 550, "recharge": 5.0, "interval": 1.35, "projectile_damage": 24.0,
        "projectile": make_straight_prj("prj_pea", 465.0, 30.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("megagatling", {
        "behavior": "shoot", "cost": 400, "recharge": 5.0, "interval": 1.35, "projectile_damage": 22.0,
        "projectile": make_straight_prj("prj_pea", 470.0, 29.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot", "Shoot5"])

    register("peapod", {
        "behavior": "shoot", "cost": 125, "recharge": 5.0, "interval": 1.45, "projectile_damage": 20.0,
        "projectile": make_straight_prj("prj_pea", 430.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot0", "Shoot1", "Shoot2", "Shoot3", "Shoot4"])

    register("peapod_mgp", {
        "behavior": "shoot", "cost": 450, "recharge": 5.0, "interval": 1.35, "projectile_damage": 22.0,
        "projectile": make_straight_prj("prj_pea", 455.0, 29.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot0", "Shoot1", "Shoot2", "Shoot3", "Shoot4"])

    register("pvine", {
        "behavior": "shoot", "cost": 125, "recharge": 5.0, "interval": 1.4, "projectile_damage": 25.0,
        "projectile": make_straight_prj("prj_pea", 440.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("peacommando", {
        "behavior": "shoot", "cost": 225, "recharge": 5.0, "interval": 1.45, "projectile_damage": 22.0,
        "projectile": make_straight_prj("prj_pea", 445.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["AttackStart", "Shoot"], ["head_0", "head_1", "head_2"])

    register("peacommando_mgp", {
        "behavior": "shoot", "cost": 525, "recharge": 5.0, "interval": 1.35, "projectile_damage": 26.0, "burst_count": 2, "burst_interval": 0.09,
        "projectile": make_straight_prj("prj_pea", 465.0, 30.0, "par_pea", ignite_by_torchwood=True),
    }, ["AttackStart", "Shoot"], ["head_0", "head_1", "head_2"])

    register("threepeater", {
        "behavior": "shoot", "cost": 300, "recharge": 5.0, "interval": 1.45, "projectile_damage": 20.0, "targeting": "three_lanes",
        "projectile": make_straight_prj("prj_pea", 430.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot111", "Shoot"], ["shootU", "shootM", "shootD"])

    register("threepeater_mgp", {
        "behavior": "shoot", "cost": 650, "recharge": 5.0, "interval": 1.35, "projectile_damage": 22.0, "targeting": "three_lanes",
        "projectile": make_straight_prj("prj_pea", 460.0, 29.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot111", "Shoot"], ["shootU", "shootM", "shootD", "shootU5", "shootM5", "shootD5"])

    register("splitpea", {
        "behavior": "shoot", "cost": 125, "recharge": 5.0, "interval": 1.45, "projectile_damage": 20.0, "targeting": "lane_both",
        "projectile": make_straight_prj("prj_pea", 430.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["ShootRL", "ShootR", "ShootL"], ["ShootR", "ShootL"])

    register("splitpea_mgp", {
        "behavior": "shoot", "cost": 475, "recharge": 5.0, "interval": 1.35, "projectile_damage": 22.0, "targeting": "lane_both",
        "projectile": make_straight_prj("prj_pea", 455.0, 29.0, "par_pea", ignite_by_torchwood=True),
    }, ["ShootRL", "ShootR", "ShootL"], ["ShootR", "ShootR5", "ShootL"])

    register("firepeashooter", {
        "behavior": "shoot", "cost": 175, "recharge": 5.0, "interval": 1.45, "projectile_damage": 40.0,
        "projectile": make_straight_prj("prj_pea_fire_yellow", 435.0, 56.0, "par_pea_fire_yellow", damage_type="fire", splash_radius=58.0, splash_damage_ratio=0.45),
    }, ["Shoot"], ["Shoot"])

    register("firepeashooter_mgp", {
        "behavior": "shoot", "cost": 550, "recharge": 5.0, "interval": 1.35, "projectile_damage": 45.0,
        "projectile": make_straight_prj("prj_pea_fire_blue", 465.0, 58.0, "par_pea_fire_blue", damage_type="fire", splash_radius=68.0, splash_damage_ratio=0.5),
    }, ["Shoot"], ["Shoot", "Shoot5"])

    register("snowpea", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 1.45, "projectile_damage": 25.0,
        "projectile": make_straight_prj("prj_pea_snow", 425.0, 30.0, "par_pea_snow", damage_type="ice", chill_duration=6.0, chill_factor=0.5),
    }, ["Shoot"], ["Shoot"])

    register("snowpea_mgp", {
        "behavior": "shoot", "cost": 525, "recharge": 5.0, "interval": 1.35, "projectile_damage": 30.0,
        "projectile": make_straight_prj("prj_pea_snow", 455.0, 32.0, "par_pea_snow", damage_type="ice", chill_duration=7.0, chill_factor=0.45, splash_radius=54.0),
    }, ["Shoot"], ["Shoot", "Shoot5"])

    register("primalpeashooter", {
        "behavior": "shoot", "cost": 175, "recharge": 5.0, "interval": 2.4, "projectile_damage": 50.0,
        "projectile": make_straight_prj("prj_pea_primal", 415.0, 36.0, "par_pea_primal", stun_duration=0.65, knockback_px=52.0, ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("primalpeashooter_mgp", {
        "behavior": "shoot", "cost": 575, "recharge": 5.0, "interval": 1.9, "projectile_damage": 55.0,
        "projectile": make_straight_prj("prj_pea_primal_fire", 445.0, 56.0, "par_pea_fire_yellow", damage_type="fire", stun_duration=0.65, knockback_px=58.0, splash_radius=62.0),
    }, ["Shoot"], ["Shoot", "Shoot5"])

    register("poisonpeashooter", {
        "behavior": "shoot", "cost": 125, "recharge": 5.0, "interval": 1.5, "projectile_damage": 25.0,
        "projectile": make_straight_prj("prj_pea_goo", 420.0, 34.0, "par_pea_goo", poison_duration=6.5, poison_dps=28.0),
    }, ["Shoot"], ["Shoot"])

    register("poisonpeashooter_mgp", {
        "behavior": "shoot", "cost": 475, "recharge": 5.0, "interval": 1.35, "projectile_damage": 28.0,
        "projectile": make_straight_prj("prj_pea_goo", 445.0, 36.0, "par_pea_goo", poison_duration=7.5, poison_dps=36.0, tile_liquid={"vfx_actor": vfx("tile_goo"), "duration": 4.5, "scale": 0.36, "poison_duration": 4.0, "poison_dps": 25.0}),
    }, ["Shoot"], ["Shoot", "Shoot5"])

    register("shadowpeashooter", {
        "behavior": "shoot", "cost": 125, "recharge": 5.0, "interval": 1.55, "projectile_damage": 35.0,
        "projectile": make_straight_prj("prj_pea_shadow", 450.0, 30.0, "par_pea_shadow", pierce_count=4, chill_duration=3.5, chill_factor=0.65),
    }, ["Shoot"], ["shoot"])

    register("shadowpeashooter_mgp", {
        "behavior": "shoot", "cost": 500, "recharge": 5.0, "interval": 1.4, "projectile_damage": 40.0,
        "projectile": make_straight_prj("prj_pea_shadow", 480.0, 34.0, "par_pea_shadow", pierce_count=5, chill_duration=4.5, chill_factor=0.6),
    }, ["Shoot"], ["shoot", "shoot5"])

    register("electricpeashooter", {
        "behavior": "shoot", "cost": 200, "recharge": 5.0, "interval": 1.85, "projectile_damage": 32.0,
        "projectile": make_straight_prj("prj_pea_electric", 270.0, 56.0, "par_pea_electric", damage_type="electric", pierce_count=99, shock_tint=0.25, electric_aura_radius=125.0, electric_aura_damage=18.0),
    }, ["Shoot"], ["Shoot"])

    register("electricpeashooter_mgp", {
        "behavior": "shoot", "cost": 600, "recharge": 5.0, "interval": 1.55, "projectile_damage": 38.0,
        "projectile": make_straight_prj("prj_pea_electric", 300.0, 62.0, "par_pea_electric", damage_type="electric", pierce_count=99, shock_tint=0.3, electric_aura_radius=145.0, electric_aura_damage=24.0),
    }, ["Shoot"], ["Shoot", "Shoot5"])

    register("seashooter", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 1.45, "projectile_damage": 20.0,
        "projectile": make_straight_prj("prj_pea_sea", 430.0, 32.0, "par_pea_sea", ignite_by_torchwood=True),
    }, ["Shoot"], ["shoot0", "shoot1", "shoot2"])

    register("seashooter_mgp", {
        "behavior": "shoot", "cost": 500, "recharge": 5.0, "interval": 1.35, "projectile_damage": 24.0,
        "projectile": make_straight_prj("prj_pea_sea", 460.0, 34.0, "par_pea_sea", ignite_by_torchwood=True),
    }, ["Shoot"], ["shoot0", "shoot1", "shoot2"])

    register("skyshooter", {
        "behavior": "shoot", "cost": 175, "recharge": 5.0, "interval": 1.45, "projectile_damage": 26.0,
        "projectile": make_straight_prj("prj_pea_sky", 440.0, 34.0, "par_pea_sky", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("skyshooter_mgp", {
        "behavior": "shoot", "cost": 525, "recharge": 5.0, "interval": 1.35, "projectile_damage": 30.0, "burst_count": 3, "burst_interval": 0.08,
        "projectile": make_straight_prj("prj_pea_sky", 465.0, 36.0, "par_pea_sky", ignite_by_torchwood=True),
    }, ["Shoot"], ["Shoot"])

    register("cactus", {
        "behavior": "shoot", "cost": 175, "recharge": 5.0, "interval": 1.45, "projectile_damage": 30.0,
        "projectile": make_straight_prj("prj_cactus_thorn", 520.0, 32.0, "par_cactus_thorn", pierce_count=8),
    }, ["Shoot"], ["Shoot"])

    register("citron", {
        "behavior": "shoot", "cost": 350, "recharge": 5.0, "interval": 3.4, "projectile_damage": 260.0,
        "projectile": make_straight_prj("prj_citron", 470.0, 62.0, "par_citron", damage_type="electric", splash_radius=64.0, shock_tint=0.28),
    }, ["Shoot"], ["shoot"])

    register("coconutcannon", {
        "behavior": "shoot", "cost": 400, "recharge": 5.0, "interval": 4.2, "projectile_damage": 600.0,
        "projectile": make_straight_prj("prj_coconut", 430.0, 56.0, "par_coconut", damage_type="explosion", splash_radius=130.0, splash_damage=240.0),
    }, ["Shoot"], ["Shoot"])

    register("redstinger", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 1.4, "projectile_damage": 22.0,
        "projectile": make_straight_prj("prj_redstinger", 460.0, 34.0, "par_redstinger"),
    }, ["Shoot"], ["Shoot"])

    register("puffshroom", {
        "behavior": "shoot", "cost": 0, "recharge": 5.0, "interval": 1.4, "range_cells": 3.6, "projectile_damage": 20.0,
        "projectile": make_straight_prj("prj_puff_spore", 410.0, 28.0, "par_spore_shroom", max_range=300.0, muzzle_offset=[22.0, -34.0]),
    }, ["Shoot"], ["Shoot"])

    register("seashroom", {
        "behavior": "shoot", "cost": 0, "recharge": 5.0, "interval": 1.4, "range_cells": 3.6, "projectile_damage": 20.0,
        "projectile": make_straight_prj("prj_sea_spore", 410.0, 28.0, "par_spore_shroom", max_range=300.0, muzzle_offset=[22.0, -34.0]),
    }, ["Shoot"], ["Shoot"])

    register("scaredyshroom", {
        "behavior": "shoot", "cost": 25, "recharge": 5.0, "interval": 1.45, "projectile_damage": 22.0,
        "projectile": make_straight_prj("prj_scaredy_spore", 440.0, 30.0, "par_spore_shroom"),
    }, ["Shoot2", "Shoot"], ["Shoot", "ShootKnockback"])

    register("magnifyinggrass", {
        "behavior": "shoot", "cost": 50, "recharge": 5.0, "interval": 1.9, "projectile_damage": 180.0,
        "projectile": make_straight_prj("prj_mag_grass", 640.0, 44.0, "par_mag_grass", damage_type="electric", shock_tint=0.22),
    }, ["Shoot0", "Shoot1"], ["Shoot"])

    register("darkmatterdragonfruit", {
        "behavior": "shoot", "cost": 350, "recharge": 7.5, "interval": 2.4, "projectile_damage": 180.0,
        "projectile": make_straight_prj("prj_darkmatter", 420.0, 56.0, "par_darkmatter", damage_type="explosion", splash_radius=108.0, splash_damage=90.0),
    }, ["Shoot"], ["shoot"])

    register("dragonbruit", {
        "behavior": "shoot", "cost": 300, "recharge": 7.5, "interval": 2.2, "projectile_damage": 130.0,
        "projectile": make_straight_prj("prj_dragonbruit", 430.0, 50.0, "par_dragonbruit", splash_radius=85.0, splash_damage=60.0),
    }, ["Shoot"], ["Shoot"])

    register("dragonbabybruit", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 1.7, "projectile_damage": 55.0,
        "projectile": make_straight_prj("prj_dragonbruit", 430.0, 38.0, "par_dragonbruit", splash_radius=55.0),
    }, ["Shoot"], ["Shoot"])

    register("anthurium", {
        "behavior": "shoot", "cost": 200, "recharge": 5.0, "interval": 1.7, "projectile_damage": 42.0,
        "projectile": make_straight_prj("prj_anthurium", 460.0, 40.0, "par_anthurium", damage_type="electric", pierce_count=3, shock_tint=0.22),
    }, ["Shoot", "Shoot2"], ["shoot", "shoot2"])

    register("lotorpedo", {
        "behavior": "shoot", "cost": 225, "recharge": 5.0, "interval": 2.1, "projectile_damage": 85.0,
        "projectile": make_straight_prj("prj_lotorpedo", 410.0, 42.0, "par_lotorpedo", damage_type="explosion", splash_radius=78.0),
    }, ["Shoot"], ["lob"])

    register("guacodile", {
        "behavior": "shoot", "cost": 125, "recharge": 5.0, "interval": 1.5, "projectile_damage": 24.0,
        "projectile": make_straight_prj("prj_guacodile", 430.0, 34.0, "par_guacodile"),
    }, ["Shoot"], ["Shoot"])

    register("nightshade", {
        "behavior": "shoot", "cost": 75, "recharge": 5.0, "interval": 1.65, "projectile_damage": 55.0,
        "projectile": make_straight_prj("prj_nightshade", 420.0, 40.0, "par_dusk"),
    }, ["Attack"], ["shoot", "fire"])

    register("pam_nightshade", {
        "behavior": "shoot", "cost": 75, "recharge": 5.0, "interval": 1.65, "projectile_damage": 55.0,
        "projectile": make_straight_prj("prj_nightshade", 420.0, 40.0, "par_dusk"),
    }, ["attack"])

    register("dandelion", {
        "behavior": "shoot", "cost": 275, "recharge": 7.5, "interval": 2.4, "projectile_damage": 65.0, "targeting": "three_lanes",
        "projectile": make_straight_prj("prj_dandelion", 280.0, 44.0, "par_dandelion", damage_type="explosion", lanes=[-1, 0, 1], splash_radius=72.0),
    }, ["Shoot"], ["Shoot"])

    register("inferno", {
        "behavior": "shoot", "cost": 200, "recharge": 7.5, "interval": 2.9, "projectile_damage": 45.0,
        "projectile": make_straight_prj("prj_inferno", 220.0, 74.0, "par_inferno", damage_type="fire", pierce_count=99, knockback_px=42.0, muzzle_offset=[34.0, -10.0]),
    }, ["Attack"], ["shoot"])

    register("cranjelly", {
        "behavior": "shoot", "cost": 175, "recharge": 7.5, "interval": 2.6, "projectile_damage": 55.0,
        "projectile": make_straight_prj("prj_cranjelly", 300.0, 56.0, "par_blastberry", pierce_count=4, chill_duration=4.0, chill_factor=0.55, tile_liquid={"vfx_actor": vfx("tile_cranjelly"), "duration": 4.5, "scale": 0.34, "chill_duration": 3.0, "chill_factor": 0.55}),
    }, ["Attack", "Shoot"])

    register("asparagus", {
        "behavior": "shoot", "cost": 200, "recharge": 5.0, "interval": 1.65, "projectile_damage": 22.0, "targeting": "three_lanes",
        "projectile": make_straight_prj("prj_pea_sky", 520.0, 28.0, "vfx_asparagus_hit"),
    }, ["ShootM", "ShootU", "ShootD"], ["shootM", "shootU", "shootD"])

    # =========================================================================
    # 2. BOOMERANG, HOMING, MULTI-ANGLE STARS, BOWLING
    # =========================================================================
    register("bloomerang", {
        "behavior": "shoot", "cost": 175, "recharge": 5.0, "interval": 2.2, "projectile_damage": 25.0,
        "projectile": {
            "vfx_actor": vfx("prj_boomerang"), "motion": "boomerang", "speed": 450.0,
            "scale": auto_scale("prj_boomerang", 42.0, "max"), "hit_radius": 30.0,
            "despawn_x": 1360.0, "max_range": 780.0, "pierce_count": 3, "spin_speed": 11.0,
            "impact_vfx": vfx("par_boomerang"), "impact_scale": 0.44,
        },
    }, ["Shoot"], ["Shoot"])

    register("homingthistle", {
        "behavior": "shoot", "cost": 250, "recharge": 5.0, "interval": 1.45, "projectile_damage": 40.0, "targeting": "any_lane",
        "projectile": {
            "vfx_actor": vfx("prj_thistle"), "motion": "homing", "speed": 440.0,
            "scale": auto_scale("prj_thistle", 32.0, "h"), "hit_radius": 28.0, "despawn_x": 1400.0,
            "impact_vfx": vfx("par_thistle"), "impact_scale": 0.44,
        },
    }, ["Shoot"], ["Shoot"])

    register("starfruit", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 1.5, "projectile_damage": 22.0, "targeting": "any_lane",
        "projectile": make_straight_prj("prj_star", 410.0, 34.0, "par_star", angles_deg=[0.0, -68.0, 68.0, -142.0, 142.0], spin_speed=8.0, muzzle_offset=[0.0, -40.0]),
    }, ["Shoot"], ["Shoot"])

    register("pinkstarfruit", {
        "behavior": "shoot", "cost": 200, "recharge": 5.0, "interval": 1.4, "projectile_damage": 28.0, "targeting": "any_lane",
        "projectile": make_straight_prj("prj_pinkstar", 430.0, 36.0, "par_star", angles_deg=[0.0, -68.0, 68.0, -142.0, 142.0], spin_speed=9.0, muzzle_offset=[0.0, -40.0]),
    }, ["Shoot0", "Shoot1", "Shoot2"], ["Shoot", "Shoot2"])

    register("shootingstarfruit", {
        "behavior": "shoot", "cost": 250, "recharge": 5.0, "interval": 1.65, "projectile_damage": 35.0, "targeting": "any_lane",
        "projectile": make_straight_prj("prj_shootingstar", 450.0, 42.0, "par_star", angles_deg=[-32.0, -12.0, 0.0, 12.0, 32.0], spin_speed=10.0, muzzle_offset=[10.0, -44.0]),
    }, ["Shoot"], ["Shoot"])

    register("xshot", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 1.6, "projectile_damage": 20.0, "targeting": "any_lane",
        "projectile": make_straight_prj("prj_rotobaga", 410.0, 32.0, "par_rotobaga", angles_deg=[-42.0, 42.0, -138.0, 138.0], muzzle_offset=[0.0, -44.0]),
    }, ["Shoot"], ["Shoot"])

    register("bowlingbulb", {
        "behavior": "shoot", "cost": 200, "recharge": 5.0, "interval": 2.4, "projectile_damage": 120.0,
        "projectile": make_bowling_prj("prj_bowling1", bounce_count=5),
    }, ["Shoot1", "Shoot0", "Shoot2"], ["Shoot1", "Shoot0", "Shoot2"])

    # Bowling tool projectiles: instant rolling bowling balls!
    bowling_tools = [
        ("tool_projectile_bowlingbulb1", "prj_bowling0", 80.0, "normal", {}),
        ("tool_projectile_bowlingbulb2", "prj_bowling1", 140.0, "normal", {}),
        ("tool_projectile_bowlingbulb3", "prj_bowling2", 240.0, "normal", {}),
        ("tool_projectile_bowlingbulb_explode", "prj_bowling2", 420.0, "explosion", {"splash_radius": 115.0}),
        ("tool_projectile_bowlingbulb_iceburg", "prj_bowling_iceberg", 140.0, "ice", {"freeze_duration": 4.0, "chill_duration": 8.0}),
        ("tool_projectile_bowling_wallnut", "prj_bowling_wallnut", 260.0, "crush", {}),
        ("tool_projectile_bowling_tallnut", "prj_bowling_wallnut", 480.0, "crush", {"bounce_count": 7}),
        ("tool_projectile_bowling_primalwallnut", "prj_bowling_wallnut", 360.0, "crush", {"stun_duration": 1.5}),
        ("tool_projectile_bowling_holonut", "prj_bowling0", 220.0, "electric", {"shock_tint": 0.25}),
        ("tool_projectile_bowling_explodeonut", "prj_bowling_explodeonut", 900.0, "explosion", {"splash_radius": 140.0, "impact_vfx": vfx("vfx_cherry_explode"), "impact_scale": 0.36}),
    ]
    for kind, prj_id, dmg, dtype, extra in bowling_tools:
        register(kind, {
            "behavior": "instant", "trigger": "immediate", "cost": 50, "recharge": 3.0, "initial_delay": 0.05,
            "area_mode": "radius", "instant_damage": 0.0,
            "scatter_projectile": dict(make_bowling_prj(prj_id, damage_type=dtype, **extra), count=1, damage=dmg),
        }, [])

    # =========================================================================
    # 3. LOBBED / CATAPULT / MORTAR / BOUNCING / CLUSTER / STICKY / METEOR
    # =========================================================================
    register("cabbagepult", {
        "behavior": "shoot", "cost": 100, "recharge": 5.0, "interval": 2.6, "projectile_damage": 40.0,
        "projectile": make_lob_prj("prj_cabbage", 360.0, 42.0, "par_cabbage"),
    }, ["Lob"], ["Lob"])

    register("kernelpult", {
        "behavior": "shoot", "cost": 100, "recharge": 5.0, "interval": 2.5,
        "projectile_damage": 25.0, "alt_projectile_damage": 45.0,
        "alt_action_clip": "Lob_Butter", "alt_action_chance": 0.30,
        "projectile": make_lob_prj("prj_kernel", 370.0, 34.0, "par_kernel"),
        "alt_projectile": make_lob_prj("prj_butter", 360.0, 40.0, "par_butter", stun_duration=4.2, tile_liquid={"vfx_actor": vfx("tile_butter"), "duration": 3.5, "scale": 0.32, "stun_duration": 1.6}),
    }, ["Lob"], ["Lob", "Lob_Butter"])

    register("melonpult", {
        "behavior": "shoot", "cost": 325, "recharge": 5.0, "interval": 2.8, "projectile_damage": 85.0,
        "projectile": make_lob_prj("prj_melon", 350.0, 50.0, "par_melon", splash_radius=115.0, splash_damage=45.0),
    }, ["Lob"], ["Lob"])

    register("wintermelon", {
        "behavior": "shoot", "cost": 500, "recharge": 5.0, "interval": 2.8, "projectile_damage": 90.0,
        "projectile": make_lob_prj("prj_wintermelon", 350.0, 50.0, "par_wintermelon", damage_type="ice", splash_radius=120.0, splash_damage=50.0, chill_duration=8.0, chill_factor=0.5),
    }, ["Lob"], ["Lob"])

    register("cantaloupe", {
        "behavior": "shoot", "cost": 325, "recharge": 5.0, "interval": 2.7, "projectile_damage": 85.0,
        "projectile": make_lob_prj("prj_cantaloupe", 355.0, 50.0, "par_cantaloupe", splash_radius=115.0, splash_damage=45.0),
    }, ["Lob"], ["Lob"])

    register("pepperpult", {
        "behavior": "shoot", "cost": 200, "recharge": 10.0, "interval": 2.7, "projectile_damage": 65.0,
        "projectile": make_lob_prj("prj_pepper", 360.0, 46.0, "par_pepper", damage_type="fire", splash_radius=108.0, splash_damage=35.0),
    }, ["Lob"], ["Lob"])

    register("dusklobber", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 2.6, "projectile_damage": 55.0, "targeting": "three_lanes",
        "projectile": make_lob_prj("prj_dusk", 360.0, 44.0, "par_dusk", lanes=[-1, 0, 1], splash_radius=88.0, splash_damage=35.0),
    }, ["Lob"], ["lob"])

    register("applemortar", {
        "behavior": "shoot", "cost": 250, "recharge": 5.0, "interval": 2.4, "projectile_damage": 35.0, "targeting": "three_lanes",
        "projectile": make_lob_prj("prj_apple", 370.0, 40.0, "par_apple", lanes=[-1, 0, 1], stun_duration=0.8),
    }, ["Shoot"], ["Shoot"])

    register("akee", {
        "behavior": "shoot", "cost": 175, "recharge": 5.0, "interval": 2.5, "projectile_damage": 55.0,
        "projectile": make_lob_prj("prj_akee", 370.0, 44.0, "par_akee", bounce_count=3),
    }, ["Lob"], ["Lob"])

    register("slingpea", {
        "behavior": "shoot", "cost": 125, "recharge": 5.0, "interval": 2.6, "projectile_damage": 28.0, "targeting": "any_lane",
        "projectile": make_lob_prj("prj_pea_sling", 410.0, 30.0, "par_pea_sling", cluster_targets=5),
    }, ["Attack"], ["shoot"])

    register("slingpea_mgp", {
        "behavior": "shoot", "cost": 550, "recharge": 5.0, "interval": 2.2, "projectile_damage": 34.0, "targeting": "any_lane",
        "projectile": make_lob_prj("prj_pea_sling", 440.0, 32.0, "par_pea_sling", cluster_targets=8),
    }, ["Attack"], ["shoot"])

    register("blastberry", {
        "behavior": "shoot", "cost": 175, "recharge": 5.0, "interval": 2.8, "projectile_damage": 75.0,
        "projectile": make_lob_prj(
            "prj_blastberry", 360.0, 44.0, "par_blastberry", damage_type="explosion",
            splash_radius=80.0, split_count=3,
            split_projectile={
                "vfx_actor": vfx("prj_blastberry_small"), "scale": auto_scale("prj_blastberry_small", 26.0, "max"),
                "damage": 30.0, "hit_radius": 38.0, "splash_radius": 62.0, "damage_type": "explosion",
                "impact_vfx": vfx("par_blastberry"), "impact_scale": 0.32,
            },
        ),
    }, ["Shoot"], ["shoot"])

    register("stickybombrice", {
        "behavior": "shoot", "cost": 225, "recharge": 5.0, "interval": 2.7, "projectile_damage": 35.0, "targeting": "three_lanes",
        "projectile": make_lob_prj(
            "prj_stickybomb", 370.0, 42.0, "par_stickybomb", damage_type="explosion",
            lanes=[-1, 0, 1], sticky_fuse=1.4, sticky_damage=120.0, sticky_radius=108.0,
        ),
    }, ["ShootR", "ShootL"], ["lob_R", "lob_L"])

    register("banana", {
        "behavior": "shoot", "cost": 500, "recharge": 10.0, "interval": 5.0, "projectile_damage": 1200.0, "targeting": "any_lane",
        "projectile": make_lob_prj("prj_banana", 440.0, 56.0, "par_banana", damage_type="explosion", splash_radius=135.0, splash_damage=500.0, arc_height=190.0),
    }, ["Launch", "Steady"])

    register("missiletoe", {
        "behavior": "shoot", "cost": 500, "recharge": 10.0, "interval": 5.0, "projectile_damage": 900.0, "targeting": "any_lane",
        "projectile": make_lob_prj("prj_missiletoe", 440.0, 52.0, "par_missiletoe", damage_type="ice", splash_radius=135.0, splash_damage=350.0, freeze_duration=4.5, chill_duration=10.0, arc_height=185.0),
    }, ["Launch", "Steady"])

    register("snowdrop", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 2.4, "projectile_damage": 35.0,
        "projectile": make_lob_prj("prj_snowdrop", 365.0, 40.0, "par_snowdrop", damage_type="ice", chill_duration=6.5, chill_factor=0.5),
    }, ["Lob"], ["Lob", "Lob_Butter"])

    register("bloominghearts", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 2.3, "projectile_damage": 55.0,
        "projectile": make_lob_prj("prj_bloomingheart", 370.0, 42.0, "par_bloomingheart"),
    }, ["Lob"], ["Lob"])

    register("sapfling", {
        "behavior": "shoot", "cost": 75, "recharge": 5.0, "interval": 2.6, "projectile_damage": 10.0,
        "projectile": make_lob_prj("prj_sapfling", 360.0, 42.0, "par_sapfling", chill_duration=5.0, chill_factor=0.5, tile_liquid={"vfx_actor": vfx("tile_sap"), "duration": 6.0, "scale": 0.34, "chill_duration": 4.0, "chill_factor": 0.5}),
    }, ["Lob"], ["Lob"])

    register("buttercup", {
        "behavior": "shoot", "cost": 50, "recharge": 5.0, "interval": 2.4, "range_cells": 2.4, "projectile_damage": 20.0,
        "projectile": make_lob_prj("prj_butter", 330.0, 36.0, "vfx_buttercup_attack", stun_duration=3.8, tile_liquid={"vfx_actor": vfx("tile_butter"), "duration": 5.0, "scale": 0.34, "stun_duration": 2.2}),
    }, ["Lob"], ["Lob"])

    register("sporeshroom", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 2.5, "projectile_damage": 55.0,
        "projectile": make_lob_prj("prj_spore_shroom", 365.0, 42.0, "par_spore_shroom", poison_duration=5.0, poison_dps=20.0),
    }, ["Shoot"], ["shoot"])

    register("pam_sporeshroom", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 2.5, "projectile_damage": 55.0,
        "projectile": make_lob_prj("prj_spore_shroom", 365.0, 42.0, "par_spore_shroom", poison_duration=5.0, poison_dps=20.0),
    }, ["attack"])

    register("strawburst", {
        "behavior": "shoot", "cost": 400, "recharge": 10.0, "interval": 3.4, "projectile_damage": 400.0, "targeting": "any_lane",
        "projectile": make_lob_prj("prj_strawburst", 370.0, 48.0, "par_strawburst", damage_type="explosion", splash_radius=120.0, splash_damage=200.0),
    }, ["Shoot2", "Shoot1", "Shoot0"], ["throw2", "throw1", "throw0"])

    register("meteorflower", {
        "behavior": "shoot", "cost": 250, "recharge": 7.5, "interval": 3.2, "projectile_damage": 320.0, "targeting": "any_lane",
        "projectile": {
            "vfx_actor": vfx("prj_meteor"), "motion": "meteor", "speed": 520.0,
            "scale": auto_scale("prj_meteor", 64.0, "max"), "hit_radius": 52.0, "despawn_x": 1400.0,
            "flight_time": 0.42, "damage_type": "fire", "splash_radius": 115.0, "splash_damage": 160.0,
            "impact_vfx": vfx("par_meteor"), "impact_scale": 0.52,
            "tile_liquid": {"vfx_actor": vfx("tile_lava"), "duration": 6.0, "scale": 0.36, "dps": 45.0, "damage_type": "fire"},
        },
    }, ["SummonStart"], ["summon"])

    register("turkeypult", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 2.6, "projectile_damage": 65.0,
        "projectile": make_lob_prj("prj_turkey", 350.0, 48.0, "par_turkey"),
    }, ["Lob"], ["Lob"])

    register("hollyknight", {
        "behavior": "shoot", "cost": 150, "recharge": 10.0, "interval": 3.0, "projectile_damage": 70.0, "targeting": "any_lane",
        "projectile": make_lob_prj("prj_holly", 360.0, 44.0, "par_cabbage", knockback_px=48.0, splash_radius=82.0),
    }, ["Shoot"], ["shoot"])

    register("bamboozle", {
        "behavior": "shoot", "cost": 175, "recharge": 7.5, "interval": 2.8, "projectile_damage": 90.0, "targeting": "any_lane",
        "projectile": make_lob_prj("prj_bamboozle", 370.0, 46.0, "par_bamboozle", splash_radius=95.0, stun_duration=1.2),
    }, ["Launch"], ["shoot"])

    # =========================================================================
    # 4. BEAM / CONE BREATH / FUME / RADIAL / CHAIN LIGHTNING
    # =========================================================================
    register("laser_bean", {
        "behavior": "shoot", "attack_style": "beam", "cost": 200, "recharge": 5.0, "interval": 2.6, "attack_damage": 45.0,
        "damage_type": "electric", "beam_color": [0.32, 0.96, 1.0, 1.0], "beam_width": 13.0,
        "attack_vfx": {"vfx_actor": vfx("vfx_laser_muzzle"), "scale_x": 0.24, "scale_y": 0.62, "offset": [26.0, -56.0]},
        "hit_vfx": vfx("vfx_lightning_hit"),
    }, ["Shoot"], ["shoot"])

    register("fumeshroom", {
        "behavior": "shoot", "attack_style": "cone_aoe", "targeting": "cone_3x2", "cost": 125, "recharge": 5.0,
        "interval": 2.5, "attack_damage": 40.0, "range_cells": 4.2, "row_span": 0,
        "attack_vfx": {"vfx_actor": vfx("vfx_fume_attack"), "scale": 0.46, "offset": [34.0, -46.0]},
        "hit_vfx": vfx("vfx_fume_hurt"),
    }, ["Shoot"], ["shoot"])

    register("gloomshroom", {
        "behavior": "shoot", "attack_style": "radial_aoe", "targeting": "area_3x3", "cost": 250, "recharge": 7.5,
        "interval": 2.0, "attack_damage": 65.0, "range_cells": 1.65, "row_span": 1,
        "attack_vfx": {"vfx_actor": vfx("vfx_gloom_attack"), "scale": 0.56, "offset": [0.0, -42.0]},
        "hit_vfx": vfx("vfx_fume_hurt"),
    }, ["Attack"], ["ShootStart"])

    register("gloomvine", {
        "behavior": "shoot", "attack_style": "radial_aoe", "targeting": "area_3x3", "cost": 125, "recharge": 5.0,
        "interval": 2.1, "attack_damage": 45.0, "range_cells": 1.65, "row_span": 1,
        "attack_vfx": {"vfx_actor": vfx("vfx_gloom_vine"), "scale": 0.56, "offset": [0.0, -34.0]},
    }, ["Attack"], ["attack"])

    register("snapdragon", {
        "behavior": "shoot", "attack_style": "cone_aoe", "targeting": "cone_3x2", "cost": 150, "recharge": 5.0,
        "interval": 2.1, "attack_damage": 40.0, "range_cells": 3.1, "row_span": 1, "damage_type": "fire",
        "attack_vfx": {"vfx_actor": vfx("vfx_snapdragon_fire"), "scale": 0.44, "flip_x": True, "offset": [42.0, -44.0]},
    }, ["Attack"], ["attackPar", "attack"])

    register("coldsnapdragon", {
        "behavior": "shoot", "attack_style": "cone_aoe", "targeting": "cone_3x2", "cost": 150, "recharge": 5.0,
        "interval": 2.1, "attack_damage": 35.0, "range_cells": 3.1, "row_span": 1, "damage_type": "ice",
        "chill_duration": 7.0, "chill_factor": 0.5,
        "attack_vfx": {"vfx_actor": vfx("vfx_coldsnap_ice"), "scale": 0.36, "flip_x": True, "offset": [42.0, -44.0]},
    }, ["Attack"], ["attackPar", "attack"])

    register("pyrevine", {
        "behavior": "shoot", "attack_style": "cone_aoe", "targeting": "cone_3x2", "cost": 125, "recharge": 5.0,
        "interval": 2.0, "attack_damage": 35.0, "range_cells": 2.6, "row_span": 0, "damage_type": "fire",
        "attack_vfx": {"vfx_actor": vfx("vfx_snapdragon_fire"), "scale": 0.36, "flip_x": True, "offset": [34.0, -38.0]},
    }, ["AttackStart"], ["fire"])

    register("firegourd", {
        "behavior": "shoot", "attack_style": "cone_aoe", "targeting": "cone_3x2", "cost": 200, "recharge": 7.5,
        "interval": 2.8, "attack_damage": 90.0, "range_cells": 4.2, "row_span": 0, "damage_type": "fire",
        "attack_vfx": {"vfx_actor": vfx("vfx_firegourd_fire"), "scale": 0.46, "offset": [40.0, -44.0], "duration": 0.55},
    }, ["Attack_Start0", "Attack_Start1"], ["attackLoop"])

    register("jackolantern", {
        "behavior": "shoot", "attack_style": "cone_aoe", "targeting": "cone_3x2", "cost": 225, "recharge": 5.0,
        "interval": 2.2, "attack_damage": 65.0, "range_cells": 3.2, "row_span": 0, "damage_type": "fire",
        "attack_vfx": {"vfx_actor": vfx("vfx_jackolantern_fire"), "scale": 0.44, "offset": [42.0, -42.0], "duration": 0.5},
    }, ["AttackStart"], ["Shoot"])

    register("bambooshoot", {
        "behavior": "shoot", "attack_style": "cone_aoe", "targeting": "cone_3x2", "cost": 175, "recharge": 5.0,
        "interval": 2.1, "attack_damage": 45.0, "range_cells": 4.2, "row_span": 0,
        "attack_vfx": {"vfx_actor": vfx("vfx_bambooshoot_prj"), "scale": 0.46, "offset": [120.0, -10.0]},
    }, ["AttackStart"], ["attack"])

    register("lightningreed", {
        "behavior": "shoot", "attack_style": "chain_lightning", "targeting": "three_lanes", "cost": 125, "recharge": 5.0,
        "interval": 1.4, "attack_damage": 22.0, "chain_count": 5, "chain_radius_px": 250.0,
        "hit_vfx": vfx("vfx_lightning_hit"),
    }, ["Attack"])

    register("electricblueberry", {
        "behavior": "shoot", "attack_style": "chain_lightning", "targeting": "any_lane", "cost": 150, "recharge": 12.0,
        "interval": 4.5, "attack_damage": 1800.0, "chain_count": 1, "chain_radius_px": 180.0,
        "attack_vfx": {"vfx_actor": vfx("vfx_blueberry_cloud"), "scale": 0.46, "duration": 0.75},
        "hit_vfx": vfx("vfx_lightning_hit"),
    }, ["Attack"], ["cloud", "spark"])

    register("electriccurrant", {
        "behavior": "shoot", "attack_style": "chain_lightning", "targeting": "area_3x3", "cost": 150, "recharge": 7.5,
        "interval": 1.3, "attack_damage": 28.0, "chain_count": 3, "chain_radius_px": 180.0,
        "attack_vfx": {"vfx_actor": vfx("vfx_currant_ground"), "scale": 0.42, "duration": 0.45},
        "hit_vfx": vfx("vfx_lightning_hit"),
    }, ["AttackStart"], ["shoot"])

    register("phatbeet", {
        "behavior": "shoot", "attack_style": "radial_aoe", "targeting": "area_3x3", "cost": 150, "recharge": 5.0,
        "interval": 1.65, "attack_damage": 30.0, "range_cells": 1.65, "row_span": 1,
        "attack_vfx": {"vfx_actor": vfx("vfx_phatbeet_wave"), "scale": 0.52, "offset": [0.0, -34.0]},
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    }, ["Attack"], ["attack"])

    register("phatbeet_rhythm", {
        "behavior": "shoot", "attack_style": "radial_aoe", "targeting": "area_3x3", "cost": 150, "recharge": 5.0,
        "interval": 1.45, "attack_damage": 35.0, "range_cells": 1.65, "row_span": 1,
        "attack_vfx": {"vfx_actor": vfx("vfx_phatbeet_wave"), "scale": 0.54, "offset": [0.0, -34.0]},
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    }, ["Attack"], ["attack"])

    register("ghostpepper", {
        "behavior": "shoot", "attack_style": "radial_aoe", "targeting": "area_3x3", "cost": 75, "recharge": 10.0,
        "interval": 1.2, "attack_damage": 65.0, "range_cells": 2.2, "row_span": 1, "damage_type": "fire",
        "attack_vfx": {"vfx_actor": vfx("vfx_ghostpepper_fog"), "scale": 0.48, "offset": [0.0, -40.0], "duration": 0.65},
    }, ["AttackStart0", "AttackStart1"], ["ghost"])

    register("vamporcini", {
        "behavior": "shoot", "attack_style": "radial_aoe", "targeting": "area_3x3", "cost": 100, "recharge": 10.0,
        "interval": 2.0, "attack_damage": 40.0, "range_cells": 1.8, "row_span": 1, "lifesteal_heal": 45.0,
        "attack_vfx": {"vfx_actor": vfx("vfx_vamporcini_bats"), "scale": 0.48, "offset": [0.0, -42.0], "duration": 0.7},
    }, ["AbsorbStart"], ["absorbStart"])

    register("witchhazel", {
        "behavior": "shoot", "attack_style": "chain_lightning", "targeting": "any_lane", "cost": 200, "recharge": 12.0,
        "interval": 4.0, "attack_damage": 1200.0, "chain_count": 1, "chain_radius_px": 180.0,
        "hit_vfx": vfx("vfx_witchhazel_hit"),
    }, ["Attack"], ["magic"])

    register("caulipower", {
        "behavior": "shoot", "attack_style": "charm_bolt", "targeting": "any_lane", "cost": 250, "recharge": 15.0,
        "interval": 5.5,
        "projectile": {
            "vfx_actor": vfx("prj_caulipower"), "motion": "homing", "speed": 360.0,
            "scale": auto_scale("prj_caulipower", 44.0, "max"), "hit_radius": 30.0, "despawn_x": 1400.0,
            "charm_on_hit": True,
        },
    }, ["Attack"], ["attack"])

    register("grimrose", {
        "behavior": "shoot", "attack_style": "drag_swallow", "targeting": "any_lane", "cost": 75, "recharge": 10.0,
        "interval": 3.0, "max_uses": 3,
        "attack_vfx": {"vfx_actor": vfx("vfx_grimrose_beam"), "scale": 0.50, "duration": 0.8},
    }, ["AttackStart"], ["attackLP"])

    register("tanglekelp", {
        "behavior": "shoot", "attack_style": "drag_swallow", "targeting": "melee", "cost": 25, "recharge": 10.0,
        "interval": 1.5, "front_range_px": 115.0, "max_uses": 1,
        "attack_vfx": {"vfx_actor": vfx("vfx_tanglekelp_hands"), "scale": 0.48, "duration": 0.75},
    }, ["Dive"], ["kelp", "dive"])

    # =========================================================================
    # 5. MELEE, CHOMP / SWALLOW, SQUASH, KNOCKBACK, SPIKES, HEALERS
    # =========================================================================
    register("bonkchoy", {
        "behavior": "shoot", "attack_style": "melee", "targeting": "melee", "cost": 150, "recharge": 5.0,
        "interval": 0.45, "attack_damage": 22.0, "front_range_px": 135.0, "back_range_px": 115.0,
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    }, ["Attack"], ["attackGoal"])

    register("wasabiwhip", {
        "behavior": "shoot", "attack_style": "melee", "targeting": "melee", "cost": 150, "recharge": 5.0,
        "interval": 0.72, "attack_damage": 45.0, "front_range_px": 165.0, "back_range_px": 150.0, "damage_type": "fire",
        "hit_vfx": vfx("par_pea_fire_yellow"),
    }, ["AttackR", "AttackL", "AttackB"], ["hit_R", "hit_L"])

    register("parsnip", {
        "behavior": "shoot", "attack_style": "melee", "targeting": "melee", "cost": 150, "recharge": 5.0,
        "interval": 0.65, "attack_damage": 40.0, "front_range_px": 140.0, "melee_cleave": True,
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    }, ["Attack"], ["hit"])

    register("celerystalker", {
        "behavior": "shoot", "attack_style": "melee", "targeting": "melee", "cost": 50, "recharge": 10.0,
        "interval": 0.6, "attack_damage": 70.0, "front_range_px": 125.0, "back_range_px": 110.0,
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    }, ["AttackStart", "AttackLoop"], ["hit"])

    register("chomper", {
        "behavior": "shoot", "attack_style": "chomp", "targeting": "melee", "cost": 150, "recharge": 5.0,
        "interval": 1.0, "front_range_px": 155.0, "chew_duration": 8.0, "chew_clip": "Chewing", "chew_end_clip": "ChewEnd",
    }, ["Attack"], ["chomp"])

    register("pam_chomper", {
        "behavior": "shoot", "attack_style": "chomp", "targeting": "melee", "cost": 150, "recharge": 5.0,
        "interval": 1.0, "front_range_px": 155.0, "chew_duration": 8.0, "chew_clip": "special_idle", "chew_end_clip": "special_end",
    }, ["bite"])

    register("toadstool", {
        "behavior": "shoot", "attack_style": "chomp", "targeting": "melee", "cost": 200, "recharge": 5.0,
        "interval": 1.2, "front_range_px": 225.0, "chew_duration": 7.5, "chew_clip": "Chew", "chew_end_clip": "ChewEnd",
        "chew_finish_action": "produce_sun", "sun_count": 1, "sun_value_mult": 2.0,
    }, ["AttackStart"], ["attack"])

    register("snappea", {
        "behavior": "shoot", "attack_style": "chomp", "targeting": "melee", "cost": 200, "recharge": 5.0,
        "interval": 1.2, "front_range_px": 210.0, "chew_duration": 6.5, "chew_clip": "ChewLoop", "chew_end_clip": "ChewEnd",
        "chew_finish_action": "spit_projectile", "spit_damage": 160.0,
        "spit_projectile": make_straight_prj("prj_pea_primal", 470.0, 42.0, "par_pea_primal", knockback_px=45.0),
    }, ["DiveLoop", "DiveStart"], ["detect", "burrow"])

    register("snappea_mgp", {
        "behavior": "shoot", "attack_style": "chomp", "targeting": "melee", "cost": 550, "recharge": 5.0,
        "interval": 1.0, "front_range_px": 240.0, "chew_duration": 4.5, "chew_clip": "ChewLoop", "chew_end_clip": "ChewEnd",
        "chew_finish_action": "spit_projectile", "spit_damage": 260.0,
        "spit_projectile": make_straight_prj("prj_pea_primal_fire", 500.0, 56.0, "par_pea_fire_yellow", damage_type="fire", splash_radius=85.0),
    }, ["DiveLoop", "DiveStart"], ["detect", "burrow"])

    register("squash", {
        "behavior": "shoot", "attack_style": "squash", "targeting": "melee", "cost": 50, "recharge": 12.0,
        "interval": 0.4, "initial_delay": 0.1, "attack_damage": 1800.0, "front_range_px": 140.0, "back_range_px": 100.0,
    }, ["LookR", "JumpR"], ["judgeTarget", "jump"])

    register("chardguard", {
        "behavior": "shoot", "attack_style": "knockback", "targeting": "melee", "cost": 75, "recharge": 10.0,
        "interval": 1.4, "health": 1500.0, "attack_damage": 25.0, "front_range_px": 108.0, "knockback_px": 220.0, "max_uses": 3,
    }, ["Bounce"], ["bounce"])

    register("springbean", {
        "behavior": "shoot", "attack_style": "knockback", "targeting": "melee", "cost": 50, "recharge": 12.0,
        "interval": 4.5, "attack_damage": 15.0, "front_range_px": 96.0, "knockback_px": 200.0,
    }, ["Bounce"], ["sleep"])

    register("spikeweed", {
        "behavior": "shoot", "attack_style": "spike", "targeting": "ground_tile", "cost": 100, "recharge": 5.0,
        "interval": 0.85, "attack_damage": 15.0, "untargetable_by_bite": True,
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    }, ["Attack"], ["attack"])

    register("spikerock", {
        "behavior": "shoot", "attack_style": "spike", "targeting": "ground_tile", "cost": 250, "recharge": 5.0,
        "interval": 0.8, "attack_damage": 30.0, "health": 900.0, "untargetable_by_bite": True,
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    }, ["Attack"], ["attack"])

    register("iceweed", {
        "behavior": "shoot", "attack_style": "spike", "targeting": "ground_tile", "cost": 150, "recharge": 5.0,
        "interval": 0.85, "attack_damage": 20.0, "damage_type": "ice", "chill_duration": 5.0, "chill_factor": 0.5,
        "untargetable_by_bite": True, "hit_vfx": vfx("vfx_iceweed_hit"),
    }, ["Attack", "_Attack"], ["attack"])

    register("aloe", {
        "behavior": "shoot", "attack_style": "heal_ally", "targeting": "ally_wounded", "cost": 75, "recharge": 7.5,
        "interval": 4.0, "heal_amount": 180.0, "heal_mode": "front",
        "hit_vfx": vfx("vfx_aloe_heal"),
    }, ["HealStart"], ["heal_throw"])

    register("pam_aloe", {
        "behavior": "shoot", "attack_style": "heal_ally", "targeting": "ally_wounded", "cost": 75, "recharge": 7.5,
        "interval": 4.0, "heal_amount": 180.0, "heal_mode": "front",
        "hit_vfx": vfx("vfx_aloe_heal"),
    }, ["attack"])

    register("peach", {
        "behavior": "shoot", "attack_style": "heal_ally", "targeting": "ally_wounded", "cost": 125, "recharge": 7.5,
        "interval": 4.5, "heal_amount": 140.0, "heal_mode": "area_3x3",
        "hit_vfx": vfx("vfx_aloe_heal"),
    }, ["Heal"], ["heal"])

    # =========================================================================
    # 6. INSTANT EXPLOSIVES, ARMED MINES, LANE WAVES, STATUS & UTILITY
    # =========================================================================
    register("cherry_bomb", {
        "behavior": "instant", "trigger": "immediate", "cost": 150, "recharge": 20.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.65,
        "instant_damage": 1800.0, "damage_type": "explosion",
        "instant_vfx": {"vfx_actor": vfx("vfx_cherry_explode"), "scale": 0.44, "offset": [0.0, -34.0]},
    }, ["Attack"], ["explode"])

    register("grapeshot", {
        "behavior": "instant", "trigger": "immediate", "cost": 150, "recharge": 20.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.65,
        "instant_damage": 1800.0, "damage_type": "explosion",
        "instant_vfx": {"vfx_actor": vfx("vfx_grapeshot_explode"), "scale": 0.44, "offset": [0.0, -34.0]},
        "scatter_projectile": {
            "count": 8, "damage": 200.0, "vfx_actor": vfx("prj_grapeshot"), "motion": "straight",
            "speed": 460.0, "scale": auto_scale("prj_grapeshot", 34.0, "max"), "hit_radius": 28.0,
            "despawn_x": 1400.0, "damage_type": "explosion", "impact_vfx": vfx("par_dusk"), "impact_scale": 0.36,
        },
    }, ["Attack"], ["explode"])

    register("doomshroom", {
        "behavior": "instant", "trigger": "immediate", "cost": 200, "recharge": 25.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 2, "effect_range_cells": 2.8,
        "instant_damage": 2700.0, "damage_type": "explosion",
        "instant_vfx": {"vfx_actor": vfx("vfx_doom_explode"), "scale": 0.58, "offset": [0.0, -40.0]},
    }, ["Attack"], ["explode"])

    register("atombomb", {
        "behavior": "instant", "trigger": "immediate", "cost": 150, "recharge": 20.0, "initial_delay": 0.2,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.8,
        "instant_damage": 1800.0, "damage_type": "explosion",
        "instant_vfx": {"vfx_actor": vfx("vfx_atombomb_explode"), "scale": 0.50, "offset": [0.0, -36.0]},
    }, [])

    register("jalapeno", {
        "behavior": "instant", "trigger": "immediate", "cost": 125, "recharge": 20.0, "initial_delay": 0.05,
        "area_mode": "lane", "instant_damage": 1800.0, "damage_type": "fire",
        "instant_vfx": {"vfx_actor": vfx("vfx_snapdragon_ground"), "scale": 0.32, "fill_lane": True, "fill_lane_step": 2, "duration": 0.72, "fade_out": 0.22, "offset_y": -10.0},
    }, ["Attack"], ["explode"])

    register("chillypepper", {
        "behavior": "instant", "trigger": "immediate", "cost": 125, "recharge": 20.0, "initial_delay": 0.05,
        "area_mode": "lane", "instant_damage": 1200.0, "damage_type": "ice", "freeze_duration": 5.0, "chill_duration": 10.0,
        "instant_vfx": {"vfx_actor": vfx("vfx_chilly_strong"), "scale": 0.42, "fill_lane": True, "offset_y": -28.0},
    }, ["Attack"], ["explode"])

    register("potatomine", {
        "behavior": "instant", "trigger": "armed_proximity", "cost": 25, "recharge": 15.0,
        "arm_time": 6.0, "unarmed_clip": "Idle_Baby", "arm_clip": "Grow",
        "trigger_range_px": 56.0, "trigger_row_span": 0,
        "area_mode": "radius", "effect_row_span": 0, "effect_range_cells": 1.0,
        "instant_damage": 1800.0, "damage_type": "explosion", "free_on_trigger": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_potato_spudow"), "scale": 0.56, "offset": [0.0, -18.0]},
    }, ["Charging"], ["explode"])

    register("primalpotatomine", {
        "behavior": "instant", "trigger": "armed_proximity", "cost": 50, "recharge": 15.0,
        "arm_time": 2.5, "unarmed_clip": "Idle_Baby", "arm_clip": "Grow",
        "trigger_range_px": 64.0, "trigger_row_span": 0,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.75,
        "instant_damage": 2400.0, "damage_type": "explosion", "free_on_trigger": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_primal_potato_spudow"), "scale": 0.62, "offset": [0.0, -18.0]},
    }, ["Charging"], ["explode"])

    register("escaperoot", {
        "behavior": "instant", "trigger": "proximity", "cost": 50, "recharge": 12.0,
        "trigger_range_px": 62.0, "trigger_row_span": 0,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.5,
        "instant_damage": 1800.0, "damage_type": "explosion", "free_on_trigger": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_potato_spudow"), "scale": 0.56, "offset": [0.0, -18.0]},
    }, ["Ready_Start"])

    register("lavaguava", {
        "behavior": "instant", "trigger": "proximity", "cost": 75, "recharge": 15.0,
        "trigger_range_px": 88.0, "trigger_row_span": 0,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.3,
        "instant_damage": 650.0, "damage_type": "fire", "free_on_trigger": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_cherry_explode"), "scale": 0.34, "offset": [0.0, -28.0]},
        "tile_liquid": {"vfx_actor": vfx("tile_lava"), "duration": 9.0, "scale": 0.38, "dps": 65.0, "damage_type": "fire"},
    }, [])

    register("iceburg", {
        "behavior": "instant", "trigger": "proximity", "cost": 0, "recharge": 15.0,
        "trigger_range_px": 56.0, "trigger_row_span": 0,
        "area_mode": "radius", "effect_row_span": 0, "effect_range_cells": 0.9,
        "instant_damage": 20.0, "damage_type": "ice", "freeze_duration": 8.0, "chill_duration": 12.0, "free_on_trigger": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_ice_glitter"), "scale": 0.65, "offset": [0.0, -26.0]},
    }, [])

    register("icebloom", {
        "behavior": "instant", "trigger": "immediate", "cost": 200, "recharge": 15.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 2.0,
        "instant_damage": 260.0, "damage_type": "ice", "freeze_duration": 7.0, "chill_duration": 12.0,
        "instant_vfx": {"vfx_actor": vfx("vfx_icebloom_burst"), "scale": 0.56, "offset": [0.0, -34.0]},
    }, ["Attack"], ["explode"])

    register("glaciershroom", {
        "behavior": "instant", "trigger": "immediate", "cost": 150, "recharge": 20.0, "initial_delay": 0.05,
        "area_mode": "board", "instant_damage": 120.0, "damage_type": "ice", "freeze_duration": 6.5, "chill_duration": 12.0,
        "instant_vfx": {"vfx_actor": vfx("vfx_glacier_splat"), "scale": 0.56, "offset": [0.0, -36.0]},
    }, ["Freeze"], ["Freeze"])

    register("stallia", {
        "behavior": "instant", "trigger": "proximity", "cost": 0, "recharge": 15.0,
        "trigger_range_px": 76.0, "trigger_row_span": 1,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.65,
        "instant_damage": 0.0, "chill_duration": 11.0, "chill_factor": 0.5, "free_on_trigger": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_stallia_slow"), "scale": 0.62, "offset": [0.0, -34.0]},
    }, [])

    register("stunion", {
        "behavior": "instant", "trigger": "proximity", "cost": 25, "recharge": 15.0,
        "trigger_range_px": 115.0, "trigger_row_span": 0,
        "area_mode": "radius", "effect_row_span": 0, "effect_range_cells": 2.1,
        "instant_damage": 20.0, "stun_duration": 8.0, "poison_duration": 6.0, "poison_dps": 22.0,
        "instant_vfx": {"vfx_actor": vfx("vfx_stunion_gas"), "scale": 0.48, "offset": [58.0, -36.0]},
    }, ["Attack"], ["judge"])

    register("hurrikale", {
        "behavior": "instant", "trigger": "immediate", "cost": 100, "recharge": 15.0, "initial_delay": 0.05,
        "area_mode": "lane", "instant_damage": 10.0, "damage_type": "ice",
        "chill_duration": 8.0, "chill_factor": 0.5, "knockback_px": 320.0, "knockback_leap": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_hurrikale_wind"), "scale_x": 0.36, "scale_y": 0.42, "offset": [260.0, -30.0]},
    }, ["Attack"], ["push"])

    register("blover", {
        "behavior": "instant", "trigger": "immediate", "cost": 50, "recharge": 5.0, "initial_delay": 0.05,
        "area_mode": "board", "blow_flying": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_blover_wind"), "scale": 0.55, "offset": [120.0, -40.0], "duration": 0.8},
    }, ["BlowStart"], ["blowStart"])

    register("thymewarp", {
        "behavior": "instant", "trigger": "immediate", "cost": 100, "recharge": 25.0, "initial_delay": 0.05,
        "area_mode": "board", "warp_back": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_thymewarp_par"), "scale": 0.58, "offset": [0.0, -40.0]},
    }, ["Play"])

    register("shrinkingviolet", {
        "behavior": "instant", "trigger": "immediate", "cost": 50, "recharge": 15.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.85,
        "shrink_scale": 0.62,
        "instant_vfx": {"vfx_actor": vfx("vfx_shrink_par"), "scale": 0.58, "offset": [0.0, -34.0]},
    }, ["Attack"], ["shrink"])

    register("empea", {
        "behavior": "instant", "trigger": "immediate", "cost": 25, "recharge": 15.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 2.2,
        "instant_damage": 60.0, "damage_type": "electric", "stun_duration": 8.0, "shock_tint": 0.4,
        "instant_vfx": {"vfx_actor": vfx("vfx_lightning_hit"), "scale": 0.72, "offset": [0.0, -36.0]},
    }, ["Attack"], ["explode"])

    register("solartomato", {
        "behavior": "instant", "trigger": "immediate", "cost": 100, "recharge": 15.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.85,
        "stun_duration": 6.5, "sun_per_hit": 50,
        "instant_vfx": {"vfx_actor": vfx("vfx_solartomato_splat"), "scale": 0.56, "offset": [0.0, -36.0]},
    }, ["Attack"], ["explode"])

    register("loquat", {
        "behavior": "instant", "trigger": "immediate", "cost": 100, "recharge": 12.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 2.0,
        "instant_damage": 120.0, "stun_duration": 3.0, "knockback_px": 140.0, "knockback_leap": True,
        "instant_vfx": {"vfx_actor": vfx("vfx_hurrikale_wind"), "scale": 0.32, "offset": [60.0, -30.0]},
    }, ["Attack"])

    register("noctarine", {
        "behavior": "instant", "trigger": "immediate", "cost": 150, "recharge": 15.0, "initial_delay": 0.05,
        "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.8,
        "instant_damage": 160.0, "poison_duration": 8.0, "poison_dps": 38.0,
        "instant_vfx": {"vfx_actor": vfx("vfx_shadowshroom_par"), "scale": 0.68, "offset": [0.0, -32.0]},
    }, ["Attack"])

    register("gumnut", {
        "behavior": "instant", "trigger": "proximity", "cost": 125, "recharge": 12.0,
        "trigger_range_px": 96.0, "trigger_row_span": 0,
        "area_mode": "radius", "effect_row_span": 0, "effect_range_cells": 1.4,
        "stun_duration": 7.0, "free_on_trigger": True,
        "instant_vfx": {"vfx_actor": vfx("par_pea_goo"), "scale": 0.56, "offset": [0.0, -32.0]},
    }, [])

    # =========================================================================
    # 7. POWER MINT PLANT CARDS (signature instant bursts when planted as cards)
    # =========================================================================
    mint_cards = {
        "bombardmint": {"area_mode": "radius", "effect_row_span": 2, "effect_range_cells": 2.6, "instant_damage": 1800.0, "damage_type": "explosion", "instant_vfx": {"vfx_actor": vfx("vfx_cherry_explode"), "scale": 0.54, "offset": [0.0, -36.0]}},
        "peppermint": {"area_mode": "lane", "instant_damage": 1200.0, "damage_type": "fire", "instant_vfx": {"vfx_actor": vfx("vfx_snapdragon_ground"), "scale": 0.34, "fill_lane": True, "duration": 0.7, "fade_out": 0.2, "offset_y": -10.0}},
        "wintermint": {"area_mode": "board", "instant_damage": 160.0, "damage_type": "ice", "freeze_duration": 5.5, "chill_duration": 10.0, "instant_vfx": {"vfx_actor": vfx("vfx_icebloom_burst"), "scale": 0.60, "offset": [0.0, -36.0]}},
        "filamint": {"area_mode": "board", "instant_damage": 400.0, "damage_type": "electric", "shock_tint": 0.35, "instant_vfx": {"vfx_actor": vfx("vfx_lightning_hit"), "scale": 0.72, "offset": [0.0, -36.0]}},
        "ailmint": {"area_mode": "board", "instant_damage": 60.0, "poison_duration": 10.0, "poison_dps": 42.0, "instant_vfx": {"vfx_actor": vfx("vfx_shadowshroom_par"), "scale": 0.72, "offset": [0.0, -36.0]}},
        "containmint": {"area_mode": "board", "stun_duration": 5.5, "chill_duration": 8.0, "instant_vfx": {"vfx_actor": vfx("vfx_stunion_gas"), "scale": 0.55, "offset": [0.0, -36.0]}},
        "concealmint": {"area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 2.2, "instant_damage": 2400.0, "damage_type": "swallow", "instant_vfx": {"vfx_actor": vfx("vfx_grimrose_beam"), "scale": 0.62, "offset": [0.0, -30.0], "duration": 0.75}},
        "enchantmint": {"area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 2.0, "instant_damage": 120.0, "stun_duration": 4.0, "instant_vfx": {"vfx_actor": vfx("vfx_witchhazel_hit"), "scale": 0.62, "offset": [0.0, -34.0]}},
        "enforcemint": {"area_mode": "radius", "effect_row_span": 2, "effect_range_cells": 2.4, "shrink_scale": 0.62, "instant_vfx": {"vfx_actor": vfx("vfx_shrink_par"), "scale": 0.65, "offset": [0.0, -34.0]}},
        "enlightenmint": {"area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.8, "stun_duration": 3.0, "sun_burst": 3, "instant_vfx": {"vfx_actor": vfx("vfx_solartomato_splat"), "scale": 0.56, "offset": [0.0, -34.0]}},
        "reinforcemint": {"area_mode": "board", "knockback_px": 240.0, "knockback_leap": True, "instant_vfx": {"vfx_actor": vfx("vfx_blover_wind"), "scale": 0.58, "offset": [90.0, -36.0], "duration": 0.75}},
        "spearmint": {"area_mode": "lane", "instant_damage": 500.0, "damage_type": "crush", "instant_vfx": {"vfx_actor": vfx("vfx_iceweed_saw"), "scale": 0.52, "fill_lane": True, "duration": 0.45, "offset_y": -24.0}},
        "appeasemint": {"area_mode": "lane", "instant_damage": 0.0, "scatter_projectile": dict(make_straight_prj("prj_pea", 540.0, 32.0, "par_pea"), count=5, damage=75.0)},
        "armamint": {"area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 2.2, "instant_damage": 800.0, "damage_type": "explosion", "stun_duration": 3.5, "instant_vfx": {"vfx_actor": vfx("par_banana"), "scale": 0.65, "offset": [0.0, -34.0]}},
    }
    for mkind, mcfg in mint_cards.items():
        register(mkind, dict({"behavior": "instant", "trigger": "immediate", "cost": 0, "recharge": 20.0, "initial_delay": 0.15}, **mcfg), [])

    # =========================================================================
    # 8. BLOCKERS, REACTIVE PLANTS, TORCHWOOD
    # =========================================================================
    register("torchwood", {
        "behavior": "block", "cost": 175, "recharge": 5.0, "health": 1200.0,
        "ignite_peas": True, "thorns_damage": 28.0, "thorns_context": {"damage_type": "fire"},
        "hit_vfx": vfx("par_pea_fire_yellow"),
        "ambient_vfx": {"vfx_actor": vfx("vfx_torchwood_yellow"), "scale": 0.40, "offset": [0.0, -68.0]},
        "on_death_effect": {
            "area_mode": "lane", "instant_damage": 1200.0, "damage_type": "fire",
            "instant_vfx": {"vfx_actor": vfx("vfx_snapdragon_ground"), "scale": 0.34, "fill_lane": True, "duration": 0.65, "fade_out": 0.2, "offset_y": -10.0},
        },
    })

    register("library_wallnut", {"behavior": "block", "cost": 50, "recharge": 15.0, "health": 4000.0})
    register("tallnut", {"behavior": "block", "cost": 125, "recharge": 15.0, "health": 8000.0})
    register("primalwallnut", {"behavior": "block", "cost": 75, "recharge": 5.0, "health": 4500.0})
    register("holonut", {"behavior": "block", "cost": 75, "recharge": 15.0, "health": 2000.0, "regen_hps": 120.0})
    register("pumpkin", {"behavior": "block", "cost": 150, "recharge": 15.0, "health": 4000.0})
    register("sweetpotato", {"behavior": "block", "cost": 150, "recharge": 15.0, "health": 4000.0})
    register("turnip", {"behavior": "block", "cost": 100, "recharge": 10.0, "health": 3200.0})
    register("bamboobusket", {"behavior": "block", "cost": 125, "recharge": 10.0, "health": 3200.0})
    register("umbrellaleaf", {"behavior": "block", "cost": 100, "recharge": 7.5, "health": 1500.0})
    register("pineapple", {"behavior": "block", "cost": 100, "recharge": 10.0, "health": 2800.0, "thorns_damage": 20.0})
    register("hollybarrierleaf", {"behavior": "block", "cost": 50, "recharge": 5.0, "health": 1200.0, "thorns_damage": 25.0})
    register("hollybarrierleafplantfood", {"behavior": "block", "cost": 75, "recharge": 5.0, "health": 2200.0, "thorns_damage": 40.0})

    register("endurian", {
        "behavior": "block", "cost": 100, "recharge": 15.0, "health": 3000.0, "thorns_damage": 35.0,
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    })
    register("murkadamia", {
        "behavior": "block", "cost": 100, "recharge": 15.0, "health": 3500.0, "thorns_damage": 35.0,
        "hit_vfx": vfx("par_dusk"),
    })
    register("lychee", {
        "behavior": "block", "cost": 125, "recharge": 12.0, "health": 3200.0, "thorns_damage": 32.0,
        "hit_vfx": vfx("vfx_phatbeet_hit"),
    })
    register("mirrornut", {
        "behavior": "block", "cost": 125, "recharge": 12.0, "health": 3600.0, "thorns_damage": 38.0,
        "thorns_context": {"damage_type": "electric"}, "hit_vfx": vfx("par_mag_grass"),
    })

    register("peanut", {
        "behavior": "block", "also_shoot": True, "cost": 150, "recharge": 5.0, "health": 3500.0,
        "interval": 1.45, "projectile_damage": 20.0, "burst_count": 2, "burst_interval": 0.14,
        "projectile": make_straight_prj("prj_pea", 430.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["Shoot00", "Shoot01", "Shoot10"], ["Shoot"])

    register("explodeonut", {
        "behavior": "block", "cost": 50, "recharge": 10.0, "health": 3500.0,
        "on_death_effect": {
            "area_mode": "radius", "effect_row_span": 1, "effect_range_cells": 1.75,
            "instant_damage": 1800.0, "damage_type": "explosion",
            "instant_vfx": {"vfx_actor": vfx("vfx_cherry_explode"), "scale": 0.44, "offset": [0.0, -34.0]},
        },
    })

    register("hotdate", {
        "behavior": "block", "cost": 175, "recharge": 15.0, "health": 3500.0,
        "on_death_effect": {
            "area_mode": "lane", "instant_damage": 1800.0, "damage_type": "fire",
            "instant_vfx": {"vfx_actor": vfx("vfx_snapdragon_ground"), "scale": 0.34, "fill_lane": True, "duration": 0.7, "fade_out": 0.2, "offset_y": -10.0},
        },
    })

    register("garlic", {
        "behavior": "block", "cost": 50, "recharge": 7.5, "health": 600.0, "divert_lane_on_bite": True,
    })
    register("hypnoshroom", {
        "behavior": "block", "cost": 125, "recharge": 15.0, "health": 150.0, "charm_on_bite": True,
    })
    register("shadowshroom", {
        "behavior": "block", "cost": 50, "recharge": 10.0, "health": 150.0, "poison_on_bite": True,
        "poison_duration": 14.0, "poison_dps": 55.0,
    })
    register("chilibean", {
        "behavior": "block", "cost": 50, "recharge": 15.0, "health": 150.0, "fart_stun_on_bite": True, "stun_duration": 4.5,
    })

    # =========================================================================
    # 9. SUN PRODUCERS & COLORFUL MARIGOLDS
    # =========================================================================
    register("library_sunflower", {"behavior": "sun", "cost": 50, "recharge": 5.0, "interval": 10.0, "sun_count": 1}, ["Produce"], ["Produce"])
    register("twinsunflower", {"behavior": "sun", "cost": 125, "recharge": 10.0, "interval": 11.0, "sun_count": 2}, ["Produce"], ["Produce"])
    register("primalsunflower", {"behavior": "sun", "cost": 75, "recharge": 5.0, "interval": 10.0, "sun_count": 1, "sun_value_mult": 1.5}, ["Produce"], ["Produce"])
    register("moonflower", {"behavior": "sun", "cost": 50, "recharge": 5.0, "interval": 10.0, "sun_count": 1, "sun_value_mult": 1.5}, ["Produce"], ["Produce"])
    register("shinevine", {"behavior": "sun", "cost": 75, "recharge": 5.0, "interval": 11.0, "sun_count": 1, "sun_value_mult": 1.5}, ["Produce"], ["produce"])
    register("solarsage", {"behavior": "sun", "cost": 0, "recharge": 12.0, "interval": 6.5, "sun_count": 1}, ["Attack"], ["produce"])
    register("goldbloom", {"behavior": "sun", "cost": 0, "recharge": 30.0, "interval": 0.4, "initial_delay": 0.05, "sun_count": 3, "sun_value_mult": 1.5, "burst_once": True}, ["Attack"], ["produce0", "produce1", "produce2"])
    register("sunshroom", {
        "behavior": "sun", "cost": 25, "recharge": 5.0, "interval": 9.5, "sun_count": 1,
        "grow_clip": "Grow",
        "grow_stages": [
            {"idle_clip": "Idle_Small", "sun_mult": 0.5, "duration": 10.0},
            {"idle_clip": "Idle_Mid", "sun_mult": 1.0, "duration": 12.0},
            {"idle_clip": "Idle", "sun_mult": 1.5, "duration": 999.0},
        ],
    }, ["Produce", "Produce_Mid", "Produce_Small"], ["Produce"])

    # Colorful Marigolds!
    register("marigold", {"behavior": "sun", "cost": 50, "recharge": 7.5, "interval": 10.0, "sun_count": 1}, ["Produce"], ["Produce"])
    register("marigold_yellow", {"behavior": "sun", "cost": 75, "recharge": 7.5, "interval": 9.0, "sun_count": 2}, ["Produce"], ["Produce"])
    register("marigold_green", {
        "behavior": "shoot", "cost": 100, "recharge": 5.0, "interval": 1.45, "projectile_damage": 22.0,
        "projectile": make_straight_prj("prj_pea", 435.0, 28.0, "par_pea", ignite_by_torchwood=True),
    }, ["Attack", "Produce"])
    register("marigold_blue", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 1.5, "projectile_damage": 24.0,
        "projectile": make_straight_prj("prj_pea_snow", 425.0, 30.0, "par_pea_snow", damage_type="ice", chill_duration=6.0, chill_factor=0.5),
    }, ["Attack", "Produce"])
    register("marigold_red", {
        "behavior": "shoot", "cost": 175, "recharge": 5.0, "interval": 1.5, "projectile_damage": 40.0,
        "projectile": make_straight_prj("prj_pea_fire_yellow", 435.0, 56.0, "par_pea_fire_yellow", damage_type="fire", splash_radius=58.0),
    }, ["Attack", "Produce"])
    register("marigold_purple", {
        "behavior": "shoot", "cost": 150, "recharge": 5.0, "interval": 1.55, "projectile_damage": 25.0,
        "projectile": make_straight_prj("prj_pea_goo", 420.0, 34.0, "par_pea_goo", poison_duration=6.5, poison_dps=30.0),
    }, ["Attack", "Produce"])
    register("marigold_orange", {
        "behavior": "shoot", "cost": 225, "recharge": 7.5, "interval": 2.4, "projectile_damage": 90.0,
        "projectile": make_lob_prj("prj_pepper", 360.0, 44.0, "par_pepper", damage_type="explosion", splash_radius=105.0, splash_damage=50.0),
    }, ["Attack", "Produce"])
    register("marigold_pink", {
        "behavior": "shoot", "cost": 200, "recharge": 5.0, "interval": 1.5, "projectile_damage": 32.0, "targeting": "any_lane",
        "projectile": {"vfx_actor": vfx("prj_pinkstar"), "motion": "homing", "speed": 430.0, "scale": auto_scale("prj_pinkstar", 36.0, "max"), "hit_radius": 28.0, "despawn_x": 1400.0, "impact_vfx": vfx("par_star"), "impact_scale": 0.42},
    }, ["Attack", "Produce"])

    return out


VFX_MANIFEST = load_json(VFX_MANIFEST_PATH)


def main():
    actor_lib = load_json(ACTOR_LIBRARY_PATH)
    pam_lib = load_json(PAM_LIBRARY_PATH)
    all_plants = {}
    all_plants.update(actor_lib.get("plants", {}))
    all_plants.update(pam_lib.get("plants", {}))

    clip_info = {}
    for kind, pdef in all_plants.items():
        if kind.startswith("animation_") and kind.endswith("dis"):
            continue
        clip_info[kind] = inspect_plant_clips(pdef)

    plant_combat = build_plant_specs(all_plants, clip_info)

    combat_data = load_json(COMBAT_CATALOG_PATH) if COMBAT_CATALOG_PATH.exists() else {"schema_version": 1, "plants": {}, "zombies": {}}
    combat_data["schema_version"] = 1
    combat_data["plants"] = dict(sorted(plant_combat.items()))

    with open(COMBAT_CATALOG_PATH, "w", encoding="utf-8") as f:
        json.dump(combat_data, f, ensure_ascii=False, indent=2)
        f.write("\n")

    # Summary stats
    from collections import Counter
    beh_counts = Counter(v.get("behavior") for v in plant_combat.values())
    style_counts = Counter(v.get("attack_style", v.get("behavior")) for v in plant_combat.values())
    motion_counts = Counter(v.get("projectile", {}).get("motion") for v in plant_combat.values() if "projectile" in v)
    print(f"Generated plant combat overrides: {len(plant_combat)} plants (preserved {len(combat_data['zombies'])} zombies).")
    print("By behavior:", dict(beh_counts))
    print("By attack_style/role:", dict(style_counts))
    print("By projectile motion:", dict(motion_counts))


if __name__ == "__main__":
    main()
