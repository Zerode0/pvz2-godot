class_name PowerupSystem
extends RefCounted
## Reusable PvZ2 PowerUp (金手指) runtime: zap, toss, flame, snow, and all 14 Power Mints.
## Driven strictly by LevelSession's fixed-step clock and cleaned up on reset_level().

var world: Node
var catalog_path := "res://data/powerups.json"
var order: Array[String] = []
var mint_order: Array[String] = []
var definitions: Dictionary = {}
var cooldowns: Dictionary = {}

var equipped_mint: String = "mint"
var selected: String = ""
var active_kind: String = ""
var active_remaining: float = 0.0
var active_total: float = 0.0
var pointer_down: bool = false
var pointer_pos := Vector2.ZERO
var prev_pointer_pos := Vector2.ZERO
var uses_count: int = 0
var hits_count: int = 0
var bypass_cooldown := false
var bypass_cost := false

var _root: Node2D
var _overlay: _PowerupOverlay
var _finger_player: PamPlayer
var _finger_kind: String = ""
var _mint_blasts_remaining: int = 0
var _point_players: Array[PamPlayer] = []
var _transient_players: Array[PamPlayer] = []
var _snowballs: Array[Dictionary] = []
var _mint_missiles: Array[Dictionary] = []
var _mint_lane_shots: Array[Dictionary] = []
var _mint_scheduled: Array[Dictionary] = []
var _pepper_lanes: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _ground_fires: Array[Dictionary] = []
var _tossed_in_stroke: Dictionary = {}
var _snow_accumulator: float = 0.0
var _last_flame_cell := Vector2i(-1, -1)
var _rng := RandomNumberGenerator.new()

func _init(session: Node, path: String = "res://data/powerups.json") -> void:
	world = session
	catalog_path = path
	_load_catalog()

func _load_catalog() -> void:
	order.clear()
	mint_order.clear()
	definitions.clear()
	cooldowns.clear()
	if not FileAccess.file_exists(catalog_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(catalog_path)) != OK or not json.data is Dictionary:
		push_error("Invalid powerup catalog: " + catalog_path)
		return
	var data: Dictionary = json.data
	if int(data.get("schema_version", 0)) != 1:
		push_error("Powerup catalog must use schema_version 1")
		return
	var items: Dictionary = data.get("powerups", {})
	for kind_value: Variant in data.get("order", []):
		var kind := str(kind_value)
		if items.has(kind):
			order.append(kind)
			definitions[kind] = items[kind]
			cooldowns[kind] = 0.0
	for mint_value: Variant in data.get("mints", []):
		var kind := str(mint_value)
		if items.has(kind):
			mint_order.append(kind)
			definitions[kind] = items[kind]
			cooldowns[kind] = 0.0
	equipped_mint = mint_order[0] if not mint_order.is_empty() else "mint"

func is_mint(kind: String) -> bool:
	return bool(definitions.get(kind, {}).get("is_mint", false))

func ensure_root() -> Node2D:
	if is_instance_valid(_root):
		return _root
	var existing := world.get_node_or_null("Powerups") as Node2D
	if existing != null:
		_root = existing
	else:
		_root = Node2D.new()
		_root.name = "Powerups"
		world.add_child(_root)
	_root.z_index = 900
	if not is_instance_valid(_overlay):
		_overlay = _PowerupOverlay.new()
		_overlay.name = "PowerupOverlay"
		_overlay.system = self
		_overlay.z_index = -10
		_root.add_child(_overlay)
	return _root

func reset() -> void:
	selected = ""
	active_kind = ""
	active_remaining = 0.0
	active_total = 0.0
	equipped_mint = mint_order[0] if not mint_order.is_empty() else "mint"
	pointer_down = false
	pointer_pos = Vector2.ZERO
	prev_pointer_pos = Vector2.ZERO
	uses_count = 0
	hits_count = 0
	_snow_accumulator = 0.0
	_last_flame_cell = Vector2i(-1, -1)
	_tossed_in_stroke.clear()
	_rng.seed = int(world.level_data.get("random_seed", 41)) + 901
	for kind: String in cooldowns:
		cooldowns[kind] = 0.0
	_finger_player = null
	_finger_kind = ""
	_mint_blasts_remaining = 0
	_point_players.clear()
	_transient_players.clear()
	_snowballs.clear()
	_mint_missiles.clear()
	_mint_lane_shots.clear()
	_mint_scheduled.clear()
	_pepper_lanes.clear()
	_bursts.clear()
	_ground_fires.clear()
	if is_instance_valid(_root):
		for child in _root.get_children():
			if child == _overlay:
				continue
			child.visible = false
			child.queue_free()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()

func is_locked() -> bool:
	return active_remaining > 0.0 and not active_kind.is_empty()

func equip_mint(kind: String) -> bool:
	if not is_mint(kind):
		return false
	if is_locked() and kind != active_kind:
		return false
	equipped_mint = kind
	return true

func select(kind: String) -> bool:
	if not definitions.has(kind):
		return false
	if is_locked() and kind != active_kind:
		return false
	if is_mint(kind):
		equipped_mint = kind
	if selected == kind and not is_locked():
		cancel_selection()
		return true
	if world.phase != world.Phase.PLAYING or world.paused:
		return false
	if not bypass_cooldown and float(cooldowns.get(kind, 0.0)) > 0.0:
		world.notify("金手指冷却中。")
		return false
	var cost := int(definitions[kind].get("sun_cost", 0))
	if not bypass_cost and world.sun < cost:
		world.notify("阳光不足，无法启用金手指。")
		return false
	selected = kind
	_refresh_overlay()
	return true

func cancel_selection() -> void:
	if is_locked():
		return
	end_stroke()
	selected = ""
	_refresh_overlay()

func begin_stroke(at: Vector2) -> bool:
	if world.phase != world.Phase.PLAYING or world.paused or selected.is_empty():
		return false
	if not definitions.has(selected):
		return false
	ensure_root()
	pointer_down = true
	pointer_pos = at
	prev_pointer_pos = at
	_tossed_in_stroke.clear()
	_last_flame_cell = Vector2i(-1, -1)

	if active_kind.is_empty() and is_mint(selected) and str(definitions[selected].get("cast_mode", "charges")) == "instant":
		if _is_near_lawn(at) or not _find_zombies_in_area(at, selected).is_empty():
			_cast_instant_mint(selected, at)
		_refresh_overlay()
		return true

	if active_kind.is_empty():
		if selected == "toss":
			var hit_now := _find_zombies_near_point(at, 44.0)
			if not hit_now.is_empty():
				_start_active(selected)
		elif _is_near_lawn(at) or not _find_zombies_in_area(at, selected).is_empty():
			_start_active(selected)
	if not active_kind.is_empty():
		_on_stroke_active_start(at)
	_refresh_overlay()
	return true

func update_stroke(at: Vector2) -> void:
	prev_pointer_pos = pointer_pos
	pointer_pos = at
	if pointer_down and not selected.is_empty() and world.phase == world.Phase.PLAYING and not world.paused:
		if active_kind.is_empty():
			if is_mint(selected) and str(definitions[selected].get("cast_mode", "charges")) == "instant":
				pass
			elif selected == "toss":
				if (pointer_pos - prev_pointer_pos).length() >= float(definitions.toss.get("min_swipe_px", 5.0)):
					var crossed := _find_zombies_crossing_segment(prev_pointer_pos, pointer_pos)
					if not crossed.is_empty():
						_start_active("toss")
						_process_toss_segment(prev_pointer_pos, pointer_pos)
			elif _is_near_lawn(at):
				_start_active(selected)
				_on_stroke_active_start(at)
		elif active_kind == "toss":
			_process_toss_segment(prev_pointer_pos, pointer_pos)
		elif active_kind == "flame":
			var cell: Vector2i = world.grid.cell_at(at)
			if cell != _last_flame_cell and world.grid.contains(cell):
				_last_flame_cell = cell
				_ignite_flame_cell(cell)
	_refresh_overlay()

