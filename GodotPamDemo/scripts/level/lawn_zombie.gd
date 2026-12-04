class_name LawnZombie
extends LawnUnit

enum TossMode { NONE, LEAPING, FLINGING }

signal arm_broken(zombie: LawnZombie, drop_visual: Node2D)
signal attack_impact(zombie: LawnZombie, target: LawnUnit, damage: float, context: DamageContext)

const DEFAULT_SPEED_VARIANCE := 0.12
const DEFAULT_ENTERING_SPEED_SCALE := 1.5
const DEFAULT_STRIDE_CURVE_AMPLITUDE := 0.35
const DEFAULT_ARM_DROP_HEALTH_PCT := 0.5

var bite_clock: float = 0.0
var speed_random_scale: float = 1.0
var entering_speed_scale: float = DEFAULT_ENTERING_SPEED_SCALE
var entering_lawn: bool = false
var lawn_enter_x: float = 1280.0
var use_speed_curve: bool = true
var have_arm: bool = true
var chill_remaining: float = 0.0
var chill_factor: float = 1.0
var poison_remaining: float = 0.0
var poison_dps: float = 0.0
var stun_remaining: float = 0.0
var frozen: bool = false
var shrunk: bool = false
var charmed: bool = false
var _arm_drop_health_pct: float = DEFAULT_ARM_DROP_HEALTH_PCT
var _speed_curve: PackedFloat32Array = PackedFloat32Array()
var _shrink_scale: float = 1.0
var _shrink_speed_scale: float = 1.0
var _shock_timer: float = 0.0
var _toss_mode: TossMode = TossMode.NONE
var _toss_start := Vector2.ZERO
var _toss_target := Vector2.ZERO
var _toss_target_row: int = 0
var _toss_elapsed: float = 0.0
var _toss_duration: float = 0.6
var _toss_height: float = 100.0
var _toss_velocity := Vector2.ZERO
var _toss_context: DamageContext
var _attacking: bool = false
var _attack_clip: String = ""
var _attack_hit_fired: bool = false
var _attack_commands: PackedStringArray = PackedStringArray()
var _current_target: LawnUnit = null

func configure(zombie_kind: String, lane: int, data: Dictionary, rng: RandomNumberGenerator = null) -> void:
	setup(zombie_kind, lane, data)
	if animation != null and (data.has("arm_hide_sprites") or data.has("arm_drop_sprites") or data.has("arm_show_sprites")):
		var hide_s := PackedStringArray()
		for item in data.get("arm_hide_sprites", []):
			hide_s.append(str(item))
		var drop_s := PackedStringArray()
		for item in data.get("arm_drop_sprites", []):
			drop_s.append(str(item))
		var show_s := PackedStringArray()
		for item in data.get("arm_show_sprites", []):
			show_s.append(str(item))
		if not hide_s.is_empty():
			animation.configure_arm_sprites(hide_s, drop_s, show_s)
	have_arm = bool(data.get("has_breakable_arm", animation != null and animation.has_breakable_arm()))
	_arm_drop_health_pct = clampf(float(data.get("arm_drop_health_pct", DEFAULT_ARM_DROP_HEALTH_PCT)), 0.0, 1.0)
	if animation != null:
		animation.set_arm_visible(true)
		if not animation.animation_command.is_connected(_on_zombie_animation_command):
			animation.animation_command.connect(_on_zombie_animation_command)
		if not animation.clip_finished.is_connected(_on_zombie_clip_finished):
			animation.clip_finished.connect(_on_zombie_clip_finished)
	_attacking = false
	_attack_clip = ""
	_attack_hit_fired = false
	_current_target = null
	_attack_commands = PackedStringArray()
	for cmd in data.get("attack_commands", []):
		_attack_commands.append(str(cmd))
	var variance := maxf(0.0, float(data.get("speed_variance", DEFAULT_SPEED_VARIANCE)))
	speed_random_scale = rng.randf_range(1.0 - variance, 1.0 + variance) if rng != null and variance > 0.0 else 1.0
	entering_speed_scale = maxf(0.1, float(data.get("entering_speed_scale", DEFAULT_ENTERING_SPEED_SCALE)))
	use_speed_curve = bool(data.get("use_speed_curve", true))
	_speed_curve = PackedFloat32Array()
	var custom_curve: Variant = data.get("speed_curve", [])
	if custom_curve is Array and not custom_curve.is_empty():
		for value in custom_curve:
			_speed_curve.append(float(value))
	elif animation != null:
		_speed_curve = animation.get_speed_curve(str(data.get("walk_clip", "")))
	var walk_clip := str(data.get("walk_clip", ""))
	if rng != null and animation != null and animation.clips.has(walk_clip):
		var clip_info: Dictionary = animation.clips[walk_clip]
		var start_f := int(clip_info.get("start", 0))
		var end_f := int(clip_info.get("end", start_f))
		if end_f > start_f:
			animation.seek_frame(rng.randi_range(start_f, end_f))
	chill_remaining = 0.0
	chill_factor = 1.0
	poison_remaining = 0.0
	poison_dps = 0.0
	stun_remaining = 0.0
	frozen = false
	shrunk = false
	charmed = false
	_shrink_scale = 1.0
	_shrink_speed_scale = 1.0
	_shock_timer = 0.0
	_toss_mode = TossMode.NONE
	_apply_visual_scale()

