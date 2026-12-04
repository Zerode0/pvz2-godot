class_name CombatSystem
extends RefCounted

const TORCHWOOD_FIRE_ACTOR := "res://assets/plant_vfx/actors/prj_pea_fire_yellow.json"
const TORCHWOOD_FIRE_SPLAT := "res://assets/plant_vfx/actors/par_pea_fire_yellow.json"
const FLYING_ZOMBIE_KEYWORDS := ["seagull", "pelican", "balloon", "jetpack", "bug", "parrot", "dodo", "blastronaut", "flying", "imp_cannon", "kite"]

var world: Node
var vfx: PlantVfx
var _pending_bursts: Array[Dictionary] = []
var _sticky_bombs: Array[Dictionary] = []

func _init(session: Node) -> void:
	world = session
	vfx = PlantVfx.new(session)

func reset() -> void:
	_pending_bursts.clear()
	_sticky_bombs.clear()
	if vfx != null:
		vfx.reset()

func advance(seconds: float) -> void:
	advance_deaths(seconds)
	_advance_pending_bursts(seconds)
	_advance_sticky_bombs(seconds)
	for plant: LawnPlant in world.plants.values().duplicate():
		if not is_instance_valid(plant) or not plant.alive:
			continue
		var has_target := _prepare_plant_target(plant)
		plant.advance(seconds, has_target)
	for zombie: LawnZombie in world.zombies.duplicate():
		if not zombie.alive:
			continue
		var target: LawnPlant = null
		var enemy_zombie: LawnZombie = null
		if not zombie.is_airborne():
			if zombie.charmed:
				enemy_zombie = _find_zombie_enemy(zombie)
			else:
				target = _find_zombie_target(zombie)
				if target == null:
					enemy_zombie = _find_zombie_enemy(zombie)
		zombie.advance(seconds, target, enemy_zombie)
		if not zombie.alive or zombie.is_airborne():
			continue
		if zombie.charmed:
			if zombie.position.x > 1520.0:
				zombie.eject_from_lawn(DamageContext.create(DamageContext.NORMAL, &"power_mint_enchant"))
			continue
		if zombie.position.x < world.grid.position.x - 24:
			var mower: LawnMower = world.mowers[zombie.row]
			if not mower.spent:
				mower.active = true
		if zombie.position.x < float(world.level_data.loss_x):
			world.set_phase(world.Phase.DEFEAT)
			return
	for mower: LawnMower in world.mowers:
		mower.advance(seconds, world.zombies.duplicate())
	_advance_projectiles(seconds)

func _find_zombie_target(zombie: LawnZombie) -> LawnPlant:
	var reach := zombie.get_attack_range()
	var target: LawnPlant = null
	for plant: LawnPlant in world.plants.values():
		if not plant.alive or plant.row != zombie.row or plant.is_untargetable_by_bite():
			continue
		var dx := zombie.position.x - plant.position.x
		if dx > -39.0 and dx < reach:
			if target == null or plant.position.x > target.position.x:
				target = plant
	return target

func _find_zombie_enemy(zombie: LawnZombie) -> LawnZombie:
	var reach := maxf(42.0, zombie.get_attack_range())
	for other: LawnZombie in world.zombies:
		if other == zombie or not other.alive or other.is_airborne() or other.row != zombie.row:
			continue
		if zombie.charmed == other.charmed:
			continue
		var dx := (other.position.x - zombie.position.x) if zombie.charmed else (zombie.position.x - other.position.x)
		if dx > -42.0 and dx < reach:
			return other
	return null

func _on_zombie_attack_impact(zombie: LawnZombie, hit_target: LawnUnit, damage: float, context: DamageContext) -> void:
	if hit_target != null or not zombie.alive or zombie.is_airborne():
		return
	var fallback: LawnUnit = _find_zombie_enemy(zombie) if zombie.charmed else _find_zombie_target(zombie)
	if fallback == null and not zombie.charmed:
		fallback = _find_zombie_enemy(zombie)
	if fallback != null and fallback.alive:
		if fallback is LawnPlant:
			(fallback as LawnPlant).last_attacker = zombie
		fallback.take_damage(damage, context)
		if fallback is LawnPlant:
			var hit_plant := fallback as LawnPlant
			hit_plant.update_damage_pose()
			hit_plant.on_bitten(zombie)

func _spawn_zombie(row: int, kind: String) -> LawnZombie:
	var zombie := LawnZombie.new()
	zombie.position = Vector2(float(world.level_data.enemy_spawn_x), world.grid.foot(Vector2i(0, row)).y)
	world.actors.add_child(zombie)
	zombie.lawn_enter_x = world.grid.position.x + float(world.grid.columns) * world.grid.cell_size.x
	zombie.entering_lawn = zombie.position.x > zombie.lawn_enter_x
	zombie.configure(kind, row, world.zombie_data[kind], world.rng)
	zombie.set_show_health(world.show_health)
	zombie.arm_broken.connect(_on_zombie_arm_broken)
	zombie.attack_impact.connect(_on_zombie_attack_impact)
	zombie.died.connect(func(unit):
		world.zombies.erase(unit)
		world.defeated += 1
		if not unit.is_queued_for_deletion():
			world.dying_zombies.append(unit))
	world.zombies.append(zombie)
	return zombie

func _on_zombie_arm_broken(zombie: LawnZombie, drop_visual: Node2D) -> void:
	if drop_visual == null:
		return
	var local_centroid: Vector2 = drop_visual.get_meta("local_centroid", Vector2(0.0, -45.0))
	if zombie.animation != null:
		drop_visual.scale = zombie.animation.scale
		var visual_offset := zombie.visual.position if zombie.visual != null else Vector2.ZERO
		drop_visual.position = zombie.position + visual_offset + zombie.animation.position + local_centroid * zombie.animation.scale
	else:
		drop_visual.position = zombie.position + Vector2(0.0, -45.0)
	world.actors.add_child(drop_visual)
	world.dropped_arms.append({
		"node": drop_visual,
		"velocity": Vector2(world.rng.randf_range(36.0, 72.0), world.rng.randf_range(-165.0, -115.0)),
		"spin": world.rng.randf_range(3.2, 5.4),
		"ground_y": zombie.position.y - 6.0,
		"bounced": false,
		"age": 0.0,
		"settled_time": 0.0,
	})

func advance_deaths(seconds: float) -> void:
	if vfx != null:
		vfx.advance(seconds)
	_advance_dropped_arms(seconds)
	for entry in world.dying_plants.duplicate():
		if not is_instance_valid(entry):
			world.dying_plants.erase(entry)
			continue
		var plant := entry as LawnPlant
		plant.advance_death(seconds)
		if plant.is_queued_for_deletion():
			world.dying_plants.erase(plant)
	for entry in world.dying_zombies.duplicate():
		if not is_instance_valid(entry):
			world.dying_zombies.erase(entry)
			continue
		var zombie := entry as LawnZombie
		zombie.advance_death(seconds)
		if zombie.is_queued_for_deletion():
			world.dying_zombies.erase(zombie)

func _advance_dropped_arms(seconds: float) -> void:
	for i in range(world.dropped_arms.size() - 1, -1, -1):
		var item: Dictionary = world.dropped_arms[i]
		var node: Node2D = item.get("node")
		if not is_instance_valid(node):
			world.dropped_arms.remove_at(i)
			continue
		item.age = float(item.age) + seconds
		var vel: Vector2 = item.velocity
		var ground_y := float(item.ground_y)
		if node.position.y < ground_y or vel.y < 0.0:
			vel.y += 560.0 * seconds
			node.position += vel * seconds
			node.rotation += float(item.spin) * seconds
			item.velocity = vel
			if node.position.y >= ground_y:
				node.position.y = ground_y
				if not bool(item.bounced):
					item.bounced = true
					item.velocity = Vector2(vel.x * 0.45, -absf(vel.y) * 0.30)
					item.spin = float(item.spin) * 0.4
				else:
					item.velocity = Vector2.ZERO
					item.spin = 0.0
		else:
			item.settled_time = float(item.settled_time) + seconds
		var fade_start := 0.55
		if float(item.settled_time) > fade_start or float(item.age) > 1.5:
			node.modulate.a = maxf(0.0, node.modulate.a - seconds / 0.45)
			if node.modulate.a <= 0.0:
				node.queue_free()
				world.dropped_arms.remove_at(i)

# --- Plant Targeting ---

func _is_hostile_zombie(zombie: LawnZombie) -> bool:
	return is_instance_valid(zombie) and zombie.alive and not zombie.is_flinging() and not zombie.charmed