func end_stroke() -> void:
	pointer_down = false
	_tossed_in_stroke.clear()
	_release_finger_vfx()
	_release_point_vfx()
	_refresh_overlay()

func advance(seconds: float) -> void:
	if seconds <= 0.0:
		return
	for kind: String in cooldowns:
		if float(cooldowns.get(kind, 0.0)) > 0.0:
			cooldowns[kind] = maxf(0.0, float(cooldowns[kind]) - seconds)
	_advance_transient_players(seconds)
	_advance_bursts(seconds)
	_advance_snowballs(seconds)
	_advance_mint_scheduled(seconds)
	_advance_mint_missiles(seconds)
	_advance_mint_lane_shots(seconds)
	_advance_pepper_lanes(seconds)
	_advance_ground_fires(seconds)

	if not active_kind.is_empty() and active_remaining > 0.0:
		var prev := active_remaining
		active_remaining = maxf(0.0, active_remaining - seconds)
		if pointer_down:
			match active_kind:
				"zap":
					_advance_zap(seconds)
				"flame":
					_advance_flame(seconds)
				"snow":
					_advance_snow(prev, active_remaining)
				"toss":
					if is_instance_valid(_finger_player):
						_finger_player.advance_seconds(seconds)
		else:
			if is_instance_valid(_finger_player):
				_finger_player.advance_seconds(seconds)
		if not active_kind.is_empty() and active_remaining <= 0.0:
			_finish_active()
	else:
		if is_instance_valid(_finger_player):
			_finger_player.advance_seconds(seconds)
	_refresh_overlay()

func get_snapshot() -> Dictionary:
	return {
		"order": order.duplicate(),
		"mints": mint_order.duplicate(),
		"equipped_mint": equipped_mint,
		"selected": selected,
		"active": active_kind,
		"active_remaining": active_remaining,
		"active_total": active_total,
		"active_charges": _mint_blasts_remaining if is_mint(active_kind) else 0,
		"active_max_charges": int(definitions.get(active_kind, {}).get("max_blasts", 0)),
		"cooldowns": cooldowns.duplicate(),
		"uses": uses_count,
		"hits": hits_count,
	}

func _cast_instant_mint(kind: String, at: Vector2) -> void:
	var def: Dictionary = definitions[kind]
	var cost := int(def.get("sun_cost", 0))
	if not bypass_cost and cost > 0:
		if world.sun < cost:
			return
		world.sun -= cost
	uses_count += 1
	if not bypass_cooldown:
		cooldowns[kind] = float(def.get("cooldown", 8.0))
	selected = ""
	pointer_down = false
	_empower_lawn_plants(kind)
	_trigger_mint_effect(kind, at)

func _start_active(kind: String) -> void:
	var def: Dictionary = definitions[kind]
	var cost := int(def.get("sun_cost", 0))
	if not bypass_cost and cost > 0:
		if world.sun < cost:
			return
		world.sun -= cost
	active_kind = kind
	active_total = maxf(0.1, float(def.get("total_time", 3.0)))
	active_remaining = active_total
	_snow_accumulator = 0.0
	_mint_blasts_remaining = int(def.get("max_blasts", 3)) if is_mint(kind) else 0
	uses_count += 1
	if is_mint(kind):
		_empower_lawn_plants(kind)

func _finish_active() -> void:
	var finished_kind := active_kind
	end_stroke()
	_mint_blasts_remaining = 0
	if not bypass_cooldown and definitions.has(finished_kind):
		cooldowns[finished_kind] = float(definitions[finished_kind].get("cooldown", 6.0))
	active_kind = ""
	active_remaining = 0.0
	active_total = 0.0
	selected = ""
	_refresh_overlay()

func _on_stroke_active_start(at: Vector2) -> void:
	if is_mint(active_kind):
		_consume_mint_blast(at)
		return
	match active_kind:
		"zap":
			_ensure_finger_vfx("zap", at)
		"flame":
			_ensure_finger_vfx("flame", at)
			var cell: Vector2i = world.grid.cell_at(at)
			if world.grid.contains(cell):
				_last_flame_cell = cell
				_ignite_flame_cell(cell)
		"snow":
			_spawn_snowball(at)

func _advance_zap(seconds: float) -> void:
	var def: Dictionary = definitions.zap
	_ensure_finger_vfx("zap", pointer_pos)
	_finger_player.position = pointer_pos
	_finger_player.advance_seconds(seconds)

	var targets := _find_zombies_in_area(pointer_pos, "zap")
	var dmg := float(def.get("dps", 1500.0)) * seconds
	var context := DamageContext.create(DamageContext.ELECTRIC, &"power_zap")
	for zombie in targets:
		zombie.apply_shock_tint(0.14)
		zombie.take_damage(dmg, context)
		hits_count += 1

	while _point_players.size() < targets.size():
		var pt := _create_actor_player(str(def.get("point_actor", "")), Vector2(0.5, 0.5))
		if pt == null:
			break
		pt.play_clip("Idle", true)
		_point_players.append(pt)
	while _point_players.size() > targets.size():
		var extra: PamPlayer = _point_players.pop_back()
		_retire_player(extra, "Die")

	for i in mini(_point_players.size(), targets.size()):
		var pt: PamPlayer = _point_players[i]
		var target_pos: Vector2 = targets[i].get_body_center()
		var delta := target_pos - pointer_pos
		pt.position = pointer_pos
		pt.rotation = delta.angle()
		pt.scale = Vector2(maxf(0.22, delta.length() / 175.0), float(def.get("point_scale", 0.5)))
		pt.advance_seconds(seconds)

func _advance_flame(seconds: float) -> void:
	var def: Dictionary = definitions.flame
	_ensure_finger_vfx("flame", pointer_pos)
	_finger_player.position = pointer_pos
	_finger_player.advance_seconds(seconds)

	var targets := _find_zombies_in_area(pointer_pos, "flame")
	var dmg := float(def.get("dps", 600.0)) * seconds
	var context := DamageContext.create(DamageContext.FIRE, &"power_flame")
	for zombie in targets:
		zombie.take_damage(dmg, context)
		hits_count += 1

func _ignite_flame_cell(cell: Vector2i, spawn_burst: bool = true) -> void:
	var def: Dictionary = definitions.flame
	var duration := float(def.get("ground_duration", 4.5))
	var max_tiles := int(def.get("ground_max_tiles", 12))
	var found := false
	for gf: Dictionary in _ground_fires:
		if gf.cell == cell:
			gf.remaining = duration
			found = true
			break
	if not found:
		if _ground_fires.size() >= max_tiles:
			var oldest: Dictionary = _ground_fires.pop_front()
			if is_instance_valid(oldest.node):
				oldest.node.queue_free()
		var node := Node2D.new()
		node.position = world.grid.foot(cell) - Vector2(0.0, 12.0)
		node.z_index = -5
		var strip := Sprite2D.new()
		strip.texture = load(str(def.get("ground_strip_texture", "")))
		strip.scale = Vector2(0.24, 0.34)
		strip.position = Vector2(0.0, -8.0)
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		strip.material = mat
		node.add_child(strip)
		ensure_root().add_child(node)
		_ground_fires.append({"cell": cell, "remaining": duration, "duration": duration, "node": node, "strip": strip, "phase": _rng.randf_range(0.0, TAU)})
	if spawn_burst:
		var tile_fx := _create_actor_player(str(def.get("tile_actor", "")), Vector2.ONE * float(def.get("tile_scale", 0.14)))
		if tile_fx != null:
			tile_fx.position = world.grid.foot(cell) - Vector2(0.0, 32.0)
			_retire_player(tile_fx, "Play")