func is_airborne() -> bool:
	return _toss_mode != TossMode.NONE

func is_flinging() -> bool:
	return _toss_mode == TossMode.FLINGING

func get_speed_curve_multiplier() -> float:
	if not use_speed_curve or animation == null:
		return 1.0
	var progress := animation.get_clip_progress(str(definition.get("walk_clip", "")))
	if not _speed_curve.is_empty():
		var count := _speed_curve.size()
		if count == 1:
			return maxf(0.25, _speed_curve[0])
		var fidx := fposmod(progress * float(count), float(count))
		var i0 := int(floorf(fidx)) % count
		var i1 := (i0 + 1) % count
		var frac := fidx - floorf(fidx)
		return maxf(0.25, lerpf(_speed_curve[i0], _speed_curve[i1], frac))
	var amp := float(definition.get("speed_curve_amplitude", DEFAULT_STRIDE_CURVE_AMPLITUDE))
	return maxf(0.25, 1.0 + amp * sin(progress * TAU * 2.0))

func break_arm() -> void:
	if not have_arm:
		return
	have_arm = false
	var drop_visual: Node2D = null
	if animation != null:
		drop_visual = animation.create_arm_drop_visual()
		animation.set_arm_visible(false)
	arm_broken.emit(self, drop_visual)

func get_body_rect() -> Rect2:
	var h := maxf(60.0, float(definition.get("height", 115.0))) * _shrink_scale
	var w := 64.0 * _shrink_scale
	var offset := visual.position if visual != null else Vector2.ZERO
	return Rect2(position.x + offset.x - w * 0.5, position.y + offset.y - h, w, h)

func get_body_center() -> Vector2:
	var h := maxf(60.0, float(definition.get("height", 115.0))) * _shrink_scale
	var offset := visual.position if visual != null else Vector2.ZERO
	return position + offset + Vector2(0.0, -h * 0.5)

func take_damage(amount: float, context: DamageContext = null) -> void:
	var effective := amount * 2.0 if shrunk else amount
	super.take_damage(effective, context)
	if have_arm and max_health > 0.0 and health <= max_health * _arm_drop_health_pct + 0.001:
		var skip_arm: bool = not alive and (
			str(_death_response.get("mode", "")) in ["replace", "disappear"]
			or (context != null and (context.death_style == &"ash" or context.damage_type in [DamageContext.FIRE, DamageContext.ELECTRIC, DamageContext.EXPLOSION, DamageContext.SWALLOW]))
		)
		if not skip_arm:
			break_arm()

func apply_chill(duration: float, factor: float = 0.5) -> void:
	if not alive or duration <= 0.0:
		return
	chill_remaining = maxf(chill_remaining, duration)
	chill_factor = minf(chill_factor, clampf(factor, 0.2, 1.0))

