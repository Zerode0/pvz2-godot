class_name LawnZombie
extends LawnUnit

enum TossMode { NONE, LEAPING, FLINGING }

var bite_clock: float = 0.0
var chill_remaining: float = 0.0
var chill_factor: float = 1.0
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

func configure(zombie_kind: String, lane: int, data: Dictionary) -> void:
	setup(zombie_kind, lane, data)
	chill_remaining = 0.0
	chill_factor = 1.0
	_shock_timer = 0.0
	_toss_mode = TossMode.NONE

func is_airborne() -> bool:
	return _toss_mode != TossMode.NONE

func is_flinging() -> bool:
	return _toss_mode == TossMode.FLINGING

func get_body_rect() -> Rect2:
	var h := maxf(60.0, float(definition.get("height", 115.0)))
	var w := 64.0
	var offset := visual.position if visual != null else Vector2.ZERO
	return Rect2(position.x + offset.x - w * 0.5, position.y + offset.y - h, w, h)

func get_body_center() -> Vector2:
	var h := maxf(60.0, float(definition.get("height", 115.0)))
	var offset := visual.position if visual != null else Vector2.ZERO
	return position + offset + Vector2(0.0, -h * 0.5)

func apply_chill(duration: float, factor: float = 0.5) -> void:
	if not alive or duration <= 0.0:
		return
	chill_remaining = maxf(chill_remaining, duration)
	chill_factor = minf(chill_factor, clampf(factor, 0.2, 1.0))

func apply_shock_tint(duration: float = 0.14) -> void:
	if not alive or duration <= 0.0:
		return
	_shock_timer = maxf(_shock_timer, duration)

func launch_leap(target_pos: Vector2, target_row: int, duration: float = 0.65, height: float = 105.0) -> void:
	if not alive or _toss_mode == TossMode.FLINGING:
		return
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
	_toss_context = context.snapshot() if context != null else DamageContext.create(DamageContext.CRUSH, &"power_toss")

func eject_from_lawn(context: DamageContext = null) -> void:
	if not alive:
		return
	alive = false
	_death_context = context.snapshot() if context != null else DamageContext.create(DamageContext.CRUSH, &"power_toss")
	_death_response = {"mode": "disappear", "clips": []}
	animation.playing = false
	died.emit(self)
	visible = false
	queue_free()

func advance(seconds: float, target: LawnPlant) -> void:
	if not alive:
		return
	if chill_remaining > 0.0:
		chill_remaining = maxf(0.0, chill_remaining - seconds)
		if chill_remaining <= 0.0:
			chill_factor = 1.0
	_shock_timer = maxf(0.0, _shock_timer - seconds)
	_update_status_tint()
	if _toss_mode != TossMode.NONE:
		_advance_toss(seconds)
		return
	var rate := chill_factor if chill_remaining > 0.0 else 1.0
	var scaled := seconds * rate
	# Keep hit flash decaying at real session time while chilling slows action playback.
	_flash = maxf(0.0, _flash - seconds)
	_update_hit_flash()
	animation.advance_seconds(scaled)
	var clip: String
	if target == null:
		position.x -= float(definition.speed) * scaled
		clip = str(definition.walk_clip)
	else:
		clip = str(definition.bite_clip)
		bite_clock -= scaled
		if bite_clock <= 0.0:
			var context := DamageContext.from_data(definition.get("bite_context", {}), StringName(kind))
			target.take_damage(float(definition.bite_damage), context)
			target.update_damage_pose()
			bite_clock += float(definition.bite_interval)
	if not _hit_clip.is_empty():
		_reaction_return_clip = clip
	elif animation.current_clip != clip:
		animation.play_clip(clip)

func _advance_toss(seconds: float) -> void:
	_flash = maxf(0.0, _flash - seconds)
	_update_hit_flash()
	animation.advance_seconds(seconds * 0.4)
	if _toss_mode == TossMode.LEAPING:
		_toss_elapsed += seconds
		var t := clampf(_toss_elapsed / _toss_duration, 0.0, 1.0)
		position = _toss_start.lerp(_toss_target, t)
		var arc := 4.0 * _toss_height * t * (1.0 - t)
		visual.position = Vector2(0.0, -arc)
		visual.rotation = sin(t * PI) * (0.28 if _toss_target.x >= _toss_start.x else -0.28)
		if t >= 1.0:
			_toss_mode = TossMode.NONE
			row = _toss_target_row
			visual.position = Vector2.ZERO
			visual.rotation = 0.0
	elif _toss_mode == TossMode.FLINGING:
		position += _toss_velocity * seconds
		_toss_velocity.y += 420.0 * seconds
		visual.rotation += (7.5 if _toss_velocity.x >= 0.0 else -7.5) * seconds
		if position.x < -120.0 or position.x > 1560.0 or position.y < -140.0 or position.y > 1020.0:
			eject_from_lawn(_toss_context)

func _update_status_tint() -> void:
	if _shock_timer > 0.0:
		var pulse := 0.5 + 0.5 * sin(_shock_timer * 75.0)
		visual.modulate = Color(0.75 + 0.25 * pulse, 0.55 + 0.45 * pulse, 1.0, 1.0)
	elif chill_remaining > 0.0:
		visual.modulate = Color(0.58, 0.86, 1.0, 1.0)
	else:
		visual.modulate = Color.WHITE