func _advance_ground_fires(seconds: float) -> void:
	if _ground_fires.is_empty():
		return
	var def: Dictionary = definitions.get("flame", {})
	var ground_dps := float(def.get("ground_dps", 60.0))
	var context := DamageContext.create(DamageContext.FIRE, &"power_flame_ground")
	for i in range(_ground_fires.size() - 1, -1, -1):
		var gf: Dictionary = _ground_fires[i]
		gf.remaining = float(gf.remaining) - seconds
		if float(gf.remaining) <= 0.0:
			if is_instance_valid(gf.node):
				gf.node.queue_free()
			_ground_fires.remove_at(i)
			continue
		gf.phase = float(gf.phase) + seconds * 12.0
		var cell_rect := _cell_rect(gf.cell)
		for zombie: LawnZombie in world.zombies.duplicate():
			if zombie.alive and not zombie.is_airborne() and not zombie.charmed and cell_rect.intersects(zombie.get_body_rect()):
				zombie.take_damage(ground_dps * seconds, context)
				hits_count += 1
		if is_instance_valid(gf.strip):
			var fade := minf(1.0, float(gf.remaining) / 0.8)
			var flicker := 0.85 + 0.15 * sin(float(gf.phase))
			gf.strip.modulate = Color(1.0, 0.92, 0.82, fade * flicker)
			gf.strip.scale = Vector2(0.24, 0.30 + 0.06 * sin(float(gf.phase) * 1.3))

func _advance_snow(prev_remaining: float, next_remaining: float) -> void:
	var def: Dictionary = definitions.snow
	var interval := maxf(0.04, float(def.get("fire_interval", 0.1)))
	var elapsed_before := active_total - prev_remaining
	var elapsed_now := active_total - next_remaining
	var count := int(floor(elapsed_now / interval)) - int(floor(elapsed_before / interval))
	for _i in count:
		_spawn_snowball(pointer_pos)

func _spawn_snowball(target_pos: Vector2) -> void:
	var def: Dictionary = definitions.snow
	var textures: Array = def.get("snowball_textures", [])
	if textures.is_empty():
		return
	var tex_path := str(textures[_rng.randi_range(0, textures.size() - 1)])
	var root := Node2D.new()
	var start := Vector2(world.grid.position.x - 160.0, world.grid.foot(Vector2i(0, 2)).y - 60.0)
	root.position = start
	var sprite := Sprite2D.new()
	sprite.texture = load(tex_path)
	sprite.scale = Vector2.ONE * 0.95
	root.add_child(sprite)
	ensure_root().add_child(root)
	_snowballs.append({
		"node": root,
		"sprite": sprite,
		"start": start,
		"target": target_pos + Vector2(_rng.randf_range(-18.0, 18.0), _rng.randf_range(-14.0, 14.0)),
		"elapsed": 0.0,
		"duration": maxf(0.12, float(def.get("flight_duration", 0.36))),
		"arc_height": _rng.randf_range(95.0, 145.0),
		"spin": _rng.randf_range(9.0, 14.0),
	})

func _advance_snowballs(seconds: float) -> void:
	for i in range(_snowballs.size() - 1, -1, -1):
		var sb: Dictionary = _snowballs[i]
		sb.elapsed = float(sb.elapsed) + seconds
		var t := clampf(float(sb.elapsed) / float(sb.duration), 0.0, 1.0)
		var pos: Vector2 = (sb.start as Vector2).lerp(sb.target as Vector2, t)
		pos.y -= 4.0 * float(sb.arc_height) * t * (1.0 - t)
		if is_instance_valid(sb.node):
			sb.node.position = pos
			sb.sprite.rotation += float(sb.spin) * seconds
		if t >= 1.0:
			_detonate_snowball(sb.target)
			if is_instance_valid(sb.node):
				sb.node.queue_free()
			_snowballs.remove_at(i)

func _detonate_snowball(at: Vector2) -> void:
	var def: Dictionary = definitions.snow
	var radius := float(def.get("splash_radius", 78.0))
	var dmg := float(def.get("damage", 350.0))
	var chill_dur := float(def.get("chill_duration", 5.0))
	var chill_factor := float(def.get("chill_factor", 0.5))
	var context := DamageContext.create(DamageContext.ICE, &"power_snow")
	for zombie in _find_zombies_near_point(at, radius):
		zombie.apply_chill(chill_dur, chill_factor)
		zombie.take_damage(dmg, context)
		hits_count += 1
	_spawn_snow_splat(at, def)

func _spawn_snow_splat(at: Vector2, def: Dictionary) -> void:
	var holder := Node2D.new()
	holder.position = at
	var glow := Sprite2D.new()
	glow.texture = load(str(def.get("splat_glow_texture", "")))
	glow.scale = Vector2.ONE * 0.65
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	holder.add_child(glow)
	var arc := Sprite2D.new()
	arc.texture = load(str(def.get("splat_arc_texture", "")))
	arc.scale = Vector2.ONE * 0.55
	arc.position = Vector2(0.0, -14.0)
	holder.add_child(arc)
	ensure_root().add_child(holder)
	_bursts.append({"node": holder, "elapsed": 0.0, "duration": 0.36})

func _advance_bursts(seconds: float) -> void:
	for i in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[i]
		b.elapsed = float(b.elapsed) + seconds
		var t := clampf(float(b.elapsed) / float(b.duration), 0.0, 1.0)
		if is_instance_valid(b.node):
			b.node.scale = Vector2.ONE * (0.85 + 0.55 * t)
			b.node.modulate.a = 1.0 - t
		if t >= 1.0:
			if is_instance_valid(b.node):
				b.node.queue_free()
			_bursts.remove_at(i)

func _consume_mint_blast(at: Vector2) -> void:
	if _mint_blasts_remaining <= 0 or not is_mint(active_kind):
		return
	if not _is_near_lawn(at) and _find_zombies_in_area(at, active_kind).is_empty():
		return
	_mint_blasts_remaining -= 1
	_trigger_mint_effect(active_kind, at)
	if _mint_blasts_remaining <= 0:
		_finish_active()

func _empower_lawn_plants(kind: String) -> void:
	var def: Dictionary = definitions.get(kind, {})
	var duration := float(def.get("buff_duration", 15.0))
	var dmg_mult := float(def.get("buff_damage_mult", 2.0))
	var rate_mult := float(def.get("buff_rate_mult", 1.6))
	var shield_amount := float(def.get("shield_amount", 0.0))
	var effect := str(def.get("mint_effect", ""))
	var families: Array = def.get("buff_families", [])
	var aura_actor := str(def.get("fx_actor", ""))
	var aura_scale := float(def.get("fx_scale", 0.72))
	var aura_color := Color(str(def.get("aura_color", "#ffd64d")))
	aura_color.a = 0.55
	for plant: LawnPlant in world.plants.values():
		if not plant.alive:
			continue
		var family := str(plant.definition.get("mint_family", ""))
		if not families.is_empty() and (family.is_empty() or family not in families):
			continue
		plant.apply_mint_buff(duration, dmg_mult, rate_mult, aura_actor, aura_scale, aura_color)
		if shield_amount > 0.0:
			plant.apply_mint_shield(shield_amount)
		if effect == "enlighten" and str(plant.definition.get("behavior", "")) == "sun":
			world._produce_sun(plant)