func apply_poison(duration: float, dps: float = 45.0) -> void:
	if not alive or duration <= 0.0 or dps <= 0.0:
		return
	poison_remaining = maxf(poison_remaining, duration)
	poison_dps = maxf(poison_dps, dps)

func apply_stun(duration: float, is_freeze: bool = false) -> void:
	if not alive or duration <= 0.0:
		return
	stun_remaining = maxf(stun_remaining, duration)
	if is_freeze:
		frozen = true
	_update_status_tint()

func apply_shrink(scale_factor: float = 0.55, speed_scale: float = 0.75) -> void:
	if not alive:
		return
	shrunk = true
	_shrink_scale = minf(_shrink_scale, clampf(scale_factor, 0.45, 0.9))
	_shrink_speed_scale = minf(_shrink_speed_scale, clampf(speed_scale, 0.4, 1.0))
	_apply_visual_scale()

func apply_charm() -> void:
	if not alive or charmed:
		return
	charmed = true
	entering_lawn = false
	bite_clock = 0.0
	_attacking = false
	_current_target = null
	_apply_visual_scale()
	_update_status_tint()

func apply_shock_tint(duration: float = 0.14) -> void:
	if not alive or duration <= 0.0:
		return
	_shock_timer = maxf(_shock_timer, duration)
	_update_status_tint()

func _begin_death() -> void:
	_attacking = false
	_current_target = null
	super._begin_death()

func _can_play_hit_reaction() -> bool:
	return not _attacking

func get_attack_clip() -> String:
	return str(definition.get("attack_clip", definition.get("bite_clip", "")))

func get_attack_range() -> float:
	return float(definition.get("attack_range", 39.0))

func uses_action_attack() -> bool:
	if str(definition.get("attack_mode", "bite")) != "action" or animation == null:
		return false
	var clip := get_attack_clip()
	return not clip.is_empty() and animation.clips.has(clip)

func is_attacking() -> bool:
	return _attacking

func launch_leap(target_pos: Vector2, target_row: int, duration: float = 0.65, height: float = 105.0) -> void:
	if not alive or _toss_mode == TossMode.FLINGING:
		return
	_attacking = false
	_current_target = null
	_toss_mode = TossMode.LEAPING
	_toss_start = position
	_toss_target = target_pos
	_toss_target_row = target_row
	_toss_elapsed = 0.0
	_toss_duration = maxf(0.12, duration)
	_toss_height = maxf(16.0, height)
	bite_clock = 0.0

func fling_offscreen(direction: Vector2, speed: float = 1080.0, context: DamageContext = null) -> void:
	if not alive:
		return
	_attacking = false
	_current_target = null
	_toss_mode = TossMode.FLINGING
	var dir := direction
	if dir.length_squared() < 0.001:
		dir = Vector2(1.0, -0.7)
	else:
		dir = dir.normalized()
	if dir.y > -0.2:
		dir.y -= 0.45
		dir = dir.normalized()
	_toss_velocity = dir * maxf(400.0, speed)
	_toss_elapsed = 0.0
	_toss_context = context.snapshot() if context != null else DamageContext.create(DamageContext.CRUSH, &"power_toss")
	bite_clock = 0.0

func eject_from_lawn(context: DamageContext = null) -> void:
	if not alive:
		return
	_attacking = false
	_current_target = null
	alive = false
	_death_context = context.snapshot() if context != null else DamageContext.create(DamageContext.CRUSH, &"power_toss")
	_death_response = {"mode": "disappear", "clips": []}
	if animation != null:
		animation.playing = false
	visible = false
	queue_free()
	died.emit(self)

