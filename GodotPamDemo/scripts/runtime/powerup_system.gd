class_name PowerupSystem
extends RefCounted
## Reusable PvZ2 PowerUp (金手指) runtime: zap, toss, flame, snow.
## Driven strictly by LevelSession's fixed-step clock and cleaned up on reset_level().

var world: Node
var catalog_path := "res://data/powerups.json"
var order: Array[String] = []
var definitions: Dictionary = {}
var cooldowns: Dictionary = {}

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
var _point_players: Array[PamPlayer] = []
var _transient_players: Array[PamPlayer] = []
var _snowballs: Array[Dictionary] = []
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
	definitions.clear()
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
	pointer_down = false
	pointer_pos = Vector2.ZERO
	prev_pointer_pos = Vector2.ZERO
	uses_count = 0
	hits_count = 0
	_snow_accumulator = 0.0
	_last_flame_cell = Vector2i(-1, -1)
	_tossed_in_stroke.clear()
	_rng.seed = int(world.level_data.get("random_seed", 41)) + 901
	for kind in order:
		cooldowns[kind] = 0.0
	_finger_player = null
	_finger_kind = ""
	_point_players.clear()
	_transient_players.clear()
	_snowballs.clear()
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

func select(kind: String) -> bool:
	if not definitions.has(kind):
		return false
	if is_locked() and kind != active_kind:
		return false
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

	if active_kind.is_empty():
		if selected == "toss":
			# Toss starts either once a swipe hits a zombie, or if pressed directly over a zombie.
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
			if selected == "toss":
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
	for kind in order:
		if float(cooldowns.get(kind, 0.0)) > 0.0:
			cooldowns[kind] = maxf(0.0, float(cooldowns[kind]) - seconds)
	_advance_transient_players(seconds)
	_advance_bursts(seconds)
	_advance_snowballs(seconds)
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
		if active_remaining <= 0.0:
			_finish_active()
	else:
		if is_instance_valid(_finger_player):
			_finger_player.advance_seconds(seconds)
	_refresh_overlay()

func get_snapshot() -> Dictionary:
	return {
		"order": order.duplicate(),
		"selected": selected,
		"active": active_kind,
		"active_remaining": active_remaining,
		"active_total": active_total,
		"cooldowns": cooldowns.duplicate(),
		"uses": uses_count,
		"hits": hits_count,
	}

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
	uses_count += 1

func _finish_active() -> void:
	var finished_kind := active_kind
	end_stroke()
	if not bypass_cooldown and definitions.has(finished_kind):
		cooldowns[finished_kind] = float(definitions[finished_kind].get("cooldown", 6.0))
	active_kind = ""
	active_remaining = 0.0
	active_total = 0.0
	selected = ""
	_refresh_overlay()

func _on_stroke_active_start(at: Vector2) -> void:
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

	var cell: Vector2i = world.grid.cell_at(pointer_pos)
	if world.grid.contains(cell):
		_ignite_flame_cell(cell, cell != _last_flame_cell)
		_last_flame_cell = cell

func _ignite_flame_cell(cell: Vector2i, spawn_burst: bool = true) -> void:
	var def: Dictionary = definitions.flame
	var duration := float(def.get("ground_duration", 4.5))
	var existing: Dictionary = {}
	for gf: Dictionary in _ground_fires:
		if gf.cell == cell:
			existing = gf
			break
	if not existing.is_empty():
		existing.remaining = duration
	else:
		var max_tiles := int(def.get("ground_max_tiles", 12))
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
			if zombie.alive and not zombie.is_airborne() and cell_rect.intersects(zombie.get_body_rect()):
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
		"target": target_pos,
		"elapsed": 0.0,
		"duration": maxf(0.15, float(def.get("flight_duration", 0.36))),
		"damage": float(def.get("damage", 350.0)),
		"splash_radius": float(def.get("splash_radius", 78.0)),
		"chill_duration": float(def.get("chill_duration", 5.0)),
		"chill_factor": float(def.get("chill_factor", 0.5)),
	})

func _advance_snowballs(seconds: float) -> void:
	for i in range(_snowballs.size() - 1, -1, -1):
		var ball: Dictionary = _snowballs[i]
		ball.elapsed = float(ball.elapsed) + seconds
		var t := clampf(float(ball.elapsed) / float(ball.duration), 0.0, 1.0)
		var ground: Vector2 = (ball.start as Vector2).lerp(ball.target as Vector2, t)
		var arc := 4.0 * 140.0 * t * (1.0 - t)
		if is_instance_valid(ball.node):
			ball.node.position = ground + Vector2(0.0, -arc)
			ball.sprite.rotation += 10.0 * seconds
		if t >= 1.0:
			_detonate_snowball(ball)
			if is_instance_valid(ball.node):
				ball.node.queue_free()
			_snowballs.remove_at(i)

func _detonate_snowball(ball: Dictionary) -> void:
	var def: Dictionary = definitions.snow
	var at: Vector2 = ball.target
	var radius := float(ball.splash_radius)
	var context := DamageContext.create(DamageContext.ICE, &"power_snow")
	for zombie: LawnZombie in world.zombies.duplicate():
		if zombie.alive and not zombie.is_flinging():
			var dist := zombie.get_body_center().distance_to(at)
			if dist <= radius + 28.0:
				zombie.apply_chill(float(ball.chill_duration), float(ball.chill_factor))
				zombie.take_damage(float(ball.damage), context)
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

func _create_actor_player(actor_path: String, player_scale: Vector2) -> PamPlayer:
	if actor_path.is_empty():
		return null
	var player := ActorAnimationFactory.create({"animation": actor_path, "display_scale": 1.0})
	if player == null:
		return null
	player.scale = player_scale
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

func _get_area_rect(at: Vector2, kind: String) -> Rect2:
	var cells: Array = definitions[kind].get("radius_cells", [3.0, 3.0])
	var size := Vector2(float(cells[0]) * world.grid.cell_size.x, float(cells[1]) * world.grid.cell_size.y)
	return Rect2(at - size * 0.5, size)

func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(world.grid.position + Vector2(cell) * world.grid.cell_size, world.grid.cell_size)

func _find_zombies_in_area(at: Vector2, kind: String) -> Array[LawnZombie]:
	var area := _get_area_rect(at, kind)
	var result: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies.duplicate():
		if zombie.alive and not zombie.is_flinging() and area.intersects(zombie.get_body_rect()):
			result.append(zombie)
	return result

func _find_zombies_near_point(at: Vector2, radius: float) -> Array[LawnZombie]:
	var area := Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	var result: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies.duplicate():
		if zombie.alive and not zombie.is_flinging() and area.intersects(zombie.get_body_rect()):
			result.append(zombie)
	return result

func _find_zombies_crossing_segment(p0: Vector2, p1: Vector2) -> Array[LawnZombie]:
	var result: Array[LawnZombie] = []
	for zombie: LawnZombie in world.zombies.duplicate():
		if not zombie.alive or zombie.is_flinging():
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
		if kind in ["zap", "flame"]:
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