func _spawn_actor_burst(actor_path: String, clip_name: String, at: Vector2, scale_val: float, alpha: float = 0.85, vary: bool = false, offset: Vector2 = Vector2.ZERO) -> PamPlayer:
	if actor_path.is_empty():
		return null
	var final_scale := scale_val * (_rng.randf_range(0.94, 1.06) if vary else 1.0)
	var vfx := _create_actor_player(actor_path, Vector2.ONE * final_scale)
	if vfx == null:
		return null
	var jitter := Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-5.0, 5.0)) if vary else Vector2.ZERO
	vfx.position = at + jitter + offset
	vfx.rotation = _rng.randf_range(-0.08, 0.08) if vary else 0.0
	vfx.modulate = Color(1.0, 1.0, 1.0, alpha)
	vfx.z_index = 4
	_retire_player(vfx, clip_name)
	return vfx

func _spawn_mint_vfx(def: Dictionary, at: Vector2, vary: bool = true) -> PamPlayer:
	var off: Array = def.get("vfx_offset", [0.0, 12.0])
	var offset := Vector2(float(off[0]), float(off[1])) if off.size() >= 2 else Vector2(0.0, 12.0)
	return _spawn_actor_burst(
		str(def.get("explosion_actor", "")),
		str(def.get("vfx_clip", "Play")),
		at,
		float(def.get("explosion_scale", 0.62)),
		0.85,
		vary,
		offset
	)

func _trigger_mint_effect(kind: String, at: Vector2) -> void:
	var def: Dictionary = definitions[kind]
	var effect := str(def.get("mint_effect", "bombard"))
	var damage := float(def.get("damage", 1800.0))
	var row := clampi(world.grid.cell_at(at).y, 0, world.grid.rows - 1)
	match effect:
		"bombard":
			_spawn_mint_vfx(def, at, true)
			var ctx := DamageContext.create(DamageContext.EXPLOSION, &"power_mint")
			for zombie in _find_zombies_in_area(at, kind):
				zombie.take_damage(damage, ctx)
				hits_count += 1
		"ail":
			# Authentic Ail-mint: poisons ALL zombies on the lawn (50 DPS for 12s).
			var p_dur := float(def.get("poison_duration", 12.0))
			var p_dps := float(def.get("poison_dps", 50.0))
			var ctx := DamageContext.create(DamageContext.NORMAL, &"power_mint_ail")
			var all_z := _find_all_enemy_zombies_sorted(at)
			var vfx_count := 0
			for zombie in all_z:
				zombie.apply_poison(p_dur, p_dps)
				if damage > 0.0:
					zombie.take_damage(damage, ctx)
				if vfx_count < 8:
					_spawn_mint_vfx(def, zombie.get_body_center(), true)
					vfx_count += 1
				hits_count += 1
			if vfx_count == 0:
				_spawn_mint_vfx(def, at, true)
		"appease":
			# Authentic Appease-mint: fires 6 Giant Peas (pea_g) sequentially from clicked position rightward; each splits into 10 pea2 on hit.
			var pea_count := int(def.get("pea_count", 6))
			var pea_interval := float(def.get("pea_interval", 0.34))
			var min_x: float = world.grid.position.x + 12.0
			var max_x: float = world.grid.position.x + float(world.grid.columns - 1) * float(world.grid.cell_size.x)
			var start_x := clampf(at.x, min_x, max_x)
			var lane_y: float = world.grid.foot(Vector2i(0, row)).y - 48.0
			_spawn_appease_giant_pea(def, row, Vector2(start_x, lane_y))
			for i in range(1, pea_count):
				_mint_scheduled.append({
					"delay": float(i) * pea_interval,
					"action": "appease_pea",
					"def": def,
					"row": row,
					"origin": Vector2(start_x, lane_y),
				})
		"arma":
			# Authentic Arma-mint: rains 5 stunning mortar shells (1st at clicked point, remaining 4 auto-targeting random zombies/cells).
			var shell_count := int(def.get("missile_count", 5))
			var shell_interval := float(def.get("missile_interval", 0.35))
			_spawn_arma_missile(def, at)
			for i in range(1, shell_count):
				_mint_scheduled.append({
					"delay": float(i) * shell_interval,
					"action": "arma_missile",
					"def": def,
				})
		"conceal":
			# Authentic Conceal-mint: drags up to 6 zombies across the lawn straight into shadow portals (closest to click first).
			var drag_limit := int(def.get("drag_limit", 6))
			var dragged := 0
			var ctx := DamageContext.create(DamageContext.SWALLOW, &"power_mint_conceal")
			for zombie in _find_all_enemy_zombies_sorted(at):
				if dragged >= drag_limit:
					break
				_spawn_mint_vfx(def, zombie.position, false)
				zombie.eject_from_lawn(ctx)
				dragged += 1
				hits_count += 1
			if dragged == 0:
				_spawn_mint_vfx(def, at, false)
		"contain":
			# Authentic Contain-mint: stuns ALL zombies on the lawn for 10s.
			var stun_dur := float(def.get("stun_duration", 10.0))
			var all_z := _find_all_enemy_zombies_sorted(at)
			var vfx_count := 0
			for zombie in all_z:
				zombie.apply_stun(stun_dur, false)
				if vfx_count < 8:
					_spawn_mint_vfx(def, zombie.get_body_center(), true)
					vfx_count += 1
				hits_count += 1
			if vfx_count == 0:
				_spawn_mint_vfx(def, at, true)
		"enchant":
			# Authentic Enchant-mint: hypnotizes up to 3 zombies across the lawn (closest to click first).
			var charm_limit := int(def.get("charm_limit", 3))
			var charmed_now := 0
			for zombie in _find_all_enemy_zombies_sorted(at):
				if charmed_now >= charm_limit:
					break
				var zpos := zombie.get_body_center()
				zombie.apply_charm()
				_spawn_mint_vfx(def, zpos, false)
				_spawn_actor_burst(str(def.get("secondary_actor", "")), "Play", zpos, float(def.get("secondary_scale", 0.42)), 0.78, true, Vector2(0.0, 26.0))
				charmed_now += 1
				hits_count += 1
			if charmed_now == 0:
				_spawn_mint_vfx(def, at, false)
		"enforce":
			# Authentic Enforce-mint: shrinks up to 10 zombies across the lawn (0.55 scale, 2x damage taken, 0.75x speed, 0.5x bite).
			var shrink_limit := int(def.get("shrink_limit", 10))
			var shrink_scale := float(def.get("shrink_scale", 0.55))
			var shrink_speed := float(def.get("shrink_speed_scale", 0.75))
			var shrunk_now := 0
			for zombie in _find_all_enemy_zombies_sorted(at):
				if shrunk_now >= shrink_limit:
					break
				if zombie.shrunk:
					continue
				zombie.apply_shrink(shrink_scale, shrink_speed)
				if shrunk_now < 8:
					_spawn_mint_vfx(def, zombie.get_body_center(), true)
				shrunk_now += 1
				hits_count += 1
			if shrunk_now == 0:
				_spawn_mint_vfx(def, at, true)
		"enlighten":
			# Authentic Enlighten-mint: bursts 150 sun (6x25) + golden radiance; empowers & triggers sun producers.
			_spawn_mint_vfx(def, at, false)
			_spawn_actor_burst(str(def.get("secondary_actor", "")), "Play", at, float(def.get("secondary_scale", 0.45)), 0.72, false)
			var sun_drops := int(def.get("sun_drops", 6))
			var base_y: float = minf(at.y + 22.0, world.grid.foot(Vector2i(0, row)).y)
			for i in sun_drops:
				var angle := -PI * 0.85 + float(i) * (PI * 0.7 / float(maxi(1, sun_drops - 1)))
				var off := Vector2(cos(angle) * 58.0, sin(angle) * 32.0 - 24.0)
				world._add_sun(at + off, base_y + _rng.randf_range(-10.0, 10.0))
		"fila":
			# Authentic Fila-mint: arcs lightning from clicked point to EVERY zombie on the lawn (400 electric dmg).
			_spawn_mint_vfx(def, at, false)
			var ctx := DamageContext.create(DamageContext.ELECTRIC, &"power_mint_fila")
			var targets := _find_all_enemy_zombies_sorted(at)
			for zombie in targets:
				var arc := _create_actor_player(str(def.get("point_actor", "")), Vector2.ONE * float(def.get("point_scale", 0.46)))
				if arc != null:
					var delta: Vector2 = zombie.get_body_center() - at
					arc.position = at
					arc.rotation = delta.angle()
					arc.scale = Vector2(maxf(0.22, delta.length() / 175.0), float(def.get("point_scale", 0.46)))
					arc.modulate = Color(0.55, 0.92, 1.0, 0.85)
					_retire_player(arc, "Die")
				zombie.apply_shock_tint(0.35)
				zombie.take_damage(damage, ctx)
				hits_count += 1
		"pepper":
			# Authentic Pepper-mint: cascades lane-wide ground fires outward from clicked row to ALL 5 rows (225 DPS).
			var lane_delay := float(def.get("lane_delay", 0.08))
			_ignite_pepper_lane(def, row)
			for r in world.grid.rows:
				if r == row:
					continue
				_mint_scheduled.append({
					"delay": float(abs(r - row)) * lane_delay,
					"action": "pepper_lane",
					"def": def,
					"row": r,
				})
		"reinforce":
			# Authentic Reinforce-mint: knocks ALL zombies backward 1.4 tiles (0.5s, height 50) + shields all reinforce plants.
			for r in [0, 2, 4]:
				if r < world.grid.rows:
					var gust_pos: Vector2 = world.grid.foot(Vector2i(4, r)) - Vector2(0.0, 36.0)
					_spawn_mint_vfx(def, gust_pos, false)
			var kb_cells := float(def.get("knockback_cells", 1.4))
			var kb_dur := float(def.get("knockback_duration", 0.5))
			var kb_height := float(def.get("knockback_height", 50.0))
			var cell_w: float = world.grid.cell_size.x
			var min_x: float = world.grid.position.x + 24.0
			var max_x: float = world.grid.position.x + float(world.grid.columns) * cell_w - 20.0
			for zombie in _find_all_enemy_zombies_sorted(at):
				if zombie.alive and not zombie.is_airborne():
					var target_pos := Vector2(clampf(zombie.position.x + kb_cells * cell_w, min_x, max_x), zombie.position.y)
					zombie.launch_leap(target_pos, zombie.row, kb_dur, kb_height)
				hits_count += 1
		"spear":
			# Authentic Spear-mint (Gardendless): launches 5 spinning Sawblades simultaneously down ALL 5 rows from the left edge!
			for r in world.grid.rows:
				_spawn_spear_saw(def, r)
		"winter":
			# Authentic Winter-mint: full-lawn blizzard fog chilling ALL zombies for 10s (plus brief freeze near click & 3s sustained chill).
			_spawn_mint_vfx(def, at, false)
			var fog_actor := str(def.get("fog_actor", ""))
			var fog_scale := float(def.get("fog_scale", 0.95))
			for r in world.grid.rows:
				var base_col := 1 if r % 2 == 0 else 2
				for c_step in [0, 3, 6]:
					var col := mini(world.grid.columns - 1, base_col + c_step)
					var fog_pos: Vector2 = world.grid.foot(Vector2i(col, r)) + Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-34.0, -10.0))
					var fog := _spawn_actor_burst(fog_actor, "Idle", fog_pos, fog_scale * _rng.randf_range(1.15, 1.55), 0.44, false)
					if fog != null:
						fog.modulate = Color(0.72, 0.94, 1.0, 0.42)
						fog.advance_seconds(_rng.randf_range(0.0, 0.6))
			var chill_dur := float(def.get("chill_duration", 10.0))
			var chill_fac := float(def.get("chill_factor", 0.5))
			var freeze_dur := float(def.get("freeze_duration", 2.5))
			var area := _get_area_rect(at, kind)
			for zombie in _find_all_enemy_zombies_sorted(at):
				zombie.apply_chill(chill_dur, chill_fac)
				if freeze_dur > 0.0 and area.intersects(zombie.get_body_rect()):
					zombie.apply_stun(freeze_dur, true)
				hits_count += 1
			var bliz := float(def.get("blizzard_duration", 3.0))
			var t := 0.75
			while t <= bliz + 0.01:
				_mint_scheduled.append({
					"delay": t,
					"action": "winter_pulse",
					"chill_duration": chill_dur,
					"chill_factor": chill_fac,
				})
				t += 0.75