func _prepare_plant_target(plant: LawnPlant) -> bool:
	var def: Dictionary = plant.definition
	var beh := str(def.behavior)
	if beh == "display" or beh == "sun":
		return false
	if beh == "block" and not bool(def.get("also_shoot", false)):
		return false
	if beh == "instant":
		var trig := str(def.get("trigger", "immediate"))
		if trig == "immediate":
			return true
		if trig == "armed_proximity" and not plant.armed:
			return false
		return _has_proximity_zombie(plant)

	var targeting := str(def.get("targeting", "lane_ahead"))
	var cell_w := float(world.grid.cell_size.x)
	var range_cells := float(def.get("range_cells", 0.0))
	var max_range := range_cells * cell_w if range_cells > 0.0 else 2000.0
	var back_range := float(def.get("back_range_cells", 0.0)) * cell_w

	match targeting:
		"always":
			return true
		"any_lane":
			for z: LawnZombie in world.zombies:
				if _is_hostile_zombie(z):
					return true
			return false
		"flying_any":
			for z: LawnZombie in world.zombies:
				if _is_hostile_zombie(z) and _is_flying_zombie(z):
					return true
			return false
		"lane_both":
			var ahead := false
			var behind := false
			for z: LawnZombie in world.zombies:
				if not _is_hostile_zombie(z) or z.row != plant.row:
					continue
				var dx := z.position.x - plant.position.x
				if dx >= -16.0 and dx <= max_range:
					ahead = true
				elif dx < -16.0 and (-dx <= back_range if back_range > 0.0 else true):
					behind = true
			if ahead and behind and plant.animation.clips.has("ShootRL"):
				plant.pending_action_clip = "ShootRL"
			elif behind and not ahead and plant.animation.clips.has("ShootL"):
				plant.pending_action_clip = "ShootL"
			elif ahead and plant.animation.clips.has("ShootR"):
				plant.pending_action_clip = "ShootR"
			return ahead or behind
		"three_lanes":
			var has_u := false
			var has_m := false
			var has_d := false
			for z: LawnZombie in world.zombies:
				if not _is_hostile_zombie(z):
					continue
				var dr := z.row - plant.row
				var dx := z.position.x - plant.position.x
				if abs(dr) <= 1 and dx >= -20.0 and dx <= max_range:
					if dr == -1:
						has_u = true
					elif dr == 0:
						has_m = true
					else:
						has_d = true
			if plant.animation.clips.has("Shoot111"):
				if plant.row == 0 and plant.animation.clips.has("Shoot011"):
					plant.pending_action_clip = "Shoot011"
				elif plant.row == world.grid.rows - 1 and plant.animation.clips.has("Shoot110"):
					plant.pending_action_clip = "Shoot110"
				else:
					plant.pending_action_clip = "Shoot111"
			return has_u or has_m or has_d
		"cone_3x2":
			var row_span := int(def.get("row_span", 1))
			for z: LawnZombie in world.zombies:
				if not _is_hostile_zombie(z):
					continue
				var dx := z.position.x - plant.position.x
				if abs(z.row - plant.row) <= row_span and dx >= -25.0 and dx <= max_range:
					return true
			return false
		"area_3x3":
			var row_span := int(def.get("row_span", 1))
			var col_span := float(def.get("range_cells", 1.6)) * cell_w
			for z: LawnZombie in world.zombies:
				if not _is_hostile_zombie(z):
					continue
				if abs(z.row - plant.row) <= row_span and absf(z.position.x - plant.position.x) <= col_span:
					return true
			return false
		"melee":
			var front := float(def.get("front_range_px", cell_w * 1.45))
			var back := float(def.get("back_range_px", 0.0))
			var found_front := false
			var found_back := false
			for z: LawnZombie in world.zombies:
				if not _is_hostile_zombie(z) or z.row != plant.row:
					continue
				var dx := z.position.x - plant.position.x
				if dx >= -18.0 and dx <= front:
					found_front = true
				elif back > 0.0 and dx < -18.0 and -dx <= back:
					found_back = true
			if found_back and not found_front and plant.animation.clips.has("AttackL"):
				plant.pending_action_clip = "AttackL"
			elif found_front and plant.animation.clips.has("AttackR"):
				plant.pending_action_clip = "AttackR"
			return found_front or found_back
		"ground_tile":
			var rad := float(def.get("tile_hit_radius", cell_w * 0.62))
			for z: LawnZombie in world.zombies:
				if _is_hostile_zombie(z) and not z.is_airborne() and z.row == plant.row and absf(z.position.x - plant.position.x) <= rad:
					return true
			return false
		"ally_wounded":
			return not _find_wounded_allies(plant).is_empty()
		_:
			for z: LawnZombie in world.zombies:
				if not _is_hostile_zombie(z) or z.row != plant.row:
					continue
				var dx := z.position.x - plant.position.x
				if dx > 0.0 and dx <= max_range:
					return true
			return false

func _has_proximity_zombie(plant: LawnPlant) -> bool:
	var def: Dictionary = plant.definition
	var cell_w := float(world.grid.cell_size.x)
	var rx := float(def.get("trigger_range_px", cell_w * 0.82))
	var row_span := int(def.get("trigger_row_span", 0))
	for z: LawnZombie in world.zombies:
		if not _is_hostile_zombie(z) or z.is_airborne():
			continue
		if abs(z.row - plant.row) <= row_span and absf(z.position.x - plant.position.x) <= rx:
			return true
	return false

func _find_wounded_allies(plant: LawnPlant) -> Array[LawnPlant]:
	var result: Array[LawnPlant] = []
	var heal_mode := str(plant.definition.get("heal_mode", "front"))
	for other: LawnPlant in world.plants.values():
		if not is_instance_valid(other) or not other.alive or other == plant or other.health >= other.max_health - 0.5:
			continue
		if heal_mode == "area_3x3":
			if abs(other.row - plant.row) <= 1 and abs(other.column - plant.column) <= 1:
				result.append(other)
		else:
			if other.row == plant.row and other.column == plant.column + 1:
				result.append(other)
	return result

func _is_flying_zombie(zombie: LawnZombie) -> bool:
	if zombie.is_airborne():
		return true
	var k := zombie.kind.to_lower()
	for kw in FLYING_ZOMBIE_KEYWORDS:
		if k.contains(kw):
			return true
	return false

# --- Plant Action Dispatch ---

func _shoot(plant: LawnPlant) -> void:
	if world.phase != world.Phase.PLAYING or not is_instance_valid(plant) or not plant.alive:
		return
	var def: Dictionary = plant.definition
	var style := str(def.get("attack_style", "projectile"))
	match style:
		"projectile":
			_fire_projectile_attack(plant)
		"beam":
			_fire_beam_attack(plant)
		"cone_aoe":
			_fire_cone_aoe(plant)
		"radial_aoe":
			_fire_radial_aoe(plant)
		"chain_lightning":
			_fire_chain_lightning(plant)
		"melee":
			_fire_melee_attack(plant)
		"chomp":
			_fire_chomp_attack(plant)
		"squash":
			_fire_squash_attack(plant)
		"knockback":
			_fire_knockback_attack(plant)
		"spike":
			_fire_spike_attack(plant)
		"charm_bolt":
			_fire_charm_bolt(plant)
		"drag_swallow":
			_fire_drag_swallow(plant)
		"heal_ally":
			_fire_heal_ally(plant)

