class_name ContentCatalog
extends RefCounted
## Loads project JSON with Godot's parser, then checks references before creating actors.

var level: Dictionary = {}
var plants: Dictionary = {}
var zombies: Dictionary = {}
var errors: PackedStringArray = []

func load_actor_catalog(actor_path: String) -> Error:
	errors.clear()
	_load_actors(actor_path)
	_validate_actors()
	return OK if errors.is_empty() else _report()

func _load_actors(actor_path: String) -> void:
	plants = {}
	zombies = {}
	_load_actor_part(actor_path, [])

func _load_actor_part(actor_path: String, ancestors: Array[String]) -> void:
	if actor_path in ancestors:
		errors.append("Circular actor catalog include: " + actor_path)
		return
	var actors := _read_object(actor_path)
	if int(actors.get("schema_version", 0)) != 1:
		errors.append("Actor catalog must use schema_version 1")
	if not actors.get("plants") is Dictionary or not actors.get("zombies") is Dictionary:
		errors.append("Actor catalog requires plants and zombies objects")
		return
	var chain: Array[String] = ancestors.duplicate()
	chain.append(actor_path)
	for included in actors.get("includes", []):
		_load_actor_part(str(included), chain)
	for group_name in ["plants", "zombies"]:
		var destination: Dictionary = plants if group_name == "plants" else zombies
		for kind: String in actors[group_name]:
			if destination.has(kind):
				errors.append("Duplicate actor: " + kind)
			else:
				destination[kind] = actors[group_name][kind]
	for override_field in ["reaction_catalog", "visual_catalog", "combat_catalog", "death_catalog"]:
		if actors.has(override_field):
			_apply_actor_overrides(str(actors[override_field]))

func _apply_actor_overrides(path: String) -> void:
	var overrides := _read_object(path)
	if int(overrides.get("schema_version", 0)) != 1:
		errors.append("Actor overrides must use schema_version 1: " + path)
		return
	for group_name in ["plants", "zombies"]:
		var destination: Dictionary = plants if group_name == "plants" else zombies
		var changes: Dictionary = overrides.get(group_name, {})
		for kind: String in changes:
			if not destination.has(kind):
				errors.append("Unknown actor override: " + kind)
			else:
				var previous_scale := float(destination[kind].get("display_scale", 1.0))
				var previous_height := float(destination[kind].get("height", 100.0))
				destination[kind].merge(changes[kind], true)
				if changes[kind].has("display_scale_multiplier"):
					var multiplier := float(changes[kind].display_scale_multiplier)
					destination[kind].display_scale = previous_scale * multiplier
					if not changes[kind].has("height"):
						destination[kind].height = previous_height * multiplier

func load_content(level_path: String) -> Error:
	errors.clear()
	level = _read_object(level_path)
	_load_actors(str(level.get("actor_catalog", "")))
	if int(level.get("schema_version", 0)) != 1:
		errors.append("Level must use schema_version 1")
	for key in ["id", "title", "initial_sun", "sky_sun_interval", "enemy_spawn_x", "loss_x", "deck", "random_seed", "board", "sky_sun", "sun_pickup", "starting_plants", "waves"]:
		if not level.has(key):
			errors.append("Missing level field: " + key)
	if not errors.is_empty():
		return _report()
	var board: Dictionary = level.board
	for key in ["rows", "columns", "cell_width", "cell_height"]:
		if float(board.get(key, 0)) <= 0:
			errors.append("Board field must be positive: " + key)
	if level.deck.is_empty():
		errors.append("Level deck is empty")
	if float(level.sky_sun_interval) <= 0:
		errors.append("Sky sun interval must be positive")
	for key in ["first_delay", "left", "right", "spawn_y", "target_top", "target_bottom"]:
		if not level.sky_sun.has(key):
			errors.append("Missing sky sun field: " + key)
	for key in ["value", "lifetime", "fall_speed", "collect_radius"]:
		if not level.sun_pickup.has(key):
			errors.append("Missing sun pickup field: " + key)
	for kind: String in level.deck:
		if not plants.has(kind):
			errors.append("Unknown deck plant: " + kind)
	var occupied: Dictionary = {}
	for entry: Dictionary in level.starting_plants:
		_check_spawn(entry, plants, board, true)
		var cell := Vector2i(int(entry.get("column", -1)), int(entry.get("row", -1)))
		if occupied.has(cell):
			errors.append("Duplicate starting cell: " + str(cell))
		occupied[cell] = true
	for wave: Dictionary in level.waves:
		if float(wave.get("wait", -1)) < 0 or float(wave.get("interval", -1)) < 0:
			errors.append("Wave wait/interval must be nonnegative")
		for entry: Dictionary in wave.get("enemies", []):
			_check_spawn(entry, zombies, board, false)
	_validate_actors()
	return OK if errors.is_empty() else _report()

