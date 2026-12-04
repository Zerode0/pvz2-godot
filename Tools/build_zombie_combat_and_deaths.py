"""Generate source-verified zombie combat actions (actor_combat.json) and ash/shock death responses (actor_death_responses.json).
Reads compiled sampled rigs, ZombieProps.json, and PVZGE prefab AshPAR references; emits schema v1 catalogs.
Run: python -X utf8 Tools/build_zombie_combat_and_deaths.py
"""
from __future__ import annotations

import gzip
import json
import pathlib
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parent.parent
GODOT = ROOT / "GodotPamDemo"
PVZGE_ACTORS = ROOT / "reference/pam-resources/pvzge-actors-462f116"
PVZGE_RES = ROOT / "reference/research/pvzge_web-readonly/docs/assets/resources"

BASE64_KEYS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
BASE64_VALUES = {c: i for i, c in enumerate(BASE64_KEYS)}

ASH_UUID_TO_KEY = {
    "73XrRHZC9GcqinJADS3Y1Z": "ash_normal",
    "56sI+za6lJLKh0pzQoadr8": "ash_tough",
    "62Igpj79dLVJGyRIALRYLI": "ash_imp",
    "de5CnVJIhL8p43m3voc2Os": "ash_gargantuar",
    "feEU3ziBZIQZealhIg0ZQd": "ash_allstar",
    "a8bg7AzQ5N4pR711A/Z8tf": "ash_balloon",
    "ca9FfZPP9BTLHiQtGoi/lf": "ash_sportz_balloon",
    "f8xc3wX4dPCZ8V35LalyJS": "ash_bug",
    "2fd4OcDjNJ04IvzbY2Kb6l": "ash_chicken",
    "d9QkOd5c9PS71UT4WNiD7G": "ash_chicken_pumpkin",
    "f0dPuPn7FHHKxYlI/x7JYo": "ash_turkey",
    "eevAd6ZspOYqzDAvDaC6dz": "ash_jane",
    "1cxiW6I69APpxfImoJcI4a": "ash_parrot",
    "f5UnghfNlJrbn5qNC0BO/W": "ash_pelican",
    "b2PXAJ/upCqpXMHZZ7JKb+": "ash_seagull",
    "dcHlPUhnVAlbLTlLprrGEU": "ash_weasel",
}

# Explicit disambiguation when a PVZGE pack bundles a summoner/carrier zombie alongside its minion's AshPAR.
ZOMBIE_ASH_OVERRIDES = {
    "modern_balloon": "ash_balloon",
    "sportzball_balloon": "ash_sportz_balloon",
    "chicken": "ash_chicken",
    "chicken_pumpkin": "ash_chicken_pumpkin",
    "chicken_farmer": "ash_normal",
    "foodfight_turkey": "ash_turkey",
    "foodfight_gobbler_king": "ash_normal",
    "iceage_weasel": "ash_weasel",
    "lostcity_jane": "ash_jane",
    "modern_allstar": "ash_allstar",
    "pirate_captain_parrot": "ash_parrot",
    "pelican": "ash_pelican",
    "seagull": "ash_seagull",
}


def decompress_uuid(s: str) -> str:
    if "@" in s:
        base, suffix = s.split("@", 1)
        return decompress_uuid(base) + "@" + suffix
    if len(s) != 22:
        return s
    hex_chars = [s[0], s[1]]
    for i in range(2, 22, 2):
        lhs = BASE64_VALUES[s[i]]
        rhs = BASE64_VALUES[s[i + 1]]
        hex_chars.append(f"{lhs >> 2:x}")
        hex_chars.append(f"{((lhs & 3) << 2) | (rhs >> 4):x}")
        hex_chars.append(f"{rhs & 0xf:x}")
    h = "".join(hex_chars)
    return f"{h[:8]}-{h[8:12]}-{h[12:16]}-{h[16:20]}-{h[20:]}"