func _fire_projectile_attack(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var use_alt := plant.using_alt_action and def.has("alt_projectile")
	var data: Dictionary = def.alt_projectile if use_alt else def.projectile
	var base_damage := float(def.get("alt_projectile_damage", def.projectile_damage)) if use_alt else float(def.projectile_damage)
	var damage := base_damage * plant.mint_damage_mult

	if def.has("muzzle_vfx") and def.muzzle_vfx is Dictionary:
		var mv: Dictionary = def.muzzle_vfx
		var off: Array = mv.get("offset", [32.0, -54.0])
		vfx.spawn_effect(str(mv.get("vfx_actor", "")), plant.position + Vector2(float(off[0]), float(off[1])), mv)

	var burst_count := maxi(1, int(def.get("burst_count", 1)))
	var burst_interval := float(def.get("burst_interval", 0.12))
	_emit_projectile_volley(plant, data, damage)
	if burst_count > 1:
		for i in range(1, burst_count):
			_pending_bursts.append({
				"plant": plant,
				"data": data,
				"damage": damage,
				"delay": burst_interval * float(i),
			})

func _emit_projectile_volley(plant: LawnPlant, data: Dictionary, damage: float) -> void:
	if not is_instance_valid(plant) or not plant.alive:
		return
	var def: Dictionary = plant.definition
	var motion := str(data.get("motion", "straight"))
	var cmd := plant.last_action_command

	# SplitPea command-aware forward/backward firing
	if cmd == "ShootL":
		_spawn_single_projectile(plant, data, damage, plant.row, 180.0, null)
		return
	elif cmd == "ShootR" and def.get("targeting", "") == "lane_both":
		_spawn_single_projectile(plant, data, damage, plant.row, 0.0, null)
		return
	elif cmd == "shootU":
		if plant.row > 0:
			_spawn_single_projectile(plant, data, damage, plant.row - 1, 0.0, null)
		return
	elif cmd == "shootD":
		if plant.row + 1 < world.grid.rows:
			_spawn_single_projectile(plant, data, damage, plant.row + 1, 0.0, null)
		return
	elif cmd == "shootM":
		_spawn_single_projectile(plant, data, damage, plant.row, 0.0, null)
		return

	# Multi-angle projectiles (Starfruit 5-way, Rotobaga 4-way, SplitPea fallback)
	var angles: Variant = data.get("angles_deg", [])
	if angles is Array and not angles.is_empty():
		for ang in angles:
			_spawn_single_projectile(plant, data, damage, plant.row, float(ang), null)
		return

	# Cluster multi-target barrage (SlingPea 5 peas targeting random zombies across board)
	var cluster := int(data.get("cluster_targets", 0))
	if cluster > 0:
		var pool: Array[LawnZombie] = []
		for z: LawnZombie in world.zombies:
			if _is_hostile_zombie(z):
				pool.append(z)
		if pool.is_empty():
			return
		for i in cluster:
			var pick: LawnZombie = pool[i % pool.size()]
			_spawn_single_projectile(plant, data, damage, pick.row, 0.0, pick)
		return

	# Multi-lane firing (Threepeater, DuskLobber, AppleMortar, Dandelion)
	var lanes: Variant = data.get("lanes", [])
	if lanes is Array and not lanes.is_empty():
		for offset in lanes:
			var target_row := plant.row + int(offset)
			if target_row >= 0 and target_row < world.grid.rows:
				var target_z := _find_lob_target(plant, target_row) if motion in ["lob", "meteor"] else null
				_spawn_single_projectile(plant, data, damage, target_row, 0.0, target_z)
		return

	# Standard single-lane or homing/lob/meteor target
	var target_zombie: LawnZombie = null
	if motion in ["lob", "meteor", "homing"]:
		var allow_any := str(def.get("targeting", "lane_ahead")) == "any_lane" or motion == "homing"
		target_zombie = _find_nearest_zombie(plant.position, -1 if allow_any else plant.row, not allow_any)
	var spawn_row := target_zombie.row if (target_zombie != null and motion in ["lob", "meteor"]) else plant.row
	_spawn_single_projectile(plant, data, damage, spawn_row, 0.0, target_zombie)

func _spawn_single_projectile(plant: LawnPlant, data: Dictionary, damage: float, target_row: int, angle_deg: float, target_zombie: LawnZombie, origin_override: Variant = null, source_kind_override: StringName = &"") -> void:
	var boosted := plant != null and plant.mint_buff_remaining > 0.0
	var src_kind: StringName = StringName(plant.kind) if plant != null else source_kind_override
	var motion := str(data.get("motion", "straight"))
	var view: Node2D = null
	var is_actor := false
	var vfx_actor := str(data.get("vfx_actor", ""))
	var base_scale := float(data.get("scale", 0.45)) * (1.15 if boosted else 1.0)
	if not vfx_actor.is_empty():
		var player: PamPlayer = vfx.create_projectile_player(vfx_actor, str(data.get("vfx_clip", "")), Vector2.ONE * base_scale)
		if player != null:
			view = player
			is_actor = true
	if view == null:
		var picture := Sprite2D.new()
		picture.texture = load(str(data.get("texture", "res://assets/level/Pea.png")))
		picture.scale = Vector2.ONE * base_scale
		view = picture
	if boosted:
		view.modulate = Color(1.0, 0.90, 0.44, 1.0)

	var muzzle_arr: Variant = data.get("muzzle_offset", [31.0, -56.0])
	var muzzle := Vector2(float(muzzle_arr[0]), float(muzzle_arr[1])) if muzzle_arr is Array and muzzle_arr.size() >= 2 else Vector2(31.0, -56.0)
	var start_pos: Vector2 = origin_override if origin_override is Vector2 else (plant.position + muzzle)
	if plant != null and target_row != plant.row and motion == "straight" and absf(angle_deg) < 0.1 and origin_override == null:
		start_pos.y = world.grid.foot(Vector2i(plant.column, target_row)).y + muzzle.y
	view.position = start_pos
	view.z_index = 20
	world.projectile_root.add_child(view)

	var speed := float(data.get("speed", 420.0))
	var rad := deg_to_rad(angle_deg)
	var vel := Vector2(cos(rad), sin(rad)) * speed
	if motion == "straight" and absf(angle_deg) > 1.0:
		view.rotation = rad

	var entry := {
		"view": view,
		"is_actor": is_actor,
		"motion": motion,
		"row": target_row,
		"any_row": absf(angle_deg) > 1.0 or motion in ["homing", "bowling"],
		"damage": damage,
		"definition": data,
		"damage_context": DamageContext.from_data(data, src_kind),
		"velocity": vel,
		"origin": start_pos,
		"traveled": 0.0,
		"pierce_left": int(data.get("pierce_count", 1)),
		"hit_ids": {},
		"ignited": false,
		"returning": false,
		"bounce_left": int(data.get("bounce_count", 0)),
		"spin": float(data.get("spin_speed", 0.0)),
		"source_kind": src_kind,
		"aura_clock": 0.0,
	}

	if motion == "lob":
		var col: int = plant.column if plant != null else int(world.grid.cell_at(start_pos).x)
		var dest := Vector2(start_pos.x + float(world.grid.cell_size.x) * 4.5, world.grid.foot(Vector2i(col, target_row)).y - 26.0)
		if is_instance_valid(target_zombie) and target_zombie.alive:
			dest = target_zombie.get_body_center()
		var dist := maxf(60.0, start_pos.distance_to(dest))
		var duration := float(data.get("flight_time", clampf(dist / maxf(260.0, speed), 0.34, 0.82)))
		entry["lob_start"] = start_pos
		entry["lob_target"] = dest
		entry["lob_elapsed"] = 0.0
		entry["lob_duration"] = duration
		entry["lob_height"] = float(data.get("arc_height", clampf(dist * 0.34, 75.0, 175.0)))
		entry["target_zombie"] = target_zombie
	elif motion == "meteor":
		var col: int = plant.column if plant != null else int(world.grid.cell_at(start_pos).x)
		var dest := Vector2(start_pos.x + 260.0, world.grid.foot(Vector2i(col, target_row)).y - 16.0)
		if is_instance_valid(target_zombie) and target_zombie.alive:
			dest = target_zombie.position + Vector2(0.0, -18.0)
		var sky_start := dest + Vector2(-150.0, -440.0)
		view.position = sky_start
		view.rotation = (dest - sky_start).angle()
		entry["lob_start"] = sky_start
		entry["lob_target"] = dest
		entry["lob_elapsed"] = 0.0
		entry["lob_duration"] = float(data.get("flight_time", 0.42))
		entry["lob_height"] = 0.0
		entry["target_zombie"] = target_zombie
	elif motion == "homing":
		entry["target_zombie"] = target_zombie

	world.projectiles.append(entry)
	world.shots_fired += 1

func _advance_pending_bursts(seconds: float) -> void:
	for i in range(_pending_bursts.size() - 1, -1, -1):
		var b: Dictionary = _pending_bursts[i]
		b.delay = float(b.delay) - seconds
		if float(b.delay) <= 0.0:
			var plant: LawnPlant = b.plant
			if is_instance_valid(plant) and plant.alive:
				_emit_projectile_volley(plant, b.data, float(b.damage))
			_pending_bursts.remove_at(i)

func _advance_sticky_bombs(seconds: float) -> void:
	for i in range(_sticky_bombs.size() - 1, -1, -1):
		var bomb: Dictionary = _sticky_bombs[i]
		var host: LawnZombie = bomb.host
		var node: Node2D = bomb.node
		if is_instance_valid(host) and host.alive:
			bomb.pos = host.get_body_center()
		if is_instance_valid(node):
			node.position = bomb.pos
			if node is PamPlayer:
				(node as PamPlayer).advance_seconds(seconds)
		bomb.remaining = float(bomb.remaining) - seconds
		if float(bomb.remaining) <= 0.0 or (not is_instance_valid(host) or not host.alive):
			var pos: Vector2 = bomb.pos
			var radius := float(bomb.radius)
			var ctx := DamageContext.create(DamageContext.EXPLOSION, bomb.source_kind)
			for z: LawnZombie in world.zombies.duplicate():
				if _is_hostile_zombie(z) and z.get_body_center().distance_to(pos) <= radius:
					z.take_damage(float(bomb.damage), ctx)
			vfx.spawn_effect(str(bomb.vfx_actor), pos, {"scale": 0.55})
			if is_instance_valid(node):
				node.queue_free()
			_sticky_bombs.remove_at(i)

func _advance_projectiles(seconds: float) -> void:
	var cell_size: Vector2 = world.grid.cell_size
	var lawn_top: float = world.grid.position.y + 18.0
	var lawn_bottom: float = world.grid.position.y + float(world.grid.rows) * cell_size.y - 18.0
	for index in range(world.projectiles.size() - 1, -1, -1):
		var pea: Dictionary = world.projectiles[index]
		var view: Node2D = pea.view
		if not is_instance_valid(view):
			world.projectiles.remove_at(index)
			continue
		if bool(pea.get("is_actor", false)):
			(view as PamPlayer).advance_seconds(seconds)
		var spin := float(pea.get("spin", 0.0))
		if absf(spin) > 0.01:
			view.rotation += spin * seconds

		var motion := str(pea.get("motion", "straight"))
		var def: Dictionary = pea.definition
		if motion == "lob" or motion == "meteor":
			pea.lob_elapsed = float(pea.lob_elapsed) + seconds
			var t := clampf(float(pea.lob_elapsed) / maxf(0.05, float(pea.lob_duration)), 0.0, 1.0)
			var start_p: Vector2 = pea.lob_start
			var end_p: Vector2 = pea.lob_target
			var tz: Variant = pea.get("target_zombie")
			if motion == "lob" and is_instance_valid(tz) and (tz as LawnZombie).alive and t < 0.72:
				end_p = (tz as LawnZombie).get_body_center()
				pea.lob_target = end_p
			var arc_y := -4.0 * float(pea.lob_height) * t * (1.0 - t)
			view.position = start_p.lerp(end_p, t) + Vector2(0.0, arc_y)
			if t >= 1.0:
				_on_lob_impact(pea, end_p)
				view.queue_free()
				world.projectiles.remove_at(index)
			continue

		var prev_pos := view.position
		if motion == "homing":
			var tz: Variant = pea.get("target_zombie")
			if not is_instance_valid(tz) or not _is_hostile_zombie(tz as LawnZombie):
				tz = _find_nearest_zombie(view.position, -1, false)
				pea["target_zombie"] = tz
			var speed := float(def.get("speed", 420.0))
			if is_instance_valid(tz) and (tz as LawnZombie).alive:
				var desired := ((tz as LawnZombie).get_body_center() - view.position).normalized() * speed
				var cur_vel: Vector2 = pea.velocity
				pea.velocity = cur_vel.lerp(desired, clampf(seconds * 10.0, 0.0, 1.0)).normalized() * speed
			view.position += (pea.velocity as Vector2) * seconds
			view.rotation = (pea.velocity as Vector2).angle()
		elif motion == "boomerang":
			var vel: Vector2 = pea.velocity
			view.position += vel * seconds
			pea.traveled = float(pea.traveled) + vel.length() * seconds
			var max_r := float(def.get("max_range", 440.0))
			if not bool(pea.returning) and (float(pea.traveled) >= max_r or view.position.x >= float(def.get("despawn_x", 1360.0)) - 60.0):
				pea.returning = true
				pea.velocity = -vel
				pea.hit_ids = {}
				pea.pierce_left = int(def.get("pierce_count", 3))
		elif motion == "bowling":
			var vel: Vector2 = pea.velocity
			view.position += vel * seconds
			if view.position.y < lawn_top and vel.y < 0.0:
				vel.y = absf(vel.y)
				pea.velocity = vel
			elif view.position.y > lawn_bottom and vel.y > 0.0:
				vel.y = -absf(vel.y)
				pea.velocity = vel
		else:
			var vel: Vector2 = pea.velocity
			view.position += vel * seconds
			pea.traveled = float(pea.traveled) + vel.length() * seconds

		# Torchwood ignition check for normal straight peas!
		var can_ignite := bool(def.get("ignite_by_torchwood", false)) or str(def.get("texture", "")).ends_with("Pea.png")
		if motion == "straight" and not bool(pea.ignited) and can_ignite:
			_try_torchwood_ignite(pea, prev_pos.x, view.position.x)

		# Electric Pea flying zap aura (zaps nearby zombies in flight!)
		var aura_r := float(def.get("electric_aura_radius", 0.0))
		if aura_r > 0.0:
			pea.aura_clock = float(pea.aura_clock) - seconds
			if float(pea.aura_clock) <= 0.0:
				pea.aura_clock = 0.22
				var aura_dmg := float(def.get("electric_aura_damage", 15.0))
				var ectx := DamageContext.create(DamageContext.ELECTRIC, pea.source_kind)
				var zapped := 0
				for z: LawnZombie in world.zombies.duplicate():
					if _is_hostile_zombie(z) and z.get_body_center().distance_to(view.position) <= aura_r:
						z.take_damage(aura_dmg, ectx)
						z.apply_shock_tint(0.18)
						vfx.spawn_beam(PackedVector2Array([view.position, z.get_body_center()]), Color(0.45, 0.85, 1.0, 0.95), 4.0, 0.14, true)
						zapped += 1
						if zapped >= 2:
							break

		# Collision check
		var radius := float(def.get("hit_radius", 26.0))
		var hit_ids: Dictionary = pea.hit_ids
		var hits := _find_projectile_hits(pea, prev_pos, view.position, radius, hit_ids)
		var remove_projectile := false
		for z: LawnZombie in hits:
			var zid := z.get_instance_id()
			hit_ids[zid] = true
			_apply_projectile_hit(pea, z, view.position)
			if motion == "bowling":
				var left := int(pea.bounce_left)
				if left > 0:
					pea.bounce_left = left - 1
					var spd := (pea.velocity as Vector2).length()
					var dir_y := -1.0 if view.position.y > (lawn_top + lawn_bottom) * 0.5 else 1.0
					if absf((pea.velocity as Vector2).y) > 10.0:
						dir_y = -signf((pea.velocity as Vector2).y)
					pea.velocity = Vector2(spd * 0.78, dir_y * spd * 0.62)
					break
				else:
					remove_projectile = true
					break
			else:
				pea.pierce_left = int(pea.pierce_left) - 1
				if int(pea.pierce_left) <= 0:
					if motion == "boomerang" and not bool(pea.returning):
						pea.returning = true
						pea.velocity = -(pea.velocity as Vector2)
						pea.hit_ids = {}
						pea.pierce_left = int(def.get("pierce_count", 3))
						break
					remove_projectile = true
					break

		var max_range := float(def.get("max_range", 0.0))
		var despawn_x := float(def.get("despawn_x", 1360.0))
		if motion == "boomerang" and bool(pea.returning) and view.position.x <= (pea.origin as Vector2).x - 10.0:
			remove_projectile = true
		elif max_range > 0.0 and motion != "boomerang" and float(pea.traveled) >= max_range:
			remove_projectile = true
		elif view.position.x > despawn_x or view.position.x < -80.0 or view.position.y < -120.0 or view.position.y > 1020.0:
			remove_projectile = true

		if remove_projectile:
			view.queue_free()
			world.projectiles.remove_at(index)

func _try_torchwood_ignite(pea: Dictionary, prev_x: float, curr_x: float) -> void:
	var row := int(pea.row)
	for plant: LawnPlant in world.plants.values():
		if not is_instance_valid(plant) or not plant.is_igniting_peas() or plant.row != row:
			continue
		if plant.position.x >= prev_x - 16.0 and plant.position.x <= curr_x + 16.0:
			pea.ignited = true
			pea.damage = float(pea.damage) * 2.0
			pea.damage_context = DamageContext.create(DamageContext.FIRE, &"torchwood")
			var new_def: Dictionary = (pea.definition as Dictionary).duplicate(true)
			new_def["damage_type"] = "fire"
			new_def["splash_radius"] = 58.0
			new_def["splash_damage_ratio"] = 0.5
			new_def["impact_vfx"] = TORCHWOOD_FIRE_SPLAT
			new_def["impact_scale"] = 0.45
			pea.definition = new_def
			var old_view: Node2D = pea.view
			var pos := old_view.position
			var fire_player: PamPlayer = vfx.create_projectile_player(TORCHWOOD_FIRE_ACTOR, "Idle", Vector2.ONE * 0.42)
			if fire_player != null:
				fire_player.position = pos
				fire_player.z_index = 22
				world.projectile_root.add_child(fire_player)
				old_view.queue_free()
				pea.view = fire_player
				pea.is_actor = true
			return

func _find_projectile_hits(pea: Dictionary, prev_pos: Vector2, curr_pos: Vector2, radius: float, hit_ids: Dictionary) -> Array[LawnZombie]:
	var result: Array[LawnZombie] = []
	var any_row := bool(pea.get("any_row", false))
	var row := int(pea.row)
	var min_x := minf(prev_pos.x, curr_pos.x) - radius
	var max_x := maxf(prev_pos.x, curr_pos.x) + radius
	for z: LawnZombie in world.zombies:
		if not _is_hostile_zombie(z) or hit_ids.has(z.get_instance_id()):
			continue
		if not any_row:
			if z.row == row and z.position.x >= min_x and z.position.x <= max_x:
				result.append(z)
		else:
			var center := z.get_body_center()
			if _dist_point_to_segment(center, prev_pos, curr_pos) <= radius + 28.0:
				result.append(z)
	if result.size() > 1:
		var vel_x := (pea.velocity as Vector2).x
		result.sort_custom(func(a: LawnZombie, b: LawnZombie):
			return a.position.x < b.position.x if vel_x >= 0.0 else a.position.x > b.position.x)
	return result

func _apply_projectile_hit(pea: Dictionary, zombie: LawnZombie, hit_pos: Vector2) -> void:
	var def: Dictionary = pea.definition
	var ctx: DamageContext = pea.get("damage_context")
	var dmg := float(pea.damage)
	if bool(def.get("charm_on_hit", false)):
		zombie.apply_charm()
	else:
		zombie.take_damage(dmg, ctx)
		_apply_status_from_def(zombie, def)

	var splash_r := float(def.get("splash_radius", 0.0))
	if splash_r > 0.0:
		var splash_dmg := float(def.get("splash_damage", dmg * float(def.get("splash_damage_ratio", 0.45))))
		for other: LawnZombie in world.zombies.duplicate():
			if other != zombie and _is_hostile_zombie(other) and other.get_body_center().distance_to(hit_pos) <= splash_r:
				other.take_damage(splash_dmg, ctx)
				_apply_status_from_def(other, def)

	var impact_vfx := str(def.get("impact_vfx", ""))
	if not impact_vfx.is_empty():
		vfx.spawn_effect(impact_vfx, hit_pos, {
			"scale": float(def.get("impact_scale", 0.44)),
			"clip": str(def.get("impact_clip", "")),
		})
	if def.has("tile_liquid") and def.tile_liquid is Dictionary:
		var cell: Vector2i = world.grid.cell_at(zombie.position)
		if world.grid.contains(cell):
			vfx.spawn_tile_liquid(def.tile_liquid, cell, world.grid.foot(cell) + Vector2(0.0, -14.0), DamageContext.from_data(def.tile_liquid, pea.source_kind))

func _on_lob_impact(pea: Dictionary, impact_pos: Vector2) -> void:
	var def: Dictionary = pea.definition
	var ctx: DamageContext = pea.get("damage_context")
	var dmg := float(pea.damage)
	var hit_r := float(def.get("hit_radius", 48.0))
	var splash_r := float(def.get("splash_radius", 0.0))
	var splash_dmg := float(def.get("splash_damage", dmg * float(def.get("splash_damage_ratio", 0.5))))

	var direct_hit: LawnZombie = null
	var tz: Variant = pea.get("target_zombie")
	if is_instance_valid(tz) and _is_hostile_zombie(tz as LawnZombie) and (tz as LawnZombie).get_body_center().distance_to(impact_pos) <= hit_r + 36.0:
		direct_hit = tz as LawnZombie
	else:
		for z: LawnZombie in world.zombies:
			if _is_hostile_zombie(z) and z.get_body_center().distance_to(impact_pos) <= hit_r + 22.0:
				direct_hit = z
				break

	if direct_hit != null:
		direct_hit.take_damage(dmg, ctx)
		_apply_status_from_def(direct_hit, def)
		var sticky_fuse := float(def.get("sticky_fuse", 0.0))
		if sticky_fuse > 0.0 and direct_hit.alive:
			direct_hit.apply_stun(sticky_fuse, false)
			var bomb_node: PamPlayer = vfx.create_projectile_player(str(def.get("vfx_actor", "")), "", Vector2.ONE * 0.38)
			if bomb_node != null:
				bomb_node.position = direct_hit.get_body_center()
				vfx.ensure_root().add_child(bomb_node)
			_sticky_bombs.append({
				"host": direct_hit,
				"node": bomb_node,
				"pos": direct_hit.get_body_center(),
				"remaining": sticky_fuse,
				"damage": float(def.get("sticky_damage", dmg * 2.5)),
				"radius": float(def.get("sticky_radius", 105.0)),
				"vfx_actor": str(def.get("impact_vfx", "res://assets/plant_vfx/actors/par_stickybomb.json")),
				"source_kind": pea.source_kind,
			})

	if splash_r > 0.0:
		for z: LawnZombie in world.zombies.duplicate():
			if z != direct_hit and _is_hostile_zombie(z) and z.get_body_center().distance_to(impact_pos) <= splash_r:
				z.take_damage(splash_dmg, ctx)
				_apply_status_from_def(z, def)

	var impact_vfx := str(def.get("impact_vfx", ""))
	if not impact_vfx.is_empty():
		vfx.spawn_effect(impact_vfx, impact_pos, {
			"scale": float(def.get("impact_scale", 0.48)),
			"clip": str(def.get("impact_clip", "")),
		})

	if def.has("tile_liquid") and def.tile_liquid is Dictionary:
		var cell: Vector2i = world.grid.cell_at(impact_pos + Vector2(0.0, 26.0))
		if world.grid.contains(cell):
			vfx.spawn_tile_liquid(def.tile_liquid, cell, world.grid.foot(cell) + Vector2(0.0, -14.0), DamageContext.from_data(def.tile_liquid, pea.source_kind))

	# A.K.E.E. bouncing lob onto next zombie behind!
	var bounce_left := int(pea.bounce_left)
	if bounce_left > 0 and direct_hit != null:
		var hit_ids: Dictionary = pea.hit_ids
		hit_ids[direct_hit.get_instance_id()] = true
		var next_z: LawnZombie = null
		for z: LawnZombie in world.zombies:
			if _is_hostile_zombie(z) and z.row == int(pea.row) and not hit_ids.has(z.get_instance_id()) and z.position.x > direct_hit.position.x - 10.0 and z.position.x <= direct_hit.position.x + 280.0:
				if next_z == null or z.position.x < next_z.position.x:
					next_z = z
		if next_z != null:
			var view: PamPlayer = vfx.create_projectile_player(str(def.get("vfx_actor", "")), str(def.get("vfx_clip", "")), Vector2.ONE * float(def.get("scale", 0.42)))
			if view != null:
				view.position = impact_pos
				world.projectile_root.add_child(view)
				world.projectiles.append({
					"view": view,
					"is_actor": true,
					"motion": "lob",
					"row": int(pea.row),
					"any_row": false,
					"damage": dmg * 0.85,
					"definition": def,
					"damage_context": ctx,
					"velocity": Vector2.ZERO,
					"origin": impact_pos,
					"traveled": 0.0,
					"pierce_left": 1,
					"hit_ids": hit_ids.duplicate(),
					"ignited": false,
					"returning": false,
					"bounce_left": bounce_left - 1,
					"spin": float(def.get("spin_speed", 0.0)),
					"source_kind": pea.source_kind,
					"aura_clock": 0.0,
					"lob_start": impact_pos,
					"lob_target": next_z.get_body_center(),
					"lob_elapsed": 0.0,
					"lob_duration": 0.28,
					"lob_height": 68.0,
					"target_zombie": next_z,
				})

	# BlastBerry cluster sub-projectiles!
	var split_count := int(def.get("split_count", 0))
	if split_count > 0 and def.has("split_projectile"):
		var sub_def: Dictionary = def.split_projectile
		var sub_dmg := float(sub_def.get("damage", dmg * 0.35))
		for s in split_count:
			var offset_x := (float(s) - float(split_count - 1) * 0.5) * 62.0 + 36.0
			var dest := impact_pos + Vector2(offset_x, 0.0)
			var view: PamPlayer = vfx.create_projectile_player(str(sub_def.get("vfx_actor", "")), str(sub_def.get("vfx_clip", "")), Vector2.ONE * float(sub_def.get("scale", 0.36)))
			if view != null:
				view.position = impact_pos
				world.projectile_root.add_child(view)
				world.projectiles.append({
					"view": view,
					"is_actor": true,
					"motion": "lob",
					"row": int(pea.row),
					"any_row": true,
					"damage": sub_dmg,
					"definition": sub_def,
					"damage_context": DamageContext.from_data(sub_def, pea.source_kind),
					"velocity": Vector2.ZERO,
					"origin": impact_pos,
					"traveled": 0.0,
					"pierce_left": 1,
					"hit_ids": {},
					"ignited": false,
					"returning": false,
					"bounce_left": 0,
					"spin": 4.0,
					"source_kind": pea.source_kind,
					"aura_clock": 0.0,
					"lob_start": impact_pos,
					"lob_target": dest,
					"lob_elapsed": 0.0,
					"lob_duration": 0.24 + float(s) * 0.04,
					"lob_height": 58.0,
					"target_zombie": null,
				})

func _apply_status_from_def(zombie: LawnZombie, def: Dictionary) -> void:
	if not is_instance_valid(zombie) or not zombie.alive:
		return
	var chill_d := float(def.get("chill_duration", 0.0))
	if chill_d > 0.0:
		zombie.apply_chill(chill_d, float(def.get("chill_factor", 0.5)))
	var freeze_d := float(def.get("freeze_duration", 0.0))
	if freeze_d > 0.0:
		zombie.apply_stun(freeze_d, true)
		zombie.apply_chill(maxf(chill_d, freeze_d + 4.0), 0.5)
	var stun_d := float(def.get("stun_duration", 0.0))
	if stun_d > 0.0:
		zombie.apply_stun(stun_d, false)
	var poison_d := float(def.get("poison_duration", 0.0))
	if poison_d > 0.0:
		zombie.apply_poison(poison_d, float(def.get("poison_dps", 32.0)))
	var shrink_s := float(def.get("shrink_scale", 0.0))
	if shrink_s > 0.0:
		zombie.apply_shrink(shrink_s)
	var shock_d := float(def.get("shock_tint", 0.0))
	if shock_d > 0.0:
		zombie.apply_shock_tint(shock_d)
	var knock_x := float(def.get("knockback_px", 0.0))
	if knock_x > 0.0 and not zombie.is_airborne():
		var dest_x := minf(float(world.level_data.enemy_spawn_x) - 20.0, zombie.position.x + knock_x)
		if bool(def.get("knockback_leap", false)):
			zombie.launch_leap(Vector2(dest_x, zombie.position.y), zombie.row, 0.36, 56.0)
		else:
			zombie.position.x = dest_x

# --- Non-Projectile Attack Styles ---

func _fire_beam_attack(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var dmg := float(def.get("attack_damage", 40.0)) * plant.mint_damage_mult
	var ctx := DamageContext.from_data(def, StringName(plant.kind))
	var start_p := plant.position + Vector2(28.0, -54.0)
	var end_p := Vector2(float(world.grid.position.x) + float(world.grid.columns) * float(world.grid.cell_size.x) + 60.0, start_p.y)
	var col_arr: Array = def.get("beam_color", [0.42, 0.92, 1.0, 1.0])
	var col := Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2]), float(col_arr[3]) if col_arr.size() >= 4 else 1.0)
	vfx.spawn_beam(PackedVector2Array([start_p, end_p]), col, float(def.get("beam_width", 11.0)), 0.24, false)
	if def.has("attack_vfx") and def.attack_vfx is Dictionary:
		var av: Dictionary = def.attack_vfx
		var off: Array = av.get("offset", [30.0, -54.0])
		vfx.spawn_effect(str(av.get("vfx_actor", "")), plant.position + Vector2(float(off[0]), float(off[1])), av)
	var hit_vfx_path := str(def.get("hit_vfx", ""))
	for z: LawnZombie in world.zombies.duplicate():
		if _is_hostile_zombie(z) and z.row == plant.row and z.position.x >= plant.position.x - 16.0:
			z.take_damage(dmg, ctx)
			_apply_status_from_def(z, def)
			if not hit_vfx_path.is_empty():
				vfx.spawn_effect(hit_vfx_path, z.get_body_center(), {"scale": 0.40})
	world.shots_fired += 1