func _validate_actors() -> void:
	for group: Dictionary in [plants, zombies]:
		for kind: String in group:
			var definition: Dictionary = group[kind]
			for key in ["animation", "display_scale", "health"]:
				if not definition.has(key):
					errors.append("Missing actor field: %s.%s" % [kind, key])
			var animation_path := str(definition.get("animation", ""))
			var animation_exists := FileAccess.file_exists(animation_path) if animation_path.get_extension() == "json" else ResourceLoader.exists(animation_path)
			if not animation_exists:
				errors.append("Missing animation for " + kind)
			if float(definition.get("health", 0)) <= 0:
				errors.append("Actor health must be positive: " + kind)
			_validate_death_responses(kind, definition.get("death_responses", {}))
	for kind: String in plants:
		var definition: Dictionary = plants[kind]
		for key in ["title", "cost", "recharge", "behavior", "icon"]:
			if not definition.has(key):
				errors.append("Missing plant field: %s.%s" % [kind, key])
		var beh := str(definition.get("behavior", ""))
		if beh not in ["sun", "shoot", "block", "instant", "display"]:
			errors.append("Unsupported plant behavior: " + kind)
		if float(definition.get("recharge", 0)) <= 0:
			errors.append("Plant recharge must be positive: " + kind)
		if beh in ["sun", "shoot"]:
			if not definition.has("interval") or float(definition.get("interval", 0)) <= 0:
				errors.append("Missing or nonpositive interval: " + kind)
			if not definition.has("action_clip") and not bool(definition.get("allow_direct_action", false)):
				errors.append("Missing action field: %s.action_clip" % kind)
			if not definition.has("action_command") and not definition.has("action_commands") and not bool(definition.get("allow_fallback_fire", false)) and not bool(definition.get("allow_direct_action", false)):
				errors.append("Missing action field: %s.action_command" % kind)
		if beh == "shoot" or (beh == "block" and bool(definition.get("also_shoot", false))):
			var style := str(definition.get("attack_style", "projectile"))
			if style not in ["projectile", "beam", "cone_aoe", "radial_aoe", "chain_lightning", "melee", "chomp", "squash", "knockback", "spike", "charm_bolt", "drag_swallow", "heal_ally"]:
				errors.append("Unsupported plant attack_style: %s (%s)" % [kind, style])
			if style == "projectile":
				for key in ["projectile", "projectile_damage"]:
					if not definition.has(key):
						errors.append("Missing projectile field: %s.%s" % [kind, key])
				var projectile: Dictionary = definition.get("projectile", {})
				_validate_damage_context(kind + ".projectile", projectile)
				var has_visual := projectile.has("texture") or projectile.has("vfx_actor")
				if not has_visual:
					errors.append("Missing projectile visual (texture or vfx_actor): " + kind)
				if projectile.has("vfx_actor"):
					_validate_vfx_actor(kind + ".projectile.vfx_actor", str(projectile.vfx_actor))
				if projectile.has("impact_vfx"):
					_validate_vfx_actor(kind + ".projectile.impact_vfx", str(projectile.impact_vfx))
				if str(projectile.get("motion", "straight")) in ["straight", "boomerang", "homing", "bowling"]:
					for key in ["speed", "hit_radius", "despawn_x"]:
						if not projectile.has(key):
							errors.append("Missing projectile parameter: %s.%s" % [kind, key])
		for vfx_key in ["attack_vfx", "muzzle_vfx", "hit_vfx", "instant_vfx", "tile_liquid_vfx"]:
			if definition.has(vfx_key):
				var vval: Variant = definition[vfx_key]
				if vval is String:
					_validate_vfx_actor("%s.%s" % [kind, vfx_key], vval)
				elif vval is Dictionary and vval.has("vfx_actor"):
					_validate_vfx_actor("%s.%s.vfx_actor" % [kind, vfx_key], str(vval.vfx_actor))
		if definition.has("ambient_vfx") and definition.ambient_vfx is Dictionary and definition.ambient_vfx.has("vfx_actor"):
			_validate_vfx_actor(kind + ".ambient_vfx.vfx_actor", str(definition.ambient_vfx.vfx_actor))
	for kind: String in zombies:
		var zdef: Dictionary = zombies[kind]
		_validate_damage_context(kind + ".bite_context", zdef.get("bite_context", {}))
		_validate_damage_context(kind + ".attack_context", zdef.get("attack_context", {}))
		for key in ["speed", "bite_damage", "bite_interval", "walk_clip", "bite_clip"]:
			if not zdef.has(key):
				errors.append("Missing zombie field: %s.%s" % [kind, key])
		if zdef.has("attack_mode") and str(zdef.attack_mode) not in ["bite", "action"]:
			errors.append("Unsupported zombie attack_mode: " + kind)
		if zdef.has("attack_range") and float(zdef.attack_range) <= 0.0:
			errors.append("Zombie attack_range must be positive: " + kind)
		if zdef.has("attack_commands"):
			var cmds: Variant = zdef.attack_commands
			if not cmds is Array:
				errors.append("Zombie attack_commands must be an array: " + kind)
			else:
				for cmd: Variant in cmds:
					if not cmd is String or str(cmd).is_empty():
						errors.append("Zombie attack command must be a nonempty string: " + kind)