def build_prefab_ash_map() -> dict[str, list[str]]:
    cfg = json.loads((PVZGE_RES / "config.json").read_text("utf-8"))
    uuids = cfg.get("uuids", [])
    packs = cfg.get("packs", {})
    paths = cfg.get("paths", {})

    uidx_to_packs: dict[int, list[str]] = {}
    for pid, idxs in packs.items():
        for i in idxs:
            uidx_to_packs.setdefault(i, []).append(pid)

    json_cache: dict[pathlib.Path, list] = {}

    def read_json(p: pathlib.Path) -> list:
        if p not in json_cache:
            json_cache[p] = json.loads(p.read_text("utf-8"))
        return json_cache[p]

    prefab_map: dict[str, list[str]] = {}
    for k, v in paths.items():
        p_str = v[0] if isinstance(v, list) else str(v)
        if not p_str.startswith("zombies/"):
            continue
        u_idx = int(k)
        hits: set[str] = set()
        du = decompress_uuid(uuids[u_idx])
        sf = PVZGE_RES / "import" / du[:2] / f"{du}.json"
        if sf.exists():
            d = read_json(sf)
            for u in d[1]:
                if u in ASH_UUID_TO_KEY:
                    hits.add(ASH_UUID_TO_KEY[u])
        for pid in uidx_to_packs.get(u_idx, []):
            pf = PVZGE_RES / "import" / pid[:2] / f"{pid}.json"
            if pf.exists():
                d = read_json(pf)
                for u in d[1]:
                    if u in ASH_UUID_TO_KEY:
                        hits.add(ASH_UUID_TO_KEY[u])
                for idx2 in packs[pid]:
                    if uuids[idx2] in ASH_UUID_TO_KEY:
                        hits.add(ASH_UUID_TO_KEY[uuids[idx2]])
        prefab_map[p_str.lower()] = sorted(hits)
    return prefab_map


def make_ash_responses(ash_key: str, sky: bool = False) -> dict:
    anim_path = f"res://assets/death_effects/actors/{ash_key}.json"
    ash_clip = "PlaySky" if sky else "PlayFloor"
    fire_resp = {
        "mode": "replace",
        "animation": anim_path,
        "clips": [ash_clip],
        "advance_commands": {ash_clip: "die"},
        "scale_to_unit_height": True,
        "fade_duration": 0.3,
    }
    electric_resp = {
        "mode": "replace",
        "animation": anim_path,
        "clips": ["Shock", ash_clip],
        "advance_commands": {"Shock": "ash", ash_clip: "die"},
        "scale_to_unit_height": True,
        "fade_duration": 0.3,
    }
    return {
        "fire": fire_resp,
        "explosion": fire_resp,
        "ash": fire_resp,
        "electric": electric_resp,
    }


def load_rig_clips_events(actor_rel: str, rig_cache: dict) -> dict[str, set[str]]:
    if actor_rel.endswith(".tres"):
        return {}
    actor = json.loads((GODOT / actor_rel.replace("res://", "")).read_text("utf-8"))
    prim = actor["components"][actor.get("primary_component", 0)]
    rig_rel = prim["rig"]
    if rig_rel not in rig_cache:
        p = GODOT / rig_rel.replace("res://", "")
        raw = gzip.decompress(p.read_bytes()) if str(p).endswith(".gz") else p.read_bytes()
        rig_data = json.loads(raw)
        out: dict[str, set[str]] = {}
        for cn, cdata in rig_data.get("clips", {}).items():
            ev_names: set[str] = set()
            for ev_list in cdata.get("events", {}).values():
                for ev in ev_list:
                    ev_names.add(str(ev.get("name", "")))
            out[cn] = ev_names
        rig_cache[rig_rel] = out
    return rig_cache[rig_rel]