func advance(seconds: float, target: LawnPlant, enemy_zombie: LawnZombie = null) -> void:
	if not alive:
		_attacking = false
		_current_target = null
		return
	var combat_target: LawnUnit = enemy_zombie if charmed else (target if target != null else enemy_zombie)
	_current_target = combat_target
	if chill_remaining > 0.0:
		chill_remaining = maxf(0.0, chill_remaining - seconds)
		if chill_remaining <= 0.0:
			chill_factor = 1.0
	if poison_remaining > 0.0:
		poison_remaining = maxf(0.0, poison_remaining - seconds)
		var poison_ctx := DamageContext.create(DamageContext.NORMAL, &"power_mint_ail")
		take_damage(poison_dps * seconds, poison_ctx)
		if not alive:
			return
		if poison_remaining <= 0.0:
			poison_dps = 0.0
	_shock_timer = maxf(0.0, _shock_timer - seconds)
	if stun_remaining > 0.0:
		stun_remaining = maxf(0.0, stun_remaining - seconds)
		if stun_remaining <= 0.0:
			frozen = false
		_flash = maxf(0.0, _flash - seconds)
		_update_hit_flash()
		_update_status_tint()
		return
	_update_status_tint()
	if _toss_mode != TossMode.NONE:
		_attacking = false
		_advance_toss(seconds)
		return
	if entering_lawn and position.x <= lawn_enter_x:
		entering_lawn = false
	var scaled := seconds * (chill_factor if chill_remaining > 0.0 else 1.0) * (_shrink_speed_scale if shrunk else 1.0)
	var move_scale := speed_random_scale * (entering_speed_scale if entering_lawn and not charmed else 1.0)
	_flash = maxf(0.0, _flash - seconds)
	_update_hit_flash()
	if uses_action_attack():
		_advance_action_attack(scaled, move_scale, combat_target)
		queue_redraw()
		return
	animation.advance_seconds(scaled * move_scale)
	var clip: String
	var effective_bite := float(definition.bite_damage) * (0.5 if shrunk else 1.0)
	if charmed:
		if enemy_zombie == null:
			position.x += float(definition.speed) * scaled * speed_random_scale * get_speed_curve_multiplier()
			clip = str(definition.walk_clip)
		else:
			clip = str(definition.bite_clip)
			bite_clock -= scaled
			if bite_clock <= 0.0:
				var context := DamageContext.create(DamageContext.NORMAL, &"power_mint_enchant")
				enemy_zombie.take_damage(effective_bite, context)
				bite_clock += float(definition.bite_interval)
	else:
		if combat_target == null:
			position.x -= float(definition.speed) * scaled * move_scale * get_speed_curve_multiplier()
			clip = str(definition.walk_clip)
		else:
			clip = str(definition.bite_clip)
			bite_clock -= scaled
			if bite_clock <= 0.0:
				var context := DamageContext.from_data(definition.get("bite_context", {}), StringName(kind))
				if combat_target is LawnPlant:
					(combat_target as LawnPlant).last_attacker = self
				combat_target.take_damage(effective_bite, context)
				if combat_target is LawnPlant:
					var eaten_plant := combat_target as LawnPlant
					eaten_plant.update_damage_pose()
					eaten_plant.on_bitten(self)
				bite_clock += float(definition.bite_interval)
	if not _hit_clip.is_empty():
		_reaction_return_clip = clip
	elif animation.current_clip != clip:
		animation.play_clip(clip, true)
	queue_redraw()

func _advance_action_attack(scaled: float, move_scale: float, combat_target: LawnUnit) -> void:
	if not _attacking and combat_target != null and combat_target.alive:
		_attacking = true
		_attack_clip = get_attack_clip()
		_attack_hit_fired = false
		_hit_clip = ""
		animation.play_clip(_attack_clip, false)
	if _attacking:
		animation.advance_seconds(scaled * speed_random_scale)
		if _attacking and _attack_commands.is_empty() and not _attack_hit_fired:
			var fallback := float(definition.get("attack_fallback_progress", 0.5))
			if animation.get_clip_progress(_attack_clip) >= fallback:
				_trigger_attack_impact()
		if _attacking and (not animation.playing or animation.current_clip != _attack_clip):
			_attacking = false
		return
	var clip := str(definition.walk_clip)
	var step_scale := speed_random_scale if charmed else move_scale
	animation.advance_seconds(scaled * step_scale)
	var dist := float(definition.speed) * scaled * step_scale * get_speed_curve_multiplier()
	position.x += dist if charmed else -dist
	if not _hit_clip.is_empty():
		_reaction_return_clip = clip
	elif animation.current_clip != clip:
		animation.play_clip(clip, true)

