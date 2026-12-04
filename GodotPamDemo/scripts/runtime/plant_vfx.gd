class_name PlantVfx
extends RefCounted
## Reusable plant combat VFX manager: transient DragonBones effects, animated projectiles,
## procedural chain-lightning/laser beam overlays, and persistent tile liquids.
## Driven strictly by LevelSession's fixed-step clock and cleared on reset_level().

var world: Node
var _root: Node2D
var _overlay: _BeamOverlay
var _transient_effects: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _tile_liquids: Array[Dictionary] = []

func _init(session: Node) -> void:
	world = session

func ensure_root() -> Node2D:
	if is_instance_valid(_root):
		return _root
	var existing := world.get_node_or_null("PlantVfxRoot") as Node2D
	if existing != null:
		_root = existing
	else:
		_root = Node2D.new()
		_root.name = "PlantVfxRoot"
		world.add_child(_root)
	_root.z_index = 420
	if not is_instance_valid(_overlay):
		_overlay = _BeamOverlay.new()
		_overlay.name = "PlantBeamOverlay"
		_overlay.manager = self
		_overlay.z_index = 20
		_root.add_child(_overlay)
	return _root

func reset() -> void:
	_transient_effects.clear()
	_beams.clear()
	_tile_liquids.clear()
	if is_instance_valid(_root):
		for child in _root.get_children():
			if child == _overlay:
				continue
			child.visible = false
			child.queue_free()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()

func get_active_effect_count() -> int:
	return _transient_effects.size() + _beams.size() + _tile_liquids.size()

func get_tile_liquid_count() -> int:
	return _tile_liquids.size()

func create_projectile_player(actor_path: String, clip_name: String = "", scale_vec: Vector2 = Vector2.ONE * 0.45) -> PamPlayer:
	if actor_path.is_empty():
		return null
	var player := ActorAnimationFactory.create({"animation": actor_path, "display_scale": 1.0})
	if player == null:
		return null
	player.scale = scale_vec
	player.set_process(false)
	var chosen := _resolve_clip(player, clip_name)
	if not chosen.is_empty():
		player.play_clip(chosen, true)
	return player

func spawn_effect(actor_path: String, world_pos: Vector2, options: Dictionary = {}) -> PamPlayer:
	if actor_path.is_empty():
		return null
	var player := ActorAnimationFactory.create({"animation": actor_path, "display_scale": 1.0})
	if player == null:
		return null
	var base_scale := float(options.get("scale", 0.45))
	var scale_x := float(options.get("scale_x", base_scale))
	var scale_y := float(options.get("scale_y", base_scale))
	if bool(options.get("flip_x", false)):
		scale_x = -absf(scale_x)
	player.scale = Vector2(scale_x, scale_y)
	player.position = world_pos
	player.rotation = float(options.get("rotation", 0.0))
	player.z_index = int(options.get("z_index", 10))
	if options.has("modulate"):
		var m: Variant = options.modulate
		if m is Color:
			player.modulate = m
		elif m is Array and m.size() >= 3:
			player.modulate = Color(float(m[0]), float(m[1]), float(m[2]), float(m[3]) if m.size() >= 4 else 1.0)
	player.set_process(false)
	ensure_root().add_child(player)
	var loop_duration := float(options.get("duration", 0.0))
	var clip := _resolve_clip(player, str(options.get("clip", "")))
	if not clip.is_empty():
		player.play_clip(clip, loop_duration > 0.0)
	_transient_effects.append({
		"player": player,
		"speed": maxf(0.1, float(options.get("speed_scale", 1.0))),
		"remaining": loop_duration,
		"timed": loop_duration > 0.0,
		"fade_out": float(options.get("fade_out", 0.0)),
	})
	return player

func spawn_beam(points: PackedVector2Array, color: Color, width: float = 8.0, duration: float = 0.22, jagged: bool = false) -> void:
	if points.size() < 2:
		return
	ensure_root()
	_beams.append({
		"points": points,
		"color": color,
		"width": width,
		"life": duration,
		"max_life": maxf(0.02, duration),
		"jagged": jagged,
	})
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()

func spawn_tile_liquid(config: Dictionary, cell: Vector2i, world_pos: Vector2, damage_context: RefCounted = null) -> void:
	var actor_path := str(config.get("vfx_actor", ""))
	if actor_path.is_empty():
		return
	# Refresh existing liquid of the same actor on the same cell to prevent stacking clutter.
	for existing in _tile_liquids:
		if existing.cell == cell and str(existing.actor_path) == actor_path and not bool(existing.retiring):
			existing.remaining = maxf(float(existing.remaining), float(config.get("duration", 5.0)))
			return
	var player := ActorAnimationFactory.create({"animation": actor_path, "display_scale": 1.0})
	if player == null:
		return
	var s := float(config.get("scale", 0.36))
	player.scale = Vector2(s, s)
	player.position = world_pos
	player.z_index = -30
	player.set_process(false)
	ensure_root().add_child(player)
	var start_clip := "Spawn" if player.clips.has("Spawn") else _resolve_clip(player, str(config.get("clip", "Idle")))
	var idle_clip := "Idle" if player.clips.has("Idle") else start_clip
	player.play_clip(start_clip, start_clip == idle_clip)
	_tile_liquids.append({
		"player": player,
		"actor_path": actor_path,
		"cell": cell,
		"row": cell.y,
		"position": world_pos,
		"radius_x": float(config.get("radius_x", 44.0)),
		"remaining": float(config.get("duration", 5.0)),
		"dps": float(config.get("dps", 0.0)),
		"chill_duration": float(config.get("chill_duration", 0.0)),
		"chill_factor": float(config.get("chill_factor", 0.5)),
		"stun_duration": float(config.get("stun_duration", 0.0)),
		"poison_duration": float(config.get("poison_duration", 0.0)),
		"poison_dps": float(config.get("poison_dps", 0.0)),
		"damage_context": damage_context,
		"idle_clip": idle_clip,
		"retiring": false,
	})