func _advance_mint_scheduled(seconds: float) -> void:
	for i in range(_mint_scheduled.size() - 1, -1, -1):
		var ev: Dictionary = _mint_scheduled[i]
		ev.delay = float(ev.delay) - seconds
		if float(ev.delay) > 0.0:
			continue
		var action := str(ev.get("action", ""))
		_mint_scheduled.remove_at(i)
		match action:
			"appease_pea":
				_spawn_appease_giant_pea(ev.def, int(ev.row), ev.origin)
			"arma_missile":
				_spawn_arma_missile(ev.def, _pick_arma_target())
			"pepper_lane":
				_ignite_pepper_lane(ev.def, int(ev.row))
			"winter_pulse":
				for zombie: LawnZombie in world.zombies:
					if zombie.alive and not zombie.is_flinging() and not zombie.charmed:
						zombie.apply_chill(float(ev.chill_duration), float(ev.chill_factor))

func _pick_arma_target() -> Vector2:
	var candidates: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies:
		if zombie.alive and not zombie.is_flinging() and not zombie.charmed:
			candidates.append(zombie)
	if not candidates.is_empty():
		var chosen: LawnZombie = candidates[_rng.randi_range(0, candidates.size() - 1)]
		return chosen.get_body_center()
	var col := _rng.randi_range(1, maxi(1, world.grid.columns - 2))
	var row := _rng.randi_range(0, world.grid.rows - 1)
	return world.grid.foot(Vector2i(col, row)) - Vector2(0.0, 36.0)

func _spawn_arma_missile(def: Dictionary, target_pos: Vector2) -> void:
	var start := target_pos + Vector2(-140.0, -440.0)
	var player := _create_actor_player(str(def.get("projectile_actor", "")), Vector2.ONE * float(def.get("projectile_scale", 0.48)))
	if player == null:
		_detonate_arma_missile({"def": def, "target": target_pos})
		return
	player.position = start
	player.rotation = (target_pos - start).angle()
	player.z_index = 6
	player.play_clip("i", true)
	_mint_missiles.append({
		"player": player,
		"def": def,
		"start": start,
		"target": target_pos,
		"elapsed": 0.0,
		"duration": maxf(0.18, float(def.get("flight_duration", 0.48))),
	})