func _on_zombie_animation_command(command: String, _argument: String) -> void:
	if not alive or not _attacking or animation == null or animation.current_clip != _attack_clip:
		return
	if command in _attack_commands:
		_trigger_attack_impact()

func _on_zombie_clip_finished(clip: String) -> void:
	if _attacking and clip == _attack_clip:
		if not _attack_hit_fired and _attack_commands.is_empty():
			_trigger_attack_impact()
		_attacking = false

func _trigger_attack_impact() -> void:
	_attack_hit_fired = true
	var base_dmg := float(definition.get("attack_damage", definition.get("bite_damage", 30.0)))
	var dmg := base_dmg * (0.5 if shrunk else 1.0)
	var context: DamageContext
	if charmed:
		context = DamageContext.create(DamageContext.CRUSH, &"power_mint_enchant")
	else:
		var ctx_data: Dictionary = definition.get("attack_context", definition.get("bite_context", {}))
		context = DamageContext.from_data(ctx_data, StringName(kind))
	var hit_target: LawnUnit = null
	if is_instance_valid(_current_target) and _current_target.alive:
		hit_target = _current_target
		if hit_target is LawnPlant:
			(hit_target as LawnPlant).last_attacker = self
		hit_target.take_damage(dmg, context)
		if hit_target is LawnPlant:
			var hit_plant := hit_target as LawnPlant
			hit_plant.update_damage_pose()
			hit_plant.on_bitten(self)
	attack_impact.emit(self, hit_target, dmg, context)

func _advance_toss(seconds: float) -> void:
	_flash = maxf(0.0, _flash - seconds)
	_update_hit_flash()
	animation.advance_seconds(seconds * 0.4)
	_toss_elapsed += seconds
	if _toss_mode == TossMode.LEAPING:
		var t := clampf(_toss_elapsed / _toss_duration, 0.0, 1.0)
		position = _toss_start.lerp(_toss_target, t)
		visual.position = Vector2(0.0, -4.0 * _toss_height * t * (1.0 - t))
		visual.rotation = sin(t * PI) * (0.28 if _toss_target.x >= _toss_start.x else -0.28)
		if t >= 1.0:
			row = _toss_target_row
			position = _toss_target
			visual.position = Vector2.ZERO
			visual.rotation = 0.0
			_toss_mode = TossMode.NONE
	elif _toss_mode == TossMode.FLINGING:
		position += _toss_velocity * seconds
		_toss_velocity.y += 420.0 * seconds
		visual.rotation += (7.5 if _toss_velocity.x >= 0.0 else -7.5) * seconds
		if position.x < -120.0 or position.x > 1560.0 or position.y < -140.0 or position.y > 1020.0:
			eject_from_lawn(_toss_context)

func _apply_visual_scale() -> void:
	if visual == null:
		return
	var sx := -_shrink_scale if charmed else _shrink_scale
	visual.scale = Vector2(sx, _shrink_scale)

func _update_status_tint() -> void:
	if visual == null:
		return
	if _shock_timer > 0.0:
		var pulse := 0.5 + 0.5 * sin(_shock_timer * 75.0)
		visual.modulate = Color(0.75 + 0.25 * pulse, 0.55 + 0.45 * pulse, 1.0, 1.0)
	elif frozen and stun_remaining > 0.0:
		visual.modulate = Color(0.48, 0.88, 1.0, 1.0)
	elif charmed:
		visual.modulate = Color(1.0, 0.66, 0.94, 1.0)
	elif stun_remaining > 0.0:
		visual.modulate = Color(1.0, 0.92, 0.58, 1.0)
	elif poison_remaining > 0.0:
		visual.modulate = Color(0.70, 0.98, 0.62, 1.0)
	elif chill_remaining > 0.0:
		visual.modulate = Color(0.58, 0.86, 1.0, 1.0)
	else:
		visual.modulate = Color.WHITE