func _fire_cone_aoe(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var dmg := float(def.get("attack_damage", 35.0)) * plant.mint_damage_mult
	var ctx := DamageContext.from_data(def, StringName(plant.kind))
	var cell_w := float(world.grid.cell_size.x)
	var range_px := float(def.get("range_cells", 3.5)) * cell_w
	var row_span := int(def.get("row_span", 0))
	if def.has("attack_vfx") and def.attack_vfx is Dictionary:
		var av: Dictionary = def.attack_vfx
		var off: Array = av.get("offset", [36.0, -48.0])
		vfx.spawn_effect(str(av.get("vfx_actor", "")), plant.position + Vector2(float(off[0]), float(off[1])), av)
	var hit_vfx_path := str(def.get("hit_vfx", ""))
	for z: LawnZombie in world.zombies.duplicate():
		if not _is_hostile_zombie(z):
			continue
		var dx := z.position.x - plant.position.x
		if abs(z.row - plant.row) <= row_span and dx >= -25.0 and dx <= range_px:
			z.take_damage(dmg, ctx)
			_apply_status_from_def(z, def)
			if not hit_vfx_path.is_empty():
				vfx.spawn_effect(hit_vfx_path, z.get_body_center(), {"scale": 0.36})
	world.shots_fired += 1

func _fire_radial_aoe(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var dmg := float(def.get("attack_damage", 30.0)) * plant.mint_damage_mult
	var ctx := DamageContext.from_data(def, StringName(plant.kind))
	var cell_w := float(world.grid.cell_size.x)
	var range_px := float(def.get("range_cells", 1.65)) * cell_w
	var row_span := int(def.get("row_span", 1))
	if def.has("attack_vfx") and def.attack_vfx is Dictionary:
		var av: Dictionary = def.attack_vfx
		var off: Array = av.get("offset", [0.0, -42.0])
		vfx.spawn_effect(str(av.get("vfx_actor", "")), plant.position + Vector2(float(off[0]), float(off[1])), av)
	var hit_vfx_path := str(def.get("hit_vfx", ""))
	var hits := 0
	for z: LawnZombie in world.zombies.duplicate():
		if not _is_hostile_zombie(z):
			continue
		if abs(z.row - plant.row) <= row_span and absf(z.position.x - plant.position.x) <= range_px:
			z.take_damage(dmg, ctx)
			_apply_status_from_def(z, def)
			if not hit_vfx_path.is_empty():
				vfx.spawn_effect(hit_vfx_path, z.get_body_center(), {"scale": 0.38})
			hits += 1
	var lifesteal := float(def.get("lifesteal_heal", 0.0))
	if lifesteal > 0.0 and hits > 0:
		plant.heal(lifesteal * float(hits))
	world.shots_fired += 1

func _fire_chain_lightning(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var dmg := float(def.get("attack_damage", 24.0)) * plant.mint_damage_mult
	var ctx := DamageContext.create(DamageContext.ELECTRIC, StringName(plant.kind))
	var chain_count := maxi(1, int(def.get("chain_count", 4)))
	var chain_radius := float(def.get("chain_radius_px", 240.0))
	var first := _find_nearest_zombie(plant.position, -1 if str(def.get("targeting", "any_lane")) == "any_lane" else plant.row, str(def.get("targeting", "any_lane")) != "any_lane")
	if first == null:
		return
	var struck: Array[LawnZombie] = [first]
	var cur := first
	while struck.size() < chain_count:
		var best: LawnZombie = null
		var best_dist := chain_radius
		for z: LawnZombie in world.zombies:
			if not _is_hostile_zombie(z) or z in struck:
				continue
			var d := cur.get_body_center().distance_to(z.get_body_center())
			if d < best_dist:
				best_dist = d
				best = z
		if best == null:
			break
		struck.append(best)
		cur = best

	var pts := PackedVector2Array([plant.position + Vector2(18.0, -56.0)])
	var hit_vfx_path := str(def.get("hit_vfx", "res://assets/plant_vfx/actors/vfx_lightning_hit.json"))
	if def.has("attack_vfx") and def.attack_vfx is Dictionary:
		var av: Dictionary = def.attack_vfx
		vfx.spawn_effect(str(av.get("vfx_actor", "")), struck[0].get_body_center() + Vector2(0.0, -56.0), av)
	for z: LawnZombie in struck:
		var center := z.get_body_center()
		pts.append(center)
		z.apply_shock_tint(0.28)
		z.take_damage(dmg, ctx)
		_apply_status_from_def(z, def)
		if not hit_vfx_path.is_empty():
			vfx.spawn_effect(hit_vfx_path, center, {"scale": 0.42})
	vfx.spawn_beam(pts, Color(0.45, 0.85, 1.0, 1.0), 7.5, 0.25, true)
	world.shots_fired += 1

func _fire_melee_attack(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var dmg := float(def.get("attack_damage", 30.0)) * plant.mint_damage_mult
	var ctx := DamageContext.from_data(def, StringName(plant.kind))
	var cell_w := float(world.grid.cell_size.x)
	var front := float(def.get("front_range_px", cell_w * 1.5))
	var back := float(def.get("back_range_px", 0.0))
	var cleave := bool(def.get("melee_cleave", false))
	var candidates: Array[LawnZombie] = []
	for z: LawnZombie in world.zombies.duplicate():
		if not _is_hostile_zombie(z) or z.row != plant.row:
			continue
		var dx := z.position.x - plant.position.x
		if (dx >= -20.0 and dx <= front) or (back > 0.0 and dx < -20.0 and -dx <= back):
			candidates.append(z)
	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: LawnZombie, b: LawnZombie): return absf(a.position.x - plant.position.x) < absf(b.position.x - plant.position.x))
	var targets: Array[LawnZombie] = []
	if cleave:
		targets = candidates
	else:
		targets.append(candidates[0])
	var hit_vfx_path := str(def.get("hit_vfx", ""))
	for z: LawnZombie in targets:
		z.take_damage(dmg, ctx)
		_apply_status_from_def(z, def)
		if not hit_vfx_path.is_empty():
			vfx.spawn_effect(hit_vfx_path, z.get_body_center(), {"scale": 0.36})
	world.shots_fired += 1

func _fire_chomp_attack(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var front := float(def.get("front_range_px", float(world.grid.cell_size.x) * 1.9))
	var target: LawnZombie = null
	for z: LawnZombie in world.zombies:
		if not _is_hostile_zombie(z) or z.row != plant.row:
			continue
		var dx := z.position.x - plant.position.x
		if dx >= -20.0 and dx <= front:
			if target == null or z.position.x < target.position.x:
				target = z
	if target == null:
		return
	if target.max_health >= 2000.0:
		target.take_damage(400.0 * plant.mint_damage_mult, DamageContext.create(DamageContext.CRUSH, StringName(plant.kind)))
	else:
		target.eject_from_lawn(DamageContext.create(DamageContext.SWALLOW, StringName(plant.kind)))
		plant.start_chewing(float(def.get("chew_duration", 10.0)))
	world.shots_fired += 1

func _on_plant_chew_finished(plant: LawnPlant) -> void:
	if not is_instance_valid(plant) or not plant.alive or world.phase != world.Phase.PLAYING:
		return
	var finish_action := str(plant.definition.get("chew_finish_action", ""))
	if finish_action == "produce_sun":
		world._produce_sun(plant)
	elif finish_action == "spit_projectile" and plant.definition.has("spit_projectile"):
		_spawn_single_projectile(plant, plant.definition.spit_projectile, float(plant.definition.get("spit_damage", 100.0)) * plant.mint_damage_mult, plant.row, 0.0, null)

func _fire_squash_attack(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var front := float(def.get("front_range_px", float(world.grid.cell_size.x) * 1.65))
	var back := float(def.get("back_range_px", float(world.grid.cell_size.x) * 1.15))
	var target: LawnZombie = null
	for z: LawnZombie in world.zombies:
		if not _is_hostile_zombie(z) or z.row != plant.row:
			continue
		var dx := z.position.x - plant.position.x
		if dx >= -back and dx <= front:
			if target == null or absf(dx) < absf(target.position.x - plant.position.x):
				target = z
	if target == null:
		return
	plant.start_squash_leap(Vector2(target.position.x, plant.position.y), target, 0.42, 125.0)
	world.shots_fired += 1

func _on_plant_squash_landed(plant: LawnPlant, target: LawnUnit) -> void:
	if not is_instance_valid(plant):
		return
	var dmg := float(plant.definition.get("attack_damage", 1800.0)) * plant.mint_damage_mult
	var ctx := DamageContext.create(DamageContext.CRUSH, StringName(plant.kind))
	var land_pos := plant.position
	for z: LawnZombie in world.zombies.duplicate():
		if _is_hostile_zombie(z) and z.row == plant.row and absf(z.position.x - land_pos.x) <= 72.0:
			z.take_damage(dmg, ctx)
	if is_instance_valid(target) and target.alive:
		target.take_damage(dmg, ctx)
	vfx.spawn_effect("res://assets/plant_vfx/actors/vfx_phatbeet_hit.json", land_pos + Vector2(0.0, -18.0), {"scale": 0.72})
	plant.consume_instant()

func _fire_knockback_attack(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var front := float(def.get("front_range_px", float(world.grid.cell_size.x) * 1.2))
	var knock_px := float(def.get("knockback_px", 210.0))
	var dmg := float(def.get("attack_damage", 20.0)) * plant.mint_damage_mult
	var ctx := DamageContext.from_data(def, StringName(plant.kind))
	var hits := 0
	for z: LawnZombie in world.zombies.duplicate():
		if not _is_hostile_zombie(z) or z.is_airborne() or z.row != plant.row:
			continue
		var dx := z.position.x - plant.position.x
		if dx >= -25.0 and dx <= front:
			var dest_x := minf(float(world.level_data.enemy_spawn_x) - 20.0, z.position.x + knock_px)
			z.launch_leap(Vector2(dest_x, z.position.y), z.row, 0.48, 86.0)
			if dmg > 0.0:
				z.take_damage(dmg, ctx)
			hits += 1
	if hits > 0:
		if plant.uses_remaining > 0:
			plant.uses_remaining -= 1
		world.shots_fired += 1

func _fire_spike_attack(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var dmg := float(def.get("attack_damage", 15.0)) * plant.mint_damage_mult
	var ctx := DamageContext.from_data(def, StringName(plant.kind))
	var rad := float(def.get("tile_hit_radius", float(world.grid.cell_size.x) * 0.65))
	var hit_vfx_path := str(def.get("hit_vfx", ""))
	var hits := 0
	for z: LawnZombie in world.zombies.duplicate():
		if _is_hostile_zombie(z) and not z.is_airborne() and z.row == plant.row and absf(z.position.x - plant.position.x) <= rad:
			z.take_damage(dmg, ctx)
			_apply_status_from_def(z, def)
			if not hit_vfx_path.is_empty():
				vfx.spawn_effect(hit_vfx_path, z.position + Vector2(0.0, -20.0), {"scale": 0.36})
			hits += 1
	if hits > 0:
		world.shots_fired += 1

func _fire_charm_bolt(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var target := _find_nearest_zombie(plant.position, -1, false)
	if target == null:
		return
	var data: Dictionary = def.get("projectile", {
		"vfx_actor": "res://assets/plant_vfx/actors/prj_caulipower.json",
		"motion": "homing",
		"speed": 340.0,
		"scale": 0.44,
		"hit_radius": 28.0,
		"despawn_x": 1400.0,
		"charm_on_hit": true,
	})
	_spawn_single_projectile(plant, data, 0.0, target.row, 0.0, target)

func _fire_drag_swallow(plant: LawnPlant) -> void:
	var def: Dictionary = plant.definition
	var target := _find_nearest_zombie(plant.position, -1 if str(def.get("targeting", "any_lane")) == "any_lane" else plant.row, str(def.get("targeting", "any_lane")) != "any_lane")
	if target == null:
		return
	var pos := target.position
	if def.has("attack_vfx") and def.attack_vfx is Dictionary:
		var av: Dictionary = def.attack_vfx
		vfx.spawn_effect(str(av.get("vfx_actor", "")), pos + Vector2(0.0, -16.0), av)
	if target.max_health >= 2000.0:
		target.take_damage(600.0 * plant.mint_damage_mult, DamageContext.create(DamageContext.CRUSH, StringName(plant.kind)))
	else:
		target.eject_from_lawn(DamageContext.create(DamageContext.SWALLOW, StringName(plant.kind)))
	if plant.uses_remaining > 0:
		plant.uses_remaining -= 1
		if plant.uses_remaining <= 0:
			plant.consume_instant()
	world.shots_fired += 1

func _fire_heal_ally(plant: LawnPlant) -> void:
	var allies := _find_wounded_allies(plant)
	if allies.is_empty():
		return
	var amount := float(plant.definition.get("heal_amount", 120.0)) * plant.mint_damage_mult
	var hvfx := str(plant.definition.get("hit_vfx", "res://assets/plant_vfx/actors/vfx_aloe_heal.json"))
	for ally: LawnPlant in allies:
		ally.heal(amount)
		if not hvfx.is_empty():
			vfx.spawn_effect(hvfx, ally.position + Vector2(0.0, -42.0), {"scale": 0.45})
	world.shots_fired += 1

# --- Instant & Reactive Effects ---

func _on_plant_instant_triggered(plant: LawnPlant) -> void:
	if world.phase != world.Phase.PLAYING or not is_instance_valid(plant):
		return
	var def: Dictionary = plant.definition
	_execute_area_effect(plant.position, plant.row, def, StringName(plant.kind), plant.mint_damage_mult)
	if bool(def.get("free_on_trigger", false)):
		plant.consume_instant()

func _execute_area_effect(origin: Vector2, row: int, def: Dictionary, source_kind: StringName, dmg_mult: float = 1.0) -> void:
	var area_mode := str(def.get("area_mode", "radius"))
	var dmg := float(def.get("instant_damage", def.get("attack_damage", 0.0))) * dmg_mult
	var ctx := DamageContext.from_data(def, source_kind)
	var cell_w := float(world.grid.cell_size.x)
	var targets: Array[LawnZombie] = []
	match area_mode:
		"lane":
			for z: LawnZombie in world.zombies.duplicate():
				if _is_hostile_zombie(z) and z.row == row:
					targets.append(z)
		"board":
			for z: LawnZombie in world.zombies.duplicate():
				if _is_hostile_zombie(z):
					targets.append(z)
		_:
			var row_span := int(def.get("effect_row_span", 1))
			var col_span := float(def.get("effect_range_cells", 1.65)) * cell_w
			for z: LawnZombie in world.zombies.duplicate():
				if _is_hostile_zombie(z) and abs(z.row - row) <= row_span and absf(z.position.x - origin.x) <= col_span:
					targets.append(z)

	var blow_flying := bool(def.get("blow_flying", false))
	var warp_back := bool(def.get("warp_back", false))
	var sun_per_hit := int(def.get("sun_per_hit", 0))
	var sun_burst := int(def.get("sun_burst", 0))
	for z: LawnZombie in targets:
		if blow_flying:
			if _is_flying_zombie(z):
				z.fling_offscreen(Vector2(1.0, -0.55), 1180.0, DamageContext.create(DamageContext.CRUSH, source_kind))
			continue
		if warp_back:
			var edge_x := float(world.level_data.enemy_spawn_x) - 24.0
			z.launch_leap(Vector2(edge_x, z.position.y), z.row, 0.52, 95.0)
			continue
		if dmg > 0.0:
			z.take_damage(dmg, ctx)
		_apply_status_from_def(z, def)
		if sun_per_hit > 0:
			world._add_sun(z.get_body_center(), z.position.y + 6.0, sun_per_hit)

	for i in sun_burst:
		var spread := (float(i) - float(sun_burst - 1) * 0.5) * 32.0
		world._add_sun(origin + Vector2(spread, -56.0), origin.y + 8.0, int(world.level_data.sun_pickup.value))

	# Spawn instant VFX
	if def.has("instant_vfx") and def.instant_vfx is Dictionary:
		var iv: Dictionary = def.instant_vfx
		if bool(iv.get("fill_lane", false)):
			var step := maxi(1, int(iv.get("fill_lane_step", 1)))
			for c in range(0, world.grid.columns, step):
				var fp: Vector2 = world.grid.foot(Vector2i(c, row)) + Vector2(0.0, float(iv.get("offset_y", -28.0)))
				vfx.spawn_effect(str(iv.get("vfx_actor", "")), fp, iv)
		else:
			var off: Array = iv.get("offset", [0.0, -34.0])
			vfx.spawn_effect(str(iv.get("vfx_actor", "")), origin + Vector2(float(off[0]), float(off[1])), iv)

	# Spawn tile liquid (e.g. Lava Guava molten lava pool!)
	if def.has("tile_liquid") and def.tile_liquid is Dictionary:
		var cell: Vector2i = world.grid.cell_at(origin)
		if world.grid.contains(cell):
			vfx.spawn_tile_liquid(def.tile_liquid, cell, world.grid.foot(cell) + Vector2(0.0, -14.0), DamageContext.from_data(def.tile_liquid, source_kind))

	# Scatter projectiles (e.g. Grapeshot's 8 bouncing grapes!)
	if def.has("scatter_projectile") and def.scatter_projectile is Dictionary:
		var sp: Dictionary = def.scatter_projectile
		var count := maxi(1, int(sp.get("count", 8)))
		var sdmg := float(sp.get("damage", 200.0)) * dmg_mult
		for i in count:
			var ang := float(i) * (360.0 / float(count))
			_spawn_single_projectile(null, sp, sdmg, row, ang, null, origin + Vector2(0.0, -34.0), source_kind)
	world.shots_fired += 1

func _on_plant_bitten(plant: LawnPlant, attacker_unit: LawnUnit) -> void:
	if not is_instance_valid(plant) or not is_instance_valid(attacker_unit) or not (attacker_unit is LawnZombie):
		return
	var attacker := attacker_unit as LawnZombie
	if not attacker.alive:
		return
	var def: Dictionary = plant.definition
	var thorns := float(def.get("thorns_damage", 0.0))
	if thorns > 0.0:
		var ctx := DamageContext.from_data(def.get("thorns_context", {}), StringName(plant.kind))
		attacker.take_damage(thorns * plant.mint_damage_mult, ctx)
		if def.has("hit_vfx"):
			vfx.spawn_effect(str(def.hit_vfx), attacker.get_body_center(), {"scale": 0.34})
	if bool(def.get("divert_lane_on_bite", false)) and not attacker.is_airborne():
		var candidates: Array[int] = []
		if attacker.row > 0:
			candidates.append(attacker.row - 1)
		if attacker.row + 1 < world.grid.rows:
			candidates.append(attacker.row + 1)
		if not candidates.is_empty():
			var next_row: int = candidates[world.rng.randi_range(0, candidates.size() - 1)]
			var target_y: float = world.grid.foot(Vector2i(0, next_row)).y
			attacker.launch_leap(Vector2(attacker.position.x + 18.0, target_y), next_row, 0.34, 42.0)
			vfx.spawn_effect("res://assets/plant_vfx/actors/vfx_stunion_gas.json", plant.position + Vector2(18.0, -38.0), {"scale": 0.25})
	if bool(def.get("charm_on_bite", false)):
		attacker.apply_charm()
		plant.consume_instant()
	elif bool(def.get("poison_on_bite", false)):
		attacker.apply_poison(float(def.get("poison_duration", 14.0)), float(def.get("poison_dps", 50.0)))
		vfx.spawn_effect("res://assets/plant_vfx/actors/vfx_shadowshroom_par.json", attacker.get_body_center(), {"scale": 0.55})
		plant.consume_instant()
	elif bool(def.get("fart_stun_on_bite", false)):
		attacker.take_damage(9999.0, DamageContext.create(DamageContext.NORMAL, StringName(plant.kind)))
		for z: LawnZombie in world.zombies.duplicate():
			if _is_hostile_zombie(z) and z.row == plant.row and z.position.x >= plant.position.x - 20.0:
				z.apply_stun(float(def.get("stun_duration", 4.0)), false)
				z.apply_poison(6.0, 25.0)
		vfx.spawn_effect("res://assets/plant_vfx/actors/vfx_chilibean_fart.json", plant.position + Vector2(24.0, -36.0), {"scale": 0.5})
		plant.consume_instant()

func _on_plant_died(plant: LawnPlant) -> void:
	if not is_instance_valid(plant):
		return
	var def: Dictionary = plant.definition
	var attacker := plant.last_attacker as LawnZombie
	if bool(def.get("charm_on_bite", false)) and is_instance_valid(attacker) and attacker.alive:
		attacker.apply_charm()
	if bool(def.get("poison_on_bite", false)) and is_instance_valid(attacker) and attacker.alive:
		attacker.apply_poison(float(def.get("poison_duration", 14.0)), float(def.get("poison_dps", 50.0)))
		vfx.spawn_effect("res://assets/plant_vfx/actors/vfx_shadowshroom_par.json", attacker.get_body_center(), {"scale": 0.55})
	if bool(def.get("fart_stun_on_bite", false)):
		if is_instance_valid(attacker) and attacker.alive:
			attacker.take_damage(9999.0, DamageContext.create(DamageContext.NORMAL, StringName(plant.kind)))
		for z: LawnZombie in world.zombies.duplicate():
			if _is_hostile_zombie(z) and z.row == plant.row and z.position.x >= plant.position.x - 20.0:
				z.apply_stun(float(def.get("stun_duration", 4.0)), false)
		vfx.spawn_effect("res://assets/plant_vfx/actors/vfx_chilibean_fart.json", plant.position + Vector2(24.0, -36.0), {"scale": 0.5})
	if def.has("on_death_effect") and def.on_death_effect is Dictionary:
		_execute_area_effect(plant.position, plant.row, def.on_death_effect, StringName(plant.kind), 1.0)

# --- Helpers ---

func _find_lob_target(plant: LawnPlant, row: int) -> LawnZombie:
	var best: LawnZombie = null
	for z: LawnZombie in world.zombies:
		if _is_hostile_zombie(z) and z.row == row and z.position.x >= plant.position.x - 20.0:
			if best == null or z.position.x < best.position.x:
				best = z
	return best

func _find_nearest_zombie(from_pos: Vector2, row_filter: int, ahead_only: bool) -> LawnZombie:
	var best: LawnZombie = null
	var best_d := INF
	for z: LawnZombie in world.zombies:
		if not _is_hostile_zombie(z):
			continue
		if row_filter >= 0 and z.row != row_filter:
			continue
		if ahead_only and z.position.x < from_pos.x - 16.0:
			continue
		var d := from_pos.distance_squared_to(z.get_body_center())
		if d < best_d:
			best_d = d
			best = z
	return best

func _dist_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)