func _advance_mint_missiles(seconds: float) -> void:
	for i in range(_mint_missiles.size() - 1, -1, -1):
		var m: Dictionary = _mint_missiles[i]
		m.elapsed = float(m.elapsed) + seconds
		var t := clampf(float(m.elapsed) / float(m.duration), 0.0, 1.0)
		var player: PamPlayer = m.player
		if is_instance_valid(player):
			player.position = (m.start as Vector2).lerp(m.target as Vector2, t * t)
			player.advance_seconds(seconds)
		if t >= 1.0:
			_detonate_arma_missile(m)
			if is_instance_valid(player):
				player.queue_free()
			_mint_missiles.remove_at(i)

func _detonate_arma_missile(m: Dictionary) -> void:
	var def: Dictionary = m.def
	var at: Vector2 = m.target
	_spawn_mint_vfx(def, at, true)
	var damage := float(def.get("damage", 900.0))
	var stun_dur := float(def.get("stun_duration", 5.0))
	var ctx := DamageContext.create(DamageContext.EXPLOSION, &"power_mint_arma")
	for zombie in _find_zombies_in_area(at, "mint_arma"):
		zombie.apply_stun(stun_dur, false)
		zombie.take_damage(damage, ctx)
		hits_count += 1

func _spawn_appease_giant_pea(def: Dictionary, row: int, origin: Vector2) -> void:
	var pea := _create_actor_player(str(def.get("pea_actor", "")), Vector2.ONE * float(def.get("pea_scale", 0.72)))
	if pea == null:
		return
	pea.position = origin
	pea.modulate = Color(1.0, 1.0, 1.0, 0.92)
	pea.z_index = 6
	pea.play_clip("Idle", true)
	_mint_lane_shots.append({
		"shot_type": "giant_pea",
		"node": pea,
		"row": row,
		"velocity": Vector2(float(def.get("pea_speed", 520.0)), 0.0),
		"damage": float(def.get("damage", 600.0)),
		"def": def,
		"context": DamageContext.create(DamageContext.NORMAL, &"power_mint_appease"),
	})

func _spawn_appease_split_peas(def: Dictionary, origin: Vector2, ignore_id: int) -> void:
	var count := int(def.get("split_count", 10))
	var child_actor := str(def.get("child_actor", ""))
	var child_scale := float(def.get("child_scale", 0.38))
	var base_speed := float(def.get("child_speed", 560.0))
	var child_dmg := float(def.get("split_damage", 90.0))
	for i in count:
		var child := _create_actor_player(child_actor, Vector2.ONE * child_scale)
		if child == null:
			continue
		var frac := (float(i) / float(maxi(1, count - 1))) - 0.5
		var angle := deg_to_rad(frac * 64.0)
		var speed := base_speed * (0.92 + 0.18 * (1.0 - absf(frac) * 2.0))
		var vel := Vector2(cos(angle), sin(angle)) * speed
		child.position = origin + Vector2(8.0, frac * 22.0)
		child.rotation = angle
		child.modulate = Color(1.0, 1.0, 1.0, 0.9)
		child.z_index = 5
		child.play_clip("Idle", true)
		_mint_lane_shots.append({
			"shot_type": "split_pea",
			"node": child,
			"velocity": vel,
			"damage": child_dmg,
			"ignore_id": ignore_id,
			"age": 0.0,
			"def": def,
			"context": DamageContext.create(DamageContext.NORMAL, &"power_mint_appease"),
		})

func _spawn_spear_saw(def: Dictionary, row: int) -> void:
	var speed := float(def.get("saw_speed", 440.0))
	var dps := float(def.get("saw_dps", 900.0))
	var lane_y: float = world.grid.foot(Vector2i(0, row)).y - 34.0
	var start_x: float = world.grid.position.x - 24.0
	var saw := _create_actor_player(str(def.get("saw_actor", "")), Vector2.ONE * float(def.get("saw_scale", 0.42)))
	if saw == null:
		return
	saw.position = Vector2(start_x, lane_y)
	saw.modulate = Color(1.0, 1.0, 1.0, 0.9)
	saw.z_index = 5
	saw.play_clip("Idle", true)
	_mint_lane_shots.append({
		"shot_type": "spear_saw",
		"node": saw,
		"row": row,
		"velocity": Vector2(speed, 0.0),
		"dps": dps,
		"spark_cd": {},
		"def": def,
		"context": DamageContext.create(DamageContext.CRUSH, &"power_mint_spear"),
	})

func _advance_mint_lane_shots(seconds: float) -> void:
	var lawn_min_y: float = world.grid.position.y - 60.0
	var lawn_max_y: float = world.grid.position.y + float(world.grid.rows) * float(world.grid.cell_size.y) + 60.0
	var despawn_x: float = world.grid.position.x + float(world.grid.columns) * float(world.grid.cell_size.x) + 120.0
	var max_knock_x: float = world.grid.position.x + float(world.grid.columns) * float(world.grid.cell_size.x) - 18.0
	for i in range(_mint_lane_shots.size() - 1, -1, -1):
		var shot: Dictionary = _mint_lane_shots[i]
		var node: PamPlayer = shot.node
		if not is_instance_valid(node):
			_mint_lane_shots.remove_at(i)
			continue
		var shot_type := str(shot.shot_type)
		var vel: Vector2 = shot.velocity
		var prev_pos := node.position
		node.position += vel * seconds
		node.advance_seconds(seconds)
		if shot_type == "giant_pea":
			var row := int(shot.row)
			var hit_zombie: LawnZombie = null
			for zombie: LawnZombie in world.zombies.duplicate():
				if not zombie.alive or zombie.is_flinging() or zombie.charmed or zombie.row != row:
					continue
				if zombie.position.x + 36.0 >= prev_pos.x and zombie.position.x - 36.0 <= node.position.x:
					if hit_zombie == null or zombie.position.x < hit_zombie.position.x:
						hit_zombie = zombie
			if hit_zombie != null:
				var hit_id := hit_zombie.get_instance_id()
				var hit_pos := hit_zombie.get_body_center()
				hit_zombie.take_damage(float(shot.damage), shot.context)
				hits_count += 1
				var def: Dictionary = shot.def
				_spawn_actor_burst(str(def.get("splat_actor", "")), "Play", hit_pos, float(def.get("splat_scale", 0.40)), 0.85, true)
				_spawn_appease_split_peas(def, hit_pos, hit_id)
				node.queue_free()
				_mint_lane_shots.remove_at(i)
				continue
		elif shot_type == "split_pea":
			shot.age = float(shot.age) + seconds
			var ignore_id := int(shot.ignore_id)
			var hit_child := false
			for zombie: LawnZombie in world.zombies.duplicate():
				if not zombie.alive or zombie.is_flinging() or zombie.charmed:
					continue
				if zombie.get_instance_id() == ignore_id and float(shot.age) < 0.08:
					continue
				if zombie.get_body_rect().grow(14.0).has_point(node.position):
					zombie.take_damage(float(shot.damage), shot.context)
					hits_count += 1
					_spawn_mint_vfx(shot.def, node.position, true)
					hit_child = true
					break
			if hit_child:
				node.queue_free()
				_mint_lane_shots.remove_at(i)
				continue
		elif shot_type == "spear_saw":
			var row := int(shot.row)
			var dps := float(shot.dps)
			var spark_cd: Dictionary = shot.spark_cd
			for zid_key in spark_cd.keys():
				spark_cd[zid_key] = float(spark_cd[zid_key]) - seconds
				if float(spark_cd[zid_key]) <= 0.0:
					spark_cd.erase(zid_key)
			var def: Dictionary = shot.def
			for zombie: LawnZombie in world.zombies.duplicate():
				if not zombie.alive or zombie.is_flinging() or zombie.charmed or zombie.row != row:
					continue
				if absf(zombie.position.x - node.position.x) <= 44.0:
					zombie.take_damage(dps * seconds, shot.context)
					if zombie.alive and not zombie.is_airborne():
						zombie.position.x = minf(max_knock_x, zombie.position.x + vel.x * seconds * 0.25)
					hits_count += 1
					var zid := zombie.get_instance_id()
					if not spark_cd.has(zid):
						spark_cd[zid] = 0.18
						_spawn_actor_burst(str(def.get("hit_actor", "")), "Idle", zombie.get_body_center(), float(def.get("hit_scale", 0.45)), 0.82, true)
		if node.position.x > despawn_x or node.position.y < lawn_min_y or node.position.y > lawn_max_y:
			node.queue_free()
			_mint_lane_shots.remove_at(i)

