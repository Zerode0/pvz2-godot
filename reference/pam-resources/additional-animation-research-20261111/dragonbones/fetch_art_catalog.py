"""Fetch pinned non-character DragonBones rigs from Gardendless Plus Art."""
import concurrent.futures
import hashlib
import json
import time
import urllib.request
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
OUT = Path(__file__).resolve().parent
DEST = OUT / "gardendless-plus-art"
REPO = "PVZ2-Gardendless-Plus-Team/PlantsVsZombies2GardendlessPlus.Art"
REVISION = "ecbcf8bf50d7a72fe47d744958b66ace1144ad0c"
BASE = f"https://raw.githubusercontent.com/{REPO}/{REVISION}"
EXCLUDED = ("plants_", "zombies_", "armors_")


def fetch(url):
    error = None
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "pvz2-animation-research"})
            with urllib.request.urlopen(req, timeout=60) as response:
                return response.read()
        except Exception as exc:
            error = exc
            time.sleep(1.5 * (attempt + 1))
    raise error


def main():
    tree = json.loads(fetch(f"https://api.github.com/repos/{REPO}/git/trees/{REVISION}?recursive=1"))
    tree_shas = {item["path"]: item["sha"] for item in tree["tree"]}
    paths = set(tree_shas)
    directories = sorted({
        path.rsplit("/", 1)[0]
        for path in paths
        if path.endswith("/skeleton.json") and not path.split("/", 1)[0].startswith(EXCLUDED)
    })
    source_index_bytes = fetch(f"{BASE}/_index.json")
    source_index_blob_sha = hashlib.sha1(
        b"blob " + str(len(source_index_bytes)).encode() + b"\0" + source_index_bytes
    ).hexdigest()
    if source_index_blob_sha != tree_shas.get("_index.json"):
        raise ValueError("Pinned _index.json does not match the Git tree")
    index_data = json.loads(source_index_bytes)
    selected = []
    missing_pairs = []
    for directory in directories:
        if f"{directory}/atlas.json" not in paths:
            missing_pairs.append(directory)
            continue
        selected.append(directory)

    jobs = [(directory, filename) for directory in selected for filename in ("skeleton.json", "atlas.json")]

    def download(job):
        directory, filename = job
        rel = f"{directory}/{filename}"
        target = DEST / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        data = target.read_bytes() if target.is_file() else fetch(f"{BASE}/{rel}")
        blob_sha = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
        if blob_sha != tree_shas[rel]:
            raise ValueError(f"Pinned Git blob mismatch: {rel}")
        if not target.exists():
            target.write_bytes(data)
        parsed = json.loads(data.decode("utf-8"))
        return rel, data, parsed, blob_sha

    downloaded = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
        futures = [pool.submit(download, job) for job in jobs]
        for number, future in enumerate(concurrent.futures.as_completed(futures), 1):
            rel, data, parsed, blob_sha = future.result()
            downloaded[rel] = (data, parsed, blob_sha)
            if number % 100 == 0 or number == len(futures):
                print(f"Fetched {number}/{len(futures)} structured files", flush=True)

    entries = []
    grouped = Counter()
    candidate_summary = Counter()
    unique_candidate_paths = set()
    unique_skeleton_hashes = set()
    unique_atlas_hashes = set()
    action_names = set()
    armature_records = 0
    animation_records = 0
    for directory in selected:
        skel_rel = f"{directory}/skeleton.json"
        atlas_rel = f"{directory}/atlas.json"
        skel_raw, skel, skel_blob_sha = downloaded[skel_rel]
        atlas_raw, atlas, atlas_blob_sha = downloaded[atlas_rel]
        unique_skeleton_hashes.add(hashlib.sha256(skel_raw).hexdigest())
        unique_atlas_hashes.add(hashlib.sha256(atlas_raw).hexdigest())
        category = directory.split("_", 1)[0]
        grouped[category] += 1
        armatures = []
        for armature in skel.get("armature", []):
            armature_records += 1
            armature_actions = {item.get("name") for item in armature.get("animation", []) if item.get("name")}
            action_names.update(armature_actions)
            animation_records += len(armature_actions)
            armatures.append({
                "name": armature.get("name"),
                "animations": sorted(armature_actions),
                "bones": len(armature.get("bone", [])),
                "slots": len(armature.get("slot", [])),
            })
        art_record = index_data.get(directory, {})
        texture_ids = art_record.get("textures", []) if isinstance(art_record, dict) else []
        texture_candidates = []
        for texture_id in texture_ids:
            rel = f"_textures/{texture_id}"
            candidate_summary["references"] += 1
            candidate_summary["source_files_present"] += int(rel in paths)
            unique_candidate_paths.add(rel)
            texture_candidates.append({
                "source_path": rel,
                "source_url": f"{BASE}/{rel}",
                "status": "candidate from Art _index.json; not independently verified against PVZGE atlas reference",
                "exists_in_source_tree": rel in paths,
            })
        entries.append({
            "character": directory,
            "group": category,
            "local_path": (DEST / skel_rel).relative_to(ROOT).as_posix(),
            "format": "DragonBones 5.5 skeleton JSON",
            "source_url": f"{BASE}/{skel_rel}",
            "source_path": skel_rel,
            "revision": REVISION,
            "git_blob_sha": skel_blob_sha,
            "sha256": hashlib.sha256(skel_raw).hexdigest(),
            "frame_rate": skel.get("frameRate"),
            "armatures": armatures,
            "companion_files": [{
                "local_path": (DEST / atlas_rel).relative_to(ROOT).as_posix(),
                "format": "DragonBones atlas JSON",
                "source_url": f"{BASE}/{atlas_rel}",
                "source_path": atlas_rel,
                "revision": REVISION,
                "git_blob_sha": atlas_blob_sha,
                "sha256": hashlib.sha256(atlas_raw).hexdigest(),
                "region_count": len(atlas.get("SubTexture", [])),
            }],
            "texture_candidates": texture_candidates,
        })

    build_config_path = ROOT / "reference/research/pvzge_web-readonly/docs/assets/resources/config.json"
    bundle_config = json.loads(build_config_path.read_text(encoding="utf-8"))
    coverage = {}
    for bundle_group, art_group in [
        ("projectiles", "projectiles"), ("lawns", "lawns"), ("worldmaps", "worldmaps"),
        ("tombstones", "tombstones"), ("tiles", "tiles"), ("tileliquids", "tileliquids"),
        ("dinosaurs", "dinosaurs"), ("vases", "vases"), ("pinatas", "pinatas"),
        ("resouce_prefabs", "resouce"),
    ]:
        local_prefabs = {
            item[0] for item in bundle_config["paths"].values()
            if item[0].startswith(bundle_group + "/") and bundle_config["types"][item[1]] == "cc.Prefab"
        }
        rig_paths = set()
        for item in entries:
            if item["group"] != art_group:
                continue
            directory = item["character"]
            if bundle_group == "worldmaps" and directory.startswith("worldmaps_epic_"):
                source_path = "worldmaps/epic/" + directory[len("worldmaps_epic_"):]
            elif bundle_group == "resouce_prefabs":
                source_path = "resouce_prefabs/" + directory[len("resouce_prefabs_"):]
            else:
                source_path = bundle_group + "/" + directory.split("_", 1)[1]
            rig_paths.add(source_path)
        coverage[bundle_group] = {
            "local_prefabs": len(local_prefabs),
            "art_skeleton_atlas_pairs": len(rig_paths),
            "local_prefabs_without_art_pair": sorted(local_prefabs - rig_paths),
        }

    index = {
        "schema_version": 1,
        "source_repository": f"https://github.com/{REPO}",
        "revision": REVISION,
        "source_index": f"{BASE}/_index.json",
        "scope": "DragonBones directories outside plants, zombies, and armors, which are already covered by the baseline actor library",
        "pvzge_bundle_crosscheck": {
            "source_path": "reference/research/pvzge_web-readonly/docs/assets/resources/config.json",
            "revision": "462f1161d5a29423409002936f2e05f1c24ac630",
            "categories": coverage,
        },
        "summary": {
            "rig_directories_in_tree": len(directories),
            "rigs_with_skeleton_and_atlas": len(entries),
            "categories": dict(sorted(grouped.items())),
            "unique_skeleton_json_hashes": len(unique_skeleton_hashes),
            "unique_atlas_json_hashes": len(unique_atlas_hashes),
            "armature_records": armature_records,
            "per_armature_animation_entries": animation_records,
            "unique_animation_names": len(action_names),
            "missing_atlas": missing_pairs,
            "texture_candidates": {
                **dict(candidate_summary),
                "unique_source_files": len(unique_candidate_paths),
                "source_index_sha256": hashlib.sha256(source_index_bytes).hexdigest(),
                "source_index_git_blob_sha": source_index_blob_sha,
            },
        },
        "attribution": {
            "readme": f"https://github.com/{REPO}/blob/{REVISION}/README.md",
            "copyright": f"https://github.com/{REPO}/blob/{REVISION}/COPYRIGHT.md",
            "artwork_rights": "PopCap Games, PopCap Games (Shanghai), and Electronic Arts; the repository states the artwork is for development reference and is not licensed by that repository.",
        },
        "related_local_libraries": [
            {"name": "PVZGE actor and native PAM baseline", "local_paths": [
                "reference/pam-resources/animation-library.json",
                "reference/pam-resources/pvzge-actors-462f116/library.json",
                "docs/动画资源库.md",
            ]},
            {"name": "PVZGE native export of non-character Prefabs", "local_paths": [
                "reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export/verified-index.json",
                "reference/pam-resources/additional-animation-research-20261111/dragonbones/runtime-export/SOURCE.md",
            ], "revision": "462f1161d5a29423409002936f2e05f1c24ac630", "summary": {
                "prefab_entries": 384, "unique_skeletons": 190,
                "skeletons_already_in_actor_library": 98,
                "skeletons_outside_actor_library": 92,
                "unique_textures": 191, "atlas_bounds_errors": 0,
                "failed_worldmap_prefabs": 28,
            }},
            {"name": "PVZGE world map rigs and scene exports", "local_paths": [
                "reference/world-map/ModernWORLDMAP.json",
                "reference/world-map/runtime.json",
                "GodotPamDemo/assets/ui/adventure/SOURCE.md",
            ]},
            {"name": "Loading flower DragonBones rig and verified atlas", "local_paths": [
                "reference/pam-resources/original-loading-flower/skeleton.json",
                "reference/pam-resources/original-loading-flower/atlas.json",
                "reference/pam-resources/original-loading-flower/UIAnimate_tex.pvzge.png",
                "reference/pam-resources/original-loading-flower/SOURCE.md",
            ]},
        ],
        "entries": entries,
    }
    (OUT / "index.json").write_text(json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(index["summary"], ensure_ascii=False), flush=True)


if __name__ == "__main__":
    main()