def main() -> None:
    lib_path = GODOT / "data/actor_library.json"
    lib = json.loads(lib_path.read_text("utf-8"))
    pam_lib = json.loads((GODOT / "data/pam_library.json").read_text("utf-8"))
    zombies = dict(lib["zombies"])
    zombies.update(pam_lib.get("zombies", {}))

    # Ensure actor_library.json includes combat_catalog right before death_catalog.
    if lib.get("combat_catalog") != "res://data/actor_combat.json":
        lib["combat_catalog"] = "res://data/actor_combat.json"
        lib_path.write_text(json.dumps(lib, ensure_ascii=False) + "\n", encoding="utf-8")

    # Load ZombieProps and ZombieFeatures for authentic SmashDamage / ZombieSort metadata.
    zp_raw = json.loads((PVZGE_ACTORS / "features/ZombieProps.json").read_text("utf-8"))
    zprops: dict[str, dict] = {}
    for obj in zp_raw.get("objects", []):
        for alias in obj.get("aliases", []):
            zprops[alias] = obj.get("objdata", {})
    zf_raw = json.loads((PVZGE_ACTORS / "features/ZombieFeatures.json").read_text("utf-8"))
    zfeat = {f["CODENAME"]: f for f in zf_raw.get("ZOMBIES", [])}

    prefab_ash = build_prefab_ash_map()
    rig_cache: dict = {}

    # ---- 1. Build actor_combat.json ----
    combat_zombies: dict[str, dict] = {}
    combat_stats: Counter[str] = Counter()

    for zid, zdef in sorted(zombies.items()):
        clips = load_rig_clips_events(zdef["animation"], rig_cache)
        if not clips:
            continue
        feat = zfeat.get(zdef.get("source_codename", zid), {})
        prop_ref = feat.get("PROPS", "")
        prop_id = prop_ref.split("(")[1].split("@")[0] if "(" in prop_ref else zid
        pr = zprops.get(prop_id, {})
        zsort = str(pr.get("ZombieSort", ""))

        entry: dict = {}

        # A. Smash zombies (Gargantuars, Kongfu Bronzes, Sky Gargantuars, Kongfu Bosses, Dino Bullies)
        if "Smash" in clips and "smash" in clips["Smash"]:
            raw_smash = pr.get("SmashDamage")
            smash_dmg = float(raw_smash) if isinstance(raw_smash, (int, float)) and raw_smash > 0 else (300.0 if zid == "dino_bully" else 1500.0)
            entry = {
                "bite_clip": "Smash",
                "attack_mode": "action",
                "attack_clip": "Smash",
                "attack_commands": ["smash"],
                "attack_damage": smash_dmg,
                "attack_context": {"damage_type": "crush"},
                "attack_range": 54.0 if zid.startswith("dino_bully") else 64.0,
            }
            combat_stats["smash"] += 1

        # B. Beach Surfers (Stab with surfboard)
        elif "Stab" in clips and "stab" in clips["Stab"]:
            entry = {
                "bite_clip": "Stab",
                "attack_mode": "action",
                "attack_clip": "Stab",
                "attack_commands": ["stab"],
                "attack_damage": 1500.0,
                "attack_context": {"damage_type": "crush"},
                "attack_range": 56.0,
            }
            combat_stats["stab"] += 1

        # C. Modern All-Star (Tackle / Punch)
        elif "Punch" in clips and "Punch" in clips["Punch"]:
            entry = {
                "bite_clip": "Punch",
                "attack_mode": "action",
                "attack_clip": "Punch",
                "attack_commands": ["Punch"],
                "attack_damage": 1500.0,
                "attack_context": {"damage_type": "crush"},
                "attack_range": 52.0,
            }
            combat_stats["punch"] += 1

        # D. Mecha-Football (Push)
        elif zid == "football_mech" and "Push" in clips and "push" in clips["Push"]:
            entry = {
                "bite_clip": "Push",
                "attack_mode": "action",
                "attack_clip": "Push",
                "attack_commands": ["push"],
                "attack_damage": float(pr.get("PushFailDamage", 400.0)),
                "attack_context": {"damage_type": "crush"},
                "attack_range": 56.0,
            }
            combat_stats["push"] += 1

        # E. Zomboss Mechs with Stomp
        elif "Stomp" in clips and "stabD" in clips["Stomp"]:
            entry = {
                "bite_clip": "Stomp",
                "attack_mode": "action",
                "attack_clip": "Stomp",
                "attack_commands": ["stabD"],
                "attack_damage": 1500.0,
                "attack_context": {"damage_type": "crush"},
                "attack_range": 72.0,
            }
            combat_stats["stomp"] += 1

        # F. Sky Zomboss Attack (stabD)
        elif zid == "zombossmech_sky" and "Attack" in clips and "stabD" in clips["Attack"]:
            entry = {
                "bite_clip": "Attack",
                "attack_mode": "action",
                "attack_clip": "Attack",
                "attack_commands": ["stabD"],
                "attack_damage": 1500.0,
                "attack_context": {"damage_type": "crush"},
                "attack_range": 72.0,
            }
            combat_stats["stomp"] += 1

        # G. Dedicated melee / weapon Attack zombies
        elif zid == "eighties_mc" and "Attack" in clips and "attack" in clips["Attack"]:
            entry = {
                "bite_clip": "Attack",
                "attack_mode": "action",
                "attack_clip": "Attack",
                "attack_commands": ["attack"],
                "attack_damage": 1500.0,
                "attack_context": {"damage_type": "crush"},
                "attack_range": 56.0,
            }
            combat_stats["weapon_attack"] += 1
        elif zid == "lostcity_excavator" and "Attack" in clips and "hit" in clips["Attack"]:
            entry = {
                "bite_clip": "Attack",
                "attack_mode": "action",
                "attack_clip": "Attack",
                "attack_commands": ["hit"],
                "attack_damage": 200.0,
                "attack_context": {"damage_type": "crush"},
                "attack_range": 52.0,
            }
            combat_stats["weapon_attack"] += 1
        elif zid in ("monk_blade", "monk_drink", "monk_drink_veteran") and "Attack" in clips and "hit" in clips["Attack"]:
            entry = {
                "bite_clip": "Attack",
                "attack_mode": "action",
                "attack_clip": "Attack",
                "attack_commands": ["hit"],
                "attack_damage": 160.0,
                "attack_range": 52.0,
            }
            combat_stats["weapon_attack"] += 1
        elif zid == "abbot_3section_staff" and "Attack" in clips and "hit1" in clips["Attack"]:
            entry = {
                "bite_clip": "Attack",
                "attack_mode": "action",
                "attack_clip": "Attack",
                "attack_commands": ["hit1"],
                "attack_damage": 120.0,
                "attack_range": 54.0,
            }
            combat_stats["weapon_attack"] += 1
        elif zid in ("abbot_fan", "abbot_chi") and "Attack" in clips and "launch" in clips["Attack"]:
            entry = {
                "bite_clip": "Attack",
                "attack_mode": "action",
                "attack_clip": "Attack",
                "attack_commands": ["launch"],
                "attack_damage": 180.0,
                "attack_range": 52.0,
            }
            combat_stats["weapon_attack"] += 1
        elif zid == "beach_fisherman" and "Attack" in clips and "Attack" in clips["Attack"]:
            entry = {
                "bite_clip": "Attack",
                "attack_mode": "action",
                "attack_clip": "Attack",
                "attack_commands": ["Attack"],
                "attack_damage": 150.0,
                "attack_range": 50.0,
            }
            combat_stats["weapon_attack"] += 1
        elif zid in ("dark_king", "dark_king_veteran") and "Attack" in clips and "give" in clips["Attack"]:
            entry = {
                "bite_clip": "Attack",
                "attack_mode": "action",
                "attack_clip": "Attack",
                "attack_commands": ["give"],
                "attack_damage": 150.0,
                "attack_range": 50.0,
            }
            combat_stats["weapon_attack"] += 1

        # H. Vehicles / artillery / airships / other bosses without Eat
        elif zid == "catapult" and "Lob" in clips and "Lob" in clips["Lob"]:
            entry = {
                "bite_clip": "Lob",
                "attack_mode": "action",
                "attack_clip": "Lob",
                "attack_commands": ["Lob"],
                "attack_damage": 1500.0,
                "attack_context": {"damage_type": "crush"},
                "attack_range": 56.0,
            }
            combat_stats["vehicle_special"] += 1
        elif zid == "cannon" and "Shoot" in clips and "Shoot" in clips["Shoot"]:
            entry = {
                "bite_clip": "Shoot",
                "attack_mode": "action",
                "attack_clip": "Shoot",
                "attack_commands": ["Shoot"],
                "attack_damage": 150.0,
                "attack_range": 50.0,
            }
            combat_stats["vehicle_special"] += 1
        elif zid == "kongfu_boss_explode" and "Shoot" in clips and "shoot" in clips["Shoot"]:
            entry = {
                "bite_clip": "Shoot",
                "attack_mode": "action",
                "attack_clip": "Shoot",
                "attack_commands": ["shoot"],
                "attack_damage": 300.0,
                "attack_context": {"damage_type": "explosion"},
                "attack_range": 64.0,
            }
            combat_stats["boss_special"] += 1
        elif zid == "sky_airraid_twin" and "Shoot" in clips and "bullet_upper" in clips["Shoot"]:
            entry = {
                "bite_clip": "Shoot",
                "attack_mode": "action",
                "attack_clip": "Shoot",
                "attack_commands": ["bullet_upper", "bullet_lower"],
                "attack_damage": 120.0,
                "attack_range": 56.0,
            }
            combat_stats["vehicle_special"] += 1
        elif zid == "sky_battleplane" and "Walk_Shoot" in clips and "bullet" in clips["Walk_Shoot"]:
            entry = {
                "bite_clip": "Walk_Shoot",
                "attack_mode": "action",
                "attack_clip": "Walk_Shoot",
                "attack_commands": ["bullet"],
                "attack_damage": 120.0,
                "attack_range": 56.0,
            }
            combat_stats["vehicle_special"] += 1
        elif zsort == "Zomboss" and "Shoot" in clips:
            cmds = [c for c in ("shoot", "plane") if c in clips["Shoot"]]
            if cmds:
                entry = {
                    "bite_clip": "Shoot",
                    "attack_mode": "action",
                    "attack_clip": "Shoot",
                    "attack_commands": cmds,
                    "attack_damage": 500.0,
                    "attack_range": 72.0,
                }
                combat_stats["boss_special"] += 1
        elif zsort == "Zomboss" and "FireLoop" in clips:
            entry = {
                "bite_clip": "FireLoop",
                "bite_damage": 120.0,
                "bite_interval": 0.4,
                "bite_context": {"damage_type": "fire"},
                "attack_range": 72.0,
            }
            combat_stats["boss_special"] += 1
        elif zid in ("piano", "feastivus_piano", "zomboni", "pirate_barrel", "birthday_barrel"):
            entry = {
                "bite_damage": 1500.0,
                "bite_interval": 0.35,
                "bite_context": {"damage_type": "crush"},
                "attack_range": 50.0,
            }
            combat_stats["vehicle_crush"] += 1

        # Flying parrot walk clip fix
        if zid == "pirate_captain_parrot" and "Flying" in clips:
            entry["walk_clip"] = "Flying"
            combat_stats["walk_fix"] += 1

        if entry:
            combat_zombies[zid] = entry

    combat_path = GODOT / "data/actor_combat.json"
    existing_plants = {}
    if combat_path.exists():
        existing_plants = json.loads(combat_path.read_text("utf-8")).get("plants", {})
    combat_catalog = {
        "schema_version": 1,
        "plants": existing_plants,
        "zombies": combat_zombies,
        "statistics": dict(combat_stats),
        "note": "Source-verified plant & zombie combat overrides referencing compiled DragonBones frame events and official VFX.",
    }
    combat_path.write_text(
        json.dumps(combat_catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    # ---- 2. Build actor_death_responses.json ----
    death_zombies: dict[str, dict] = {
        "pam_iceage_weasel": {
            "death_responses": {
                "fire": {"mode": "actor", "clips": ["weasel_burn"]},
                "explosion": {"mode": "actor", "clips": ["weasel_burn"]},
                "ash": {"mode": "actor", "clips": ["weasel_burn"]},
                "electric": {"mode": "actor", "clips": ["weasel_shock"]},
            }
        },
        "piano": {
            "death_responses": {
                "fire": {"mode": "actor", "clips": ["Death_Ash"], "advance_commands": {"Death_Ash": "die"}},
                "explosion": {"mode": "actor", "clips": ["Death_Ash"], "advance_commands": {"Death_Ash": "die"}},
                "ash": {"mode": "actor", "clips": ["Death_Ash"], "advance_commands": {"Death_Ash": "die"}},
            }
        },
        "feastivus_piano": {
            "death_responses": {
                "fire": {"mode": "actor", "clips": ["Death_Ash"], "advance_commands": {"Death_Ash": "die"}},
                "explosion": {"mode": "actor", "clips": ["Death_Ash"], "advance_commands": {"Death_Ash": "die"}},
                "ash": {"mode": "actor", "clips": ["Death_Ash"], "advance_commands": {"Death_Ash": "die"}},
            }
        },
        "iceage_dodo": {
            "death_responses": {
                "electric": {"mode": "actor", "clips": ["Shock"], "advance_commands": {"Shock": "die"}},
            }
        },
        "stpatrick_dodo": {
            "death_responses": {
                "electric": {"mode": "actor", "clips": ["Shock"], "advance_commands": {"Shock": "die"}},
            }
        },
        "west_bull": {
            "death_responses": {
                "electric": {"mode": "actor", "clips": ["Shock", "Death"], "advance_commands": {"Shock": "playDeath"}},
            }
        },
        "west_bull_veteran": {
            "death_responses": {
                "electric": {"mode": "actor", "clips": ["Shock", "Death"], "advance_commands": {"Shock": "playDeath"}},
            }
        },
        "snowpea_test": {
            "death_responses": make_ash_responses("ash_normal"),
        },
    }

    ash_stats: Counter[str] = Counter()
    unmapped_zombies: list[str] = []

    for zid, zdef in sorted(zombies.items()):
        if zid in death_zombies:
            ash_stats["explicit_existing"] += 1
            continue
        desc_rel = str(zdef.get("source_descriptor", ""))
        if not desc_rel:
            unmapped_zombies.append(zid)
            continue
        # Convert actors/zombies/BasicZOMBIE.json -> zombies/basiczombie
        prefab_key = desc_rel.replace("actors/", "").replace(".json", "").lower()
        ash_key = ZOMBIE_ASH_OVERRIDES.get(zid)
        if ash_key is None:
            hits = prefab_ash.get(prefab_key, [])
            if len(hits) == 1:
                ash_key = hits[0]
            elif len(hits) > 1:
                if "bug" in zid and "ash_bug" in hits:
                    ash_key = "ash_bug"
                elif "ash_normal" in hits:
                    ash_key = "ash_normal"
                else:
                    ash_key = hits[0]
        if ash_key:
            sky = ash_key == "ash_parrot"
            death_zombies[zid] = {"death_responses": make_ash_responses(ash_key, sky=sky)}
            ash_stats[ash_key] += 1
        else:
            unmapped_zombies.append(zid)

    death_catalog = {
        "schema_version": 1,
        "plants": {},
        "zombies": death_zombies,
        "statistics": {
            "mapped_zombies": len(death_zombies),
            "unmapped_zombies": len(unmapped_zombies),
            "by_effect": dict(ash_stats),
        },
        "evidence": "GodotPamDemo/assets/death_effects/SOURCE.md",
        "note": "Source-verified actor elemental deaths and official PVZGE ZombieAsh replacement death mappings (fire/explosion/ash -> PlayFloor|PlaySky, electric -> Shock -> ash -> PlayFloor|PlaySky).",
    }
    (GODOT / "data/actor_death_responses.json").write_text(
        json.dumps(death_catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    # ---- 3. Also wire snowpea_test ash/shock death responses in data/actors.json (used by level_01.tscn) ----
    actors_path = GODOT / "data/actors.json"
    actors = json.loads(actors_path.read_text("utf-8"))
    if "snowpea_test" in actors.get("zombies", {}):
        actors["zombies"]["snowpea_test"]["death_responses"] = make_ash_responses("ash_normal")
        actors_path.write_text(json.dumps(actors, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"actor_combat.json: {len(combat_zombies)} zombies overridden -> {dict(combat_stats)}")
    print(f"actor_death_responses.json: {len(death_zombies)}/{len(zombies)} zombies mapped -> {dict(ash_stats)}")
    print(f"Unmapped zombies (non-ash robots/mechs/bosses/shields/barrels, {len(unmapped_zombies)}): {unmapped_zombies[:20]}")


if __name__ == "__main__":
    main()