func _ignite_pepper_lane(def: Dictionary, row: int) -> void:
	var duration := float(def.get("fire_duration", 4.5))
	var dps := float(def.get("fire_dps", 225.0))
	var ground_actor := str(def.get("explosion_actor", ""))
	var ground_scale := float(def.get("explosion_scale", 0.48))
	var gr_off: Array = def.get("vfx_offset", [-8.0, 44.0])
	var ground_offset := Vector2(float(gr_off[0]), float(gr_off[1])) if gr_off.size() >= 2 else Vector2(-8.0, 44.0)
	var players: Array[PamPlayer] = []
	for col in world.grid.columns:
		var s := ground_scale * _rng.randf_range(0.88, 1.06)
		var gf := _create_actor_player(ground_actor, Vector2.ONE * s)
		if gf != null:
			gf.position = world.grid.foot(Vector2i(col, row)) - Vector2(0.0, 26.0) + ground_offset + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-3.0, 3.0))
			gf.modulate = Color(1.0, 1.0, 1.0, 0.72)
			gf.z_index = 2
			gf.play_clip("Idle", true)
			gf.advance_seconds(_rng.randf_range(0.0, 0.55))
			players.append(gf)
	_pepper_lanes.append({
		"row": row,
		"remaining": duration,
		"dps": dps,
		"players": players,
	})

func _advance_pepper_lanes(seconds: float) -> void:
	if _pepper_lanes.is_empty():
		return
	var ctx := DamageContext.create(DamageContext.FIRE, &"power_mint_pepper")
	for i in range(_pepper_lanes.size() - 1, -1, -1):
		var lane: Dictionary = _pepper_lanes[i]
		lane.remaining = float(lane.remaining) - seconds
		var players: Array = lane.players
		if float(lane.remaining) <= 0.0:
			for p in players:
				if is_instance_valid(p):
					p.queue_free()
			_pepper_lanes.remove_at(i)
			continue
		var fade := minf(1.0, float(lane.remaining) / 0.65)
		for p in players:
			if is_instance_valid(p):
				(p as PamPlayer).advance_seconds(seconds)
				(p as PamPlayer).modulate = Color(1.0, 1.0, 1.0, 0.82 * fade)
		var row := int(lane.row)
		var dmg := float(lane.dps) * seconds
		for zombie in _find_zombies_in_row(row):
			zombie.take_damage(dmg, ctx)
			hits_count += 1

func _process_toss_segment(from_pos: Vector2, to_pos: Vector2) -> void:
	var def: Dictionary = definitions.toss
	var delta := to_pos - from_pos
	if delta.length() < float(def.get("min_swipe_px", 5.0)):
		return
	var crossed := _find_zombies_crossing_segment(from_pos, to_pos)
	if crossed.is_empty():
		return
	var wind := _create_actor_player(str(def.get("wind_actor", "")), Vector2.ONE * float(def.get("wind_scale", 0.45)))
	if wind != null:
		wind.position = from_pos
		wind.rotation = delta.angle()
		_retire_player(wind, "Play")
	var context := DamageContext.create(DamageContext.CRUSH, &"power_toss")
	for zombie in crossed:
		var zid := zombie.get_instance_id()
		if _tossed_in_stroke.has(zid):
			continue
		_tossed_in_stroke[zid] = true
		if zombie.is_airborne():
			zombie.fling_offscreen(delta, float(def.get("fling_speed", 1080.0)), context)
			hits_count += 1
		else:
			var col_step := 1 if delta.x >= 0.0 else -1
			var row_step := 0
			if absf(delta.y) > absf(delta.x) * 0.85:
				row_step = 1 if delta.y > 0.0 else -1
			var current_cell: Vector2i = world.grid.cell_at(zombie.position)
			var next_col := clampi(current_cell.x + col_step, 0, world.grid.columns - 1)
			var next_row := clampi(zombie.row + row_step, 0, world.grid.rows - 1)
			var target_pos: Vector2 = world.grid.foot(Vector2i(next_col, next_row))
			target_pos.x = clampf(zombie.position.x + float(col_step) * float(world.grid.cell_size.x), world.grid.position.x + 24.0, world.grid.position.x + float(world.grid.columns) * float(world.grid.cell_size.x) - 20.0)
			zombie.launch_leap(target_pos, next_row, float(def.get("leap_duration", 0.65)), float(def.get("leap_height", 105.0)))
			zombie.take_damage(float(def.get("leap_damage", 40.0)), context)
			hits_count += 1

func _ensure_finger_vfx(kind: String, at: Vector2) -> void:
	if is_instance_valid(_finger_player) and _finger_kind == kind:
		_finger_player.position = at
		return
	_release_finger_vfx()
	var def: Dictionary = definitions.get(kind, {})
	var scale_val := float(def.get("finger_scale", 0.7))
	_finger_player = _create_actor_player(str(def.get("finger_actor", "")), Vector2.ONE * scale_val)
	if _finger_player != null:
		_finger_kind = kind
		_finger_player.position = at
		_finger_player.play_clip("Idle", true)

func _release_finger_vfx() -> void:
	if is_instance_valid(_finger_player):
		_retire_player(_finger_player, "Die")
	_finger_player = null
	_finger_kind = ""

func _release_point_vfx() -> void:
	for pt in _point_players:
		_retire_player(pt, "Die")
	_point_players.clear()

func _create_actor_player(actor_path: String, scale_vec: Vector2) -> PamPlayer:
	if actor_path.is_empty():
		return null
	var player := ActorAnimationFactory.create({"animation": actor_path, "display_scale": 1.0})
	if player == null:
		return null
	player.scale = scale_vec
	player.set_process(false)
	ensure_root().add_child(player)
	return player

func _retire_player(player: PamPlayer, clip_name: String) -> void:
	if not is_instance_valid(player):
		return
	if player.clips.has(clip_name):
		player.play_clip(clip_name, false)
		_transient_players.append(player)
	else:
		player.queue_free()

func _advance_transient_players(seconds: float) -> void:
	for i in range(_transient_players.size() - 1, -1, -1):
		var player: PamPlayer = _transient_players[i]
		if not is_instance_valid(player):
			_transient_players.remove_at(i)
			continue
		player.advance_seconds(seconds)
		if not player.playing:
			player.queue_free()
			_transient_players.remove_at(i)