func advance(seconds: float) -> void:
	if seconds <= 0.0:
		return
	for i in range(_transient_effects.size() - 1, -1, -1):
		var item: Dictionary = _transient_effects[i]
		var player: PamPlayer = item.player
		if not is_instance_valid(player):
			_transient_effects.remove_at(i)
			continue
		player.advance_seconds(seconds * float(item.speed))
		if bool(item.timed):
			item.remaining = float(item.remaining) - seconds
			var fade := float(item.fade_out)
			if fade > 0.0 and float(item.remaining) < fade:
				player.modulate.a = clampf(float(item.remaining) / fade, 0.0, 1.0)
			if float(item.remaining) <= 0.0:
				player.queue_free()
				_transient_effects.remove_at(i)
		elif not player.playing:
			player.queue_free()
			_transient_effects.remove_at(i)

	if not _beams.is_empty():
		for i in range(_beams.size() - 1, -1, -1):
			var beam: Dictionary = _beams[i]
			beam.life = float(beam.life) - seconds
			if float(beam.life) <= 0.0:
				_beams.remove_at(i)
		if is_instance_valid(_overlay):
			_overlay.queue_redraw()

	for i in range(_tile_liquids.size() - 1, -1, -1):
		var liquid: Dictionary = _tile_liquids[i]
		var player: PamPlayer = liquid.player
		if not is_instance_valid(player):
			_tile_liquids.remove_at(i)
			continue
		player.advance_seconds(seconds)
		if bool(liquid.retiring):
			if not player.playing:
				player.queue_free()
				_tile_liquids.remove_at(i)
			continue
		if not player.playing and player.current_clip != str(liquid.idle_clip) and player.clips.has(str(liquid.idle_clip)):
			player.play_clip(str(liquid.idle_clip), true)
		var lpos: Vector2 = liquid.position
		var rx := float(liquid.radius_x)
		var lrow := int(liquid.row)
		var dps := float(liquid.dps)
		var chill_d := float(liquid.chill_duration)
		var chill_f := float(liquid.chill_factor)
		var stun_d := float(liquid.stun_duration)
		var poison_d := float(liquid.poison_duration)
		var poison_dps := float(liquid.poison_dps)
		var ctx: Variant = liquid.damage_context
		for zombie: LawnZombie in world.zombies.duplicate():
			if not zombie.alive or zombie.is_airborne() or zombie.charmed or zombie.row != lrow:
				continue
			if absf(zombie.position.x - lpos.x) <= rx:
				if chill_d > 0.0:
					zombie.apply_chill(chill_d, chill_f)
				if stun_d > 0.0 and zombie.stun_remaining <= 0.0:
					zombie.apply_stun(stun_d, false)
				if poison_d > 0.0 and poison_dps > 0.0:
					zombie.apply_poison(poison_d, poison_dps)
				if dps > 0.0:
					zombie.take_damage(dps * seconds, ctx)
		liquid.remaining = float(liquid.remaining) - seconds
		if float(liquid.remaining) <= 0.0:
			liquid.retiring = true
			if player.clips.has("Fade"):
				player.play_clip("Fade", false)
			else:
				player.queue_free()
				_tile_liquids.remove_at(i)

func _resolve_clip(player: PamPlayer, preferred: String) -> String:
	if not preferred.is_empty() and player.clips.has(preferred):
		return preferred
	if player.clips.has(player.animation_asset.default_clip):
		return player.animation_asset.default_clip
	if not player.clips.is_empty():
		return str(player.clips.keys()[0])
	return ""

class _BeamOverlay extends Node2D:
	var manager: RefCounted

	func _exit_tree() -> void:
		manager = null

	func _draw() -> void:
		if manager == null or manager._beams.is_empty():
			return
		for beam: Dictionary in manager._beams:
			var alpha := clampf(float(beam.life) / float(beam.max_life), 0.0, 1.0)
			var pts: PackedVector2Array = beam.points
			var col: Color = beam.color
			var w := float(beam.width)
			var outer := Color(col.r, col.g, col.b, col.a * alpha * 0.42)
			var mid := Color(col.r, col.g, col.b, col.a * alpha * 0.88)
			var core := Color(1.0, 1.0, 1.0, alpha * 0.95)
			if bool(beam.jagged):
				var poly := PackedVector2Array()
				for i in range(pts.size() - 1):
					var a := pts[i]
					var b := pts[i + 1]
					var dir := b - a
					var perp := Vector2(-dir.y, dir.x).normalized()
					var steps := maxi(3, int(dir.length() / 36.0))
					poly.append(a)
					for s in range(1, steps):
						var t := float(s) / float(steps)
						var jitter := sin(t * 21.0 + float(beam.life) * 65.0 + float(i) * 3.1) * 11.0
						poly.append(a.lerp(b, t) + perp * jitter)
				poly.append(pts[pts.size() - 1])
				draw_polyline(poly, outer, w * 2.4, true)
				draw_polyline(poly, mid, w * 1.15, true)
				draw_polyline(poly, core, maxf(2.0, w * 0.42), true)
			else:
				draw_polyline(pts, outer, w * 2.3, true)
				draw_polyline(pts, mid, w * 1.1, true)
				draw_polyline(pts, core, maxf(2.5, w * 0.45), true)
