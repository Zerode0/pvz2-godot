extends SceneTree
## Regenerates source-verified reaction choices without exporting the game.

var groups := {"plants": {}, "zombies": {}}
var rig_cache: Dictionary = {}

func _initialize() -> void:
	_build.call_deferred()

func read_object(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func add_catalog(path: String) -> void:
	var data := read_object(path)
	for included in data.get("includes", []):
		add_catalog(str(included))
	for group: String in groups:
		groups[group].merge(data[group], true)

func inventory(definition: Dictionary) -> Dictionary:
	var path := str(definition.animation)
	if path.ends_with(".tres"):
		var asset := load(path) as PamAnimationAsset
		assert(asset.prepare() == OK, path)
		var evidence: Dictionary = {}
		for clip: String in asset.clips:
			var section: Dictionary = asset.clips[clip]
			var commands: Array = []
			for frame in range(int(section.start), int(section.end) + 1):
				commands.append_array(asset.pam.main_sprite.frame[frame].get("command", []))
			evidence[clip] = {"frames": int(section.end) - int(section.start) + 1, "events": commands}
		return {"primary_source": asset.pam_path, "clips": evidence}
	var actor := read_object(path)
	var primary: Dictionary = actor.components[int(actor.get("primary_component", 0))]
	var rig_path := str(primary.rig)
	if not rig_cache.has(rig_path):
		var bytes := FileAccess.get_file_as_bytes(rig_path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var rig: Dictionary = JSON.parse_string(bytes.get_string_from_utf8())
		var evidence: Dictionary = {}
		for clip: String in rig.clips:
			evidence[clip] = {"frames": rig.clips[clip].frames.size(), "events": rig.clips[clip].get("events", {})}
		rig_cache[rig_path] = {"primary_source": rig_path, "source_armature": primary.get("source_armature", ""), "clips": evidence}
	return rig_cache[rig_path]

func _has_gameplay_events(events: Variant) -> bool:
	if events is Dictionary:
		for frame_events in events.values():
			if frame_events is Array:
				for item in frame_events:
					if item is Dictionary:
						if str(item.get("type", "")) == "soundEvent":
							continue
						var ev_name := str(item.get("name", ""))
						if ev_name.to_lower() not in ["idle", "switchingfalse"]:
							return true
		return false
	if events is Array:
		return not events.is_empty()
	return false

func choose_reaction(definition: Dictionary) -> Dictionary:
	var evidence := inventory(definition)
	var clips: Dictionary = evidence.clips
	var by_idle: Dictionary = {}
	# These are source state pairs, not substring guesses. Numbered damage poses
	# retain the same body variant when death begins.
	for idle: String in clips:
		if idle.begins_with("Idle"):
			var death := "Death" + idle.trim_prefix("Idle")
			if clips.has(death):
				by_idle[idle] = death
	var death := str(definition.get("death_clip", ""))
	if not clips.has(death):
		death = str(by_idle.get(str(definition.get("idle_clip", "")), ""))
	if death.is_empty():
		for candidate in ["Death", "Die", "die", "DeathStart"]:
			if clips.has(candidate):
				death = candidate
				break
	# Hit is present on the shield and both Arbiter X bodies. Source Shock,
	# Murkadamia's Damage0/1 state transitions, and Broken armor are not Hit.
	var hit := "Hit" if clips.has("Hit") and int(clips.Hit.frames) > 1 and not _has_gameplay_events(clips.Hit.events) else ""
	var selected: Dictionary = {}
	for clip in by_idle.values() + [hit, death]:
		if not str(clip).is_empty():
			selected[clip] = clips[clip]
	var proof := evidence.duplicate()
	proof.available_clips = clips.keys()
	proof.clips = selected
	return {"hit_clip": hit, "hit_mode": "flash" if hit.is_empty() else "clip",
		"death_clip": death, "death_mode": "fade" if death.is_empty() else "clip",
		"death_clips_by_idle": by_idle, "death_fade_duration": 0.3, "reaction_evidence": proof}

func _build() -> void:
	add_catalog("res://data/actor_library.json")
	var result := {"schema_version": 1, "plants": {}, "zombies": {}, "statistics": {}}
	for group: String in groups:
		var stats := {"total": groups[group].size(), "death_clip": 0, "death_fade_only": 0, "hit_clip": 0, "hit_flash_only": 0, "by_category": {}}
		for id: String in groups[group]:
			var definition: Dictionary = groups[group][id]
			var reaction := choose_reaction(definition)
			result[group][id] = reaction
			var category := str(definition.get("category", "character"))
			if not stats.by_category.has(category):
				stats.by_category[category] = {"total": 0, "death_clip": 0, "hit_clip": 0}
			stats.by_category[category].total += 1
			if reaction.death_mode == "clip":
				stats.death_clip += 1
				stats.by_category[category].death_clip += 1
			else:
				stats.death_fade_only += 1
			if reaction.hit_mode == "clip":
				stats.hit_clip += 1
				stats.by_category[category].hit_clip += 1
			else:
				stats.hit_flash_only += 1
		result.statistics[group] = stats
	var output := FileAccess.open("res://data/actor_reactions.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(result, "\t", true) + "\n")
	print("ACTOR_REACTIONS_BUILT: ", JSON.stringify(result.statistics))
	quit()