func _is_near_lawn(at: Vector2) -> bool:
	var cell_size: Vector2 = world.grid.cell_size
	var origin: Vector2 = world.grid.position
	var pad := Vector2(cell_size.x * 0.75, cell_size.y * 0.5)
	var size := Vector2(float(world.grid.columns), float(world.grid.rows)) * cell_size
	return Rect2(origin - pad, size + pad * 2.0).has_point(at)

func _get_lawn_rect() -> Rect2:
	var origin: Vector2 = world.grid.position
	var cell_size: Vector2 = world.grid.cell_size
	return Rect2(origin, Vector2(float(world.grid.columns), float(world.grid.rows)) * cell_size)

func _get_area_rect(at: Vector2, kind: String) -> Rect2:
	var cells: Array = definitions[kind].get("radius_cells", [3.0, 3.0])
	var size := Vector2(float(cells[0]) * world.grid.cell_size.x, float(cells[1]) * world.grid.cell_size.y)
	return Rect2(at - size * 0.5, size)

func _get_lane_rect(at: Vector2) -> Rect2:
	var origin: Vector2 = world.grid.position
	var cell_size: Vector2 = world.grid.cell_size
	var row := clampi(world.grid.cell_at(at).y, 0, world.grid.rows - 1)
	return Rect2(origin.x, origin.y + float(row) * cell_size.y, float(world.grid.columns) * cell_size.x, cell_size.y)

func _get_lane_from_cursor_rect(at: Vector2) -> Rect2:
	var origin: Vector2 = world.grid.position
	var cell_size: Vector2 = world.grid.cell_size
	var row := clampi(world.grid.cell_at(at).y, 0, world.grid.rows - 1)
	var right_x := origin.x + float(world.grid.columns) * cell_size.x
	var start_x := clampf(at.x, origin.x, right_x - cell_size.x * 0.5)
	return Rect2(start_x, origin.y + float(row) * cell_size.y, right_x - start_x, cell_size.y)

func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(world.grid.position + Vector2(cell) * world.grid.cell_size, world.grid.cell_size)

func _find_all_enemy_zombies_sorted(at: Vector2) -> Array[LawnZombie]:
	var result: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies.duplicate():
		if zombie.alive and not zombie.is_flinging() and not zombie.charmed:
			result.append(zombie)
	result.sort_custom(func(a: LawnZombie, b: LawnZombie) -> bool:
		return a.get_body_center().distance_squared_to(at) < b.get_body_center().distance_squared_to(at)
	)
	return result

func _find_zombies_in_area(at: Vector2, kind: String) -> Array[LawnZombie]:
	var area := _get_area_rect(at, kind)
	var result: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies.duplicate():
		if zombie.alive and not zombie.is_flinging() and not zombie.charmed and area.intersects(zombie.get_body_rect()):
			result.append(zombie)
	return result

func _find_zombies_in_row(row: int) -> Array[LawnZombie]:
	var result: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies.duplicate():
		if zombie.alive and not zombie.is_flinging() and not zombie.charmed and zombie.row == row:
			result.append(zombie)
	return result

func _find_zombies_near_point(at: Vector2, radius: float) -> Array[LawnZombie]:
	var area := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	var result: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies.duplicate():
		if zombie.alive and not zombie.is_flinging() and not zombie.charmed and area.intersects(zombie.get_body_rect()):
			result.append(zombie)
	return result

func _find_zombies_crossing_segment(p0: Vector2, p1: Vector2) -> Array[LawnZombie]:
	var result: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies.duplicate():
		if not zombie.alive or zombie.is_flinging() or zombie.charmed:
			continue
		var rect := zombie.get_body_rect().grow(18.0)
		if _segment_intersects_rect(p0, p1, rect):
			result.append(zombie)
	return result

func _segment_intersects_rect(p0: Vector2, p1: Vector2, rect: Rect2) -> bool:
	if rect.has_point(p0) or rect.has_point(p1):
		return true
	var edges := [
		[rect.position, rect.position + Vector2(rect.size.x, 0.0)],
		[rect.position + Vector2(rect.size.x, 0.0), rect.end],
		[rect.end, rect.position + Vector2(0.0, rect.size.y)],
		[rect.position + Vector2(0.0, rect.size.y), rect.position],
	]
	for edge in edges:
		if Geometry2D.segment_intersects_segment(p0, p1, edge[0], edge[1]) != null:
			return true
	return false

func _refresh_overlay() -> void:
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


class _PowerupOverlay extends Node2D:
	var system: PowerupSystem

	func _draw() -> void:
		if system == null or system.world == null:
			return
		var kind := system.active_kind if not system.active_kind.is_empty() else system.selected
		if kind.is_empty() or not system.definitions.has(kind):
			return
		var def: Dictionary = system.definitions[kind]
		var color := Color(str(def.get("timer_color", "#ffffff")))
		var at := system.pointer_pos
		if at == Vector2.ZERO and system.world.has_method("get_global_mouse_position"):
			at = system.world.get_global_mouse_position()
		if not system._is_near_lawn(at):
			return
		if system.is_mint(kind):
			var mode := str(def.get("reticle_mode", "area"))
			if mode == "lawn":
				var lawn := system._get_lawn_rect()
				draw_rect(lawn, Color(color, 0.10))
				draw_rect(lawn, Color(color, 0.65), false, 2.5)
				if str(def.get("mint_effect", "")) == "pepper":
					var lane := system._get_lane_rect(at)
					draw_rect(lane, Color(color, 0.14))
				else:
					draw_circle(at, 26.0, Color(color, 0.16))
					draw_arc(at, 26.0, 0.0, TAU, 28, Color(color, 0.8), 2.0)
			elif mode == "lane_from_cursor":
				var ray := system._get_lane_from_cursor_rect(at)
				draw_rect(ray, Color(color, 0.14))
				draw_rect(ray, Color(color, 0.72), false, 2.0)
				var launch_pt := Vector2(ray.position.x, ray.position.y + ray.size.y * 0.5)
				draw_circle(launch_pt, 22.0, Color(color, 0.25))
				draw_arc(launch_pt, 22.0, 0.0, TAU, 24, Color(color, 0.9), 2.5)
			elif mode == "point":
				draw_circle(at, 64.0, Color(color, 0.14))
				draw_arc(at, 64.0, 0.0, TAU, 36, Color(color, 0.8), 2.5)
			else:
				var rect := system._get_area_rect(at, kind)
				draw_rect(rect, Color(color, 0.14 if system.pointer_down else 0.08))
				draw_rect(rect, Color(color, 0.65), false, 2.0)
				if str(def.get("mint_effect", "")) == "arma":
					draw_rect(system._get_lawn_rect(), Color(color, 0.32), false, 1.5)
		elif kind in ["zap", "flame"]:
			var rect := system._get_area_rect(at, kind)
			draw_rect(rect, Color(color, 0.14 if system.pointer_down else 0.08))
			draw_rect(rect, Color(color, 0.65), false, 2.0)
		elif kind == "snow":
			var radius := float(def.get("splash_radius", 78.0))
			draw_circle(at, radius, Color(color, 0.14 if system.pointer_down else 0.08))
			draw_arc(at, radius, 0.0, TAU, 36, Color(color, 0.7), 2.0)
		elif kind == "toss":
			draw_circle(at, 22.0, Color(color, 0.18))
			draw_arc(at, 22.0, 0.0, TAU, 24, Color(color, 0.8), 2.0)
			if system.pointer_down and (at - system.prev_pointer_pos).length() > 3.0:
				draw_line(system.prev_pointer_pos, at, Color(color, 0.85), 4.0)