func _validate_vfx_actor(owner: String, path: String) -> void:
	if path.is_empty():
		return
	var ok := FileAccess.file_exists(path) if path.get_extension() == "json" else ResourceLoader.exists(path)
	if not ok:
		errors.append("Missing VFX asset for %s: %s" % [owner, path])

func _validate_damage_context(owner: String, context: Variant) -> void:
	if not context is Dictionary:
		errors.append("Damage context must be an object: " + owner)
		return
	for field in ["damage_type", "death_style"]:
		if context.has(field) and not context[field] is String:
			errors.append("Damage context field must be a string: %s.%s" % [owner, field])

func _validate_death_responses(kind: String, responses: Variant) -> void:
	if not responses is Dictionary:
		errors.append("death_responses must be an object: " + kind)
		return
	for style: String in responses:
		var owner := kind + ".death_responses." + style
		var response: Variant = responses[style]
		if not response is Dictionary:
			errors.append("Death response must be an object: " + owner)
			continue
		var mode := str(response.get("mode", "actor"))
		if mode not in ["actor", "replace", "disappear"]:
			errors.append("Unknown death response mode: " + owner)
			continue
		if mode == "disappear":
			continue
		var clips: Variant = response.get("clips", [])
		if not clips is Array or clips.is_empty():
			errors.append("Death response requires a clip sequence: " + owner)
		else:
			for clip: Variant in clips:
				if not clip is String or str(clip).is_empty():
					errors.append("Death clip must be a nonempty string: " + owner)
		var duration: Variant = response.get("fade_duration", 0.3)
		if not (duration is float or duration is int) or not is_finite(float(duration)) or float(duration) < 0.0:
			errors.append("Death fade duration must be finite and nonnegative: " + owner)
		if mode == "replace":
			var path := str(response.get("animation", ""))
			if not path.begins_with("res://") or path.get_extension() not in ["json", "tres"]:
				errors.append("Replacement death requires an engine animation path: " + owner)
		var commands: Variant = response.get("advance_commands", {})
		if not commands is Dictionary:
			errors.append("Death advance_commands must be an object: " + owner)
		else:
			for clip: String in commands:
				if not clips is Array or clip not in clips or not commands[clip] is String or str(commands[clip]).is_empty():
					errors.append("Death command must name a sequence clip and event: " + owner)

func _read_object(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("Cannot read content: " + path)
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		errors.append("Invalid JSON object: %s (line %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data

func _check_spawn(entry: Dictionary, definitions: Dictionary, board: Dictionary, has_column: bool) -> void:
	if not definitions.has(str(entry.get("kind", ""))):
		errors.append("Unknown actor: " + str(entry.get("kind", "")))
	if int(entry.get("row", -1)) < 0 or int(entry.get("row", -1)) >= int(board.get("rows", 0)):
		errors.append("Spawn row outside board: " + str(entry))
	if has_column and (int(entry.get("column", -1)) < 0 or int(entry.get("column", -1)) >= int(board.get("columns", 0))):
		errors.append("Starting column outside board: " + str(entry))

func _report() -> Error:
	for message in errors:
		push_error(message)
	return ERR_INVALID_DATA
