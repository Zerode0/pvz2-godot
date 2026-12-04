class_name LawnPlant
extends LawnUnit

signal shot_requested(plant: LawnPlant)
signal sun_requested(plant: LawnPlant)
signal instant_triggered(plant: LawnPlant)
signal bitten(plant: LawnPlant, attacker: LawnUnit)
signal chew_finished(plant: LawnPlant)
signal squash_landed(plant: LawnPlant, target: LawnUnit)

var column: int
var timer: float = 0.4
var action_pending: bool = false
var last_action_command: String = ""
var using_alt_action: bool = false
var pending_action_clip: String = ""
var mint_buff_remaining: float = 0.0
var mint_damage_mult: float = 1.0
var mint_rate_mult: float = 1.0
var mint_shield: float = 0.0
var mint_shield_max: float = 0.0

var armed: bool = true
var arm_remaining: float = 0.0
var chewing_remaining: float = 0.0
var uses_remaining: int = -1
var growth_stage: int = 0
var growth_timer: float = 0.0
var sun_value_mult: float = 1.0
var last_attacker: LawnUnit = null
var _active_action_clip: String = ""
var _action_fired_count: int = 0
var _arming_anim: bool = false
var _growing_anim: bool = false
var _chew_ending: bool = false
var _instant_consumed: bool = false
var _squashing: bool = false
var _squash_start := Vector2.ZERO
var _squash_target_pos := Vector2.ZERO
var _squash_target_zombie: LawnUnit = null
var _squash_elapsed: float = 0.0
var _squash_duration: float = 0.42
var _squash_height: float = 120.0
var _action_commands: PackedStringArray = PackedStringArray()
var _ambient_vfx: PamPlayer = null
var _mint_aura: PamPlayer
var _mint_aura_retiring: bool = false
var _mint_aura_color := Color(1.0, 0.84, 0.30, 0.55)
var _alt_rng := RandomNumberGenerator.new()

func configure(plant_kind: String, cell: Vector2i, data: Dictionary) -> void:
	column = cell.x
	setup(plant_kind, cell.y, data)
	mint_buff_remaining = 0.0
	mint_damage_mult = 1.0
	mint_rate_mult = 1.0
	mint_shield = 0.0
	mint_shield_max = 0.0
	_mint_aura = null
	_mint_aura_retiring = false
	_mint_aura_color = Color(1.0, 0.84, 0.30, 0.55)
	_ambient_vfx = null
	action_pending = false
	last_action_command = ""
	using_alt_action = false
	pending_action_clip = ""
	_active_action_clip = ""
	_action_fired_count = 0
	_arming_anim = false
	_growing_anim = false
	_chew_ending = false
	_instant_consumed = false
	_squashing = false
	_squash_target_zombie = null
	last_attacker = null
	chewing_remaining = 0.0
	uses_remaining = int(data.get("max_uses", -1))
	growth_stage = 0
	sun_value_mult = 1.0
	_alt_rng.seed = hash(plant_kind) ^ (cell.x * 131 + cell.y * 977 + 17)

	_action_commands = PackedStringArray()
	var cmds: Variant = data.get("action_commands", [])
	if cmds is Array and not cmds.is_empty():
		for c in cmds:
			var s := str(c)
			if not s.is_empty():
				_action_commands.append(s)
	elif data.has("action_command"):
		var single := str(data.get("action_command", ""))
		if not single.is_empty():
			_action_commands.append(single)

	var arm_time := float(data.get("arm_time", 0.0))
	if arm_time > 0.0:
		armed = false
		arm_remaining = arm_time
		var unarmed_clip := str(data.get("unarmed_clip", ""))
		if not unarmed_clip.is_empty() and animation.clips.has(unarmed_clip):
			animation.play_clip(unarmed_clip, true)
	else:
		armed = true
		arm_remaining = 0.0

	var stages: Variant = data.get("grow_stages", [])
	if stages is Array and not stages.is_empty():
		var st0: Dictionary = stages[0]
		sun_value_mult = float(st0.get("sun_mult", 0.5))
		growth_timer = float(st0.get("duration", 12.0))
		var st_clip := str(st0.get("idle_clip", ""))
		if not st_clip.is_empty() and animation.clips.has(st_clip):
			animation.play_clip(st_clip, true)

	if str(data.get("behavior", "")) == "instant":
		timer = float(data.get("initial_delay", 0.05))
	else:
		timer = float(data.get("initial_delay", 0.4)) + row * 0.17

	if data.has("ambient_vfx") and data.ambient_vfx is Dictionary:
		_attach_ambient_vfx(data.ambient_vfx)

	animation.animation_command.connect(_on_command)
	animation.clip_finished.connect(_on_finished)
	died.connect(_on_plant_died)
	if animation.clips.has(animation.current_clip):
		var idle: Dictionary = animation.clips[animation.current_clip]
		var span := maxi(1, int(idle.end) - int(idle.start) + 1)
		animation.seek_frame(int(idle.start) + posmod(row * 7 + column * 3, span))

func _attach_ambient_vfx(cfg: Dictionary) -> void:
	var actor_path := str(cfg.get("vfx_actor", ""))
	if actor_path.is_empty():
		return
	var player := ActorAnimationFactory.create({"animation": actor_path, "display_scale": 1.0})
	if player == null:
		return
	var s := float(cfg.get("scale", 0.42))
	player.scale = Vector2(s, s)
	var offset: Array = cfg.get("offset", [0.0, -56.0])
	player.position = Vector2(float(offset[0]), float(offset[1]))
	player.z_index = int(cfg.get("z_index", 2))
	player.set_process(false)
	add_child(player)
	var clip_name := str(cfg.get("clip", ""))
	if clip_name.is_empty() or not player.clips.has(clip_name):
		clip_name = player.animation_asset.default_clip
	if player.clips.has(clip_name):
		player.play_clip(clip_name, true)
	_ambient_vfx = player

func is_untargetable_by_bite() -> bool:
	return bool(definition.get("untargetable_by_bite", false)) or _squashing or _instant_consumed

func is_igniting_peas() -> bool:
	return alive and bool(definition.get("ignite_peas", false))

func get_current_idle_clip() -> String:
	var stages: Variant = definition.get("grow_stages", [])
	if stages is Array and growth_stage >= 0 and growth_stage < stages.size():
		var st_clip := str(stages[growth_stage].get("idle_clip", ""))
		if not st_clip.is_empty() and animation.clips.has(st_clip):
			return st_clip
	if not armed:
		var unarmed_clip := str(definition.get("unarmed_clip", ""))
		if not unarmed_clip.is_empty() and animation.clips.has(unarmed_clip):
			return unarmed_clip
	var base := str(definition.get("idle_clip", animation.animation_asset.default_clip))
	return base if animation.clips.has(base) else animation.animation_asset.default_clip

func start_chewing(duration: float) -> void:
	if not alive or duration <= 0.0:
		return
	chewing_remaining = duration
	_chew_ending = false
	action_pending = false
	_active_action_clip = ""
	var chew_clip := str(definition.get("chew_clip", "Chewing"))
	if not animation.clips.has(chew_clip) and animation.clips.has("Chew"):
		chew_clip = "Chew"
	if animation.clips.has(chew_clip):
		animation.play_clip(chew_clip, true)

func start_squash_leap(target_pos: Vector2, target_zombie: LawnUnit, duration: float = 0.42, height: float = 120.0) -> void:
	if not alive or _squashing:
		return
	_squashing = true
	action_pending = true
	_squash_start = position
	_squash_target_pos = target_pos
	_squash_target_zombie = target_zombie
	_squash_elapsed = 0.0
	_squash_duration = maxf(0.16, duration)
	_squash_height = maxf(30.0, height)
	var jump_clip := "JumpR" if target_pos.x >= position.x else "JumpL"
	if not animation.clips.has(jump_clip):
		jump_clip = str(definition.get("action_clip", ""))
	if not jump_clip.is_empty() and animation.clips.has(jump_clip):
		animation.play_clip(jump_clip, false)

func consume_instant() -> void:
	if not alive:
		return
	_instant_consumed = true
	alive = false
	visible = false
	queue_free()
	died.emit(self)

func on_bitten(attacker: LawnUnit) -> void:
	if not alive or attacker == null:
		return
	last_attacker = attacker
	bitten.emit(self, attacker)

func apply_mint_buff(duration: float, damage_mult: float = 2.0, rate_mult: float = 1.6, aura_actor: String = "", aura_scale: float = 0.72, aura_color: Color = Color(1.0, 0.84, 0.30, 0.55)) -> void:
	if not alive or duration <= 0.0:
		return
	mint_buff_remaining = maxf(mint_buff_remaining, duration)
	mint_damage_mult = maxf(mint_damage_mult, damage_mult)
	mint_rate_mult = maxf(mint_rate_mult, rate_mult)
	_mint_aura_color = aura_color
	if not aura_actor.is_empty():
		if not is_instance_valid(_mint_aura):
			var aura := ActorAnimationFactory.create({"animation": aura_actor, "display_scale": 1.0})
			if aura != null:
				aura.scale = Vector2.ONE * aura_scale
				aura.position = Vector2(0.0, -8.0)
				aura.z_index = 0
				aura.set_process(false)
				add_child(aura)
				if is_instance_valid(visual):
					move_child(aura, visual.get_index())
				_mint_aura = aura
		if is_instance_valid(_mint_aura):
			_mint_aura.modulate = Color(aura_color.r, aura_color.g, aura_color.b, 0.55)
			_mint_aura_retiring = false
			var clip_name := "Idle" if _mint_aura.clips.has("Idle") else "Spawn"
			_mint_aura.play_clip(clip_name, clip_name == "Idle")
	_update_mint_tint()

func heal(amount: float) -> void:
	if not alive or amount <= 0.0:
		return
	health = minf(max_health, health + amount)
	update_damage_pose()
	queue_redraw()

func apply_mint_shield(amount: float) -> void:
	if not alive or amount <= 0.0:
		return
	heal(max_health)
	mint_shield = maxf(mint_shield, amount)
	mint_shield_max = maxf(mint_shield_max, mint_shield)
	queue_redraw()

func take_damage(amount: float, context: DamageContext = null) -> void:
	var effective := amount * 0.5 if mint_buff_remaining > 0.0 else amount
	if mint_shield > 0.0 and effective > 0.0:
		var absorbed := minf(mint_shield, effective)
		mint_shield = maxf(0.0, mint_shield - absorbed)
		effective -= absorbed
		_flash = 0.13
		_update_hit_flash()
		queue_redraw()
		if effective <= 0.0:
			return
	super.take_damage(effective, context)

func advance(seconds: float, target_ahead: bool) -> void:
	if not alive:
		return
	var rate := 1.0
	if mint_buff_remaining > 0.0:
		mint_buff_remaining = maxf(0.0, mint_buff_remaining - seconds)
		if mint_buff_remaining <= 0.0:
			mint_damage_mult = 1.0
			mint_rate_mult = 1.0
			mint_shield = 0.0
			mint_shield_max = 0.0
			_retire_mint_aura()
			queue_redraw()
		else:
			rate = mint_rate_mult
		_update_mint_tint()
	_advance_mint_aura(seconds)
	if is_instance_valid(_ambient_vfx):
		_ambient_vfx.advance_seconds(seconds * rate)

	var regen := float(definition.get("regen_hps", 0.0))
	if regen > 0.0 and health < max_health:
		heal(regen * seconds)

	if _squashing:
		advance_visual(seconds, rate)
		_squash_elapsed += seconds
		var t := clampf(_squash_elapsed / _squash_duration, 0.0, 1.0)
		position = _squash_start.lerp(_squash_target_pos, t)
		visual.position = Vector2(0.0, -4.0 * _squash_height * t * (1.0 - t))
		if t >= 1.0:
			visual.position = Vector2.ZERO
			_squashing = false
			action_pending = false
			squash_landed.emit(self, _squash_target_zombie)
		return

	advance_visual(seconds, rate)

	# Arming timer (Potato Mine, Primal Potato Mine, etc.)
	if not armed:
		if _arming_anim:
			if not animation.playing:
				_arming_anim = false
				armed = true
				animation.play_clip(get_current_idle_clip(), true)
			return
		arm_remaining -= seconds * rate
		if arm_remaining <= 0.0:
			var arm_clip := str(definition.get("arm_clip", "Grow"))
			if not arm_clip.is_empty() and animation.clips.has(arm_clip):
				_arming_anim = true
				animation.play_clip(arm_clip, false)
			else:
				armed = true
				animation.play_clip(get_current_idle_clip(), true)
		return

	# Sun-shroom multi-stage growth
	var stages: Variant = definition.get("grow_stages", [])
	if stages is Array and growth_stage + 1 < stages.size():
		if _growing_anim:
			if not animation.playing:
				_growing_anim = false
				animation.play_clip(get_current_idle_clip(), true)
			return
		growth_timer -= seconds * rate
		if growth_timer <= 0.0 and not action_pending:
			growth_stage += 1
			var next_st: Dictionary = stages[growth_stage]
			sun_value_mult = float(next_st.get("sun_mult", 1.0))
			growth_timer = float(next_st.get("duration", 14.0))
			var gclip := str(definition.get("grow_clip", "Grow"))
			if not gclip.is_empty() and animation.clips.has(gclip):
				_growing_anim = true
				animation.play_clip(gclip, false)
			else:
				animation.play_clip(get_current_idle_clip(), true)
			return

	# Chewing cooldown (Chomper, Toadstool, Snap Pea)
	if chewing_remaining > 0.0:
		chewing_remaining -= seconds * rate
		if chewing_remaining <= 0.0:
			var end_clip := str(definition.get("chew_end_clip", "ChewEnd"))
			if not end_clip.is_empty() and animation.clips.has(end_clip):
				_chew_ending = true
				animation.play_clip(end_clip, false)
			else:
				animation.play_clip(get_current_idle_clip(), true)
				chew_finished.emit(self)
		return
	if _chew_ending:
		if not animation.playing:
			_chew_ending = false
			animation.play_clip(get_current_idle_clip(), true)
			chew_finished.emit(self)
		return

	# Check fallback firing for action clips without frame events
	if action_pending and _action_fired_count == 0 and not _active_action_clip.is_empty():
		var fallback := float(definition.get("action_fallback_progress", 0.45))
		var use_fallback := _action_commands.is_empty() or bool(definition.get("allow_fallback_fire", false))
		if use_fallback and animation.get_clip_progress(_active_action_clip) >= fallback:
			_fire_action("fallback")

	if uses_remaining == 0:
		return

	timer -= seconds * rate
	if timer > 0.0 or action_pending or not _hit_clip.is_empty():
		return

	var beh := str(definition.behavior)
	var also_shoot := beh == "block" and bool(definition.get("also_shoot", false))
	if beh == "display" or (beh == "block" and not also_shoot):
		return
	if beh == "instant":
		var trig := str(definition.get("trigger", "immediate"))
		if trig != "immediate" and not target_ahead:
			return
		_begin_action_clip()
		return
	if (beh == "shoot" or also_shoot) and not target_ahead:
		return
	_begin_action_clip()

func _begin_action_clip() -> void:
	var action := pending_action_clip if not pending_action_clip.is_empty() else str(definition.get("action_clip", ""))
	pending_action_clip = ""
	using_alt_action = false
	var alt_chance := float(definition.get("alt_action_chance", 0.0))
	if alt_chance > 0.0 and _alt_rng.randf() < alt_chance:
		using_alt_action = true
		var alt_clip := str(definition.get("alt_action_clip", ""))
		if not alt_clip.is_empty() and animation.clips.has(alt_clip):
			action = alt_clip
	if action.is_empty() or not animation.clips.has(action):
		# Plants without an explicit attack clip still fire their effect cleanly on timer.
		timer = float(definition.get("interval", 1.5))
		_fire_action("direct")
		if alive and str(definition.behavior) == "instant" and bool(definition.get("consume_on_trigger", true)):
			consume_instant()
		return
	action_pending = true
	_active_action_clip = action
	_action_fired_count = 0
	timer = float(definition.get("interval", 1.5))
	animation.play_clip(action, false)

func _fire_action(command: String) -> void:
	if not alive:
		return
	_action_fired_count += 1
	last_action_command = command
	var beh := str(definition.behavior)
	if beh == "sun":
		sun_requested.emit(self)
	elif beh == "instant":
		instant_triggered.emit(self)
	elif beh == "shoot" or (beh == "block" and bool(definition.get("also_shoot", false))):
		shot_requested.emit(self)

func _update_mint_tint() -> void:
	if visual == null:
		return
	if mint_buff_remaining > 0.0:
		var pulse := 0.5 + 0.5 * sin(mint_buff_remaining * 8.0)
		var base := Color.WHITE.lerp(Color(_mint_aura_color.r, _mint_aura_color.g, _mint_aura_color.b, 1.0), 0.24 + 0.14 * pulse)
		visual.modulate = base
	else:
		visual.modulate = Color.WHITE

func _advance_mint_aura(seconds: float) -> void:
	if not is_instance_valid(_mint_aura):
		return
	_mint_aura.advance_seconds(seconds)
	if _mint_aura_retiring:
		if not _mint_aura.playing:
			_mint_aura.queue_free()
			_mint_aura = null
			_mint_aura_retiring = false
	elif not _mint_aura.playing and _mint_aura.current_clip == "Spawn" and _mint_aura.clips.has("Idle"):
		_mint_aura.play_clip("Idle", true)

func _retire_mint_aura() -> void:
	if not is_instance_valid(_mint_aura) or _mint_aura_retiring:
		return
	_mint_aura_retiring = true
	if _mint_aura.clips.has("Die"):
		_mint_aura.play_clip("Die", false)
	else:
		_mint_aura.queue_free()
		_mint_aura = null
		_mint_aura_retiring = false

func _on_plant_died(_unit: LawnUnit) -> void:
	mint_buff_remaining = 0.0
	mint_damage_mult = 1.0
	mint_rate_mult = 1.0
	mint_shield = 0.0
	mint_shield_max = 0.0
	if is_instance_valid(_mint_aura):
		_mint_aura.queue_free()
		_mint_aura = null
		_mint_aura_retiring = false
	if is_instance_valid(_ambient_vfx):
		_ambient_vfx.queue_free()
		_ambient_vfx = null

func _draw() -> void:
	super._draw()
	if alive and mint_shield > 0.0 and mint_shield_max > 0.0:
		var top := -float(definition.get("height", 100)) - 15.0
		var ratio := clampf(mint_shield / mint_shield_max, 0.0, 1.0)
		draw_rect(Rect2(-26, top, 52, 5), Color(0.06, 0.10, 0.16, 0.9))
		draw_rect(Rect2(-25, top + 1, 50.0 * ratio, 3), Color("66d9ff"))

func _on_command(command: String, _argument: String) -> void:
	if not alive or not action_pending or animation.current_clip != _active_action_clip:
		return
	if _action_commands.is_empty():
		return
	if command in _action_commands:
		_fire_action(command)

func _can_play_hit_reaction() -> bool:
	return not action_pending and not _squashing

func _on_finished(clip: String) -> void:
	if not alive or not action_pending or clip != _active_action_clip:
		return
	if _action_fired_count == 0:
		_fire_action("clip_end")
	action_pending = false
	_active_action_clip = ""
	if not alive:
		return
	if str(definition.behavior) == "instant" and bool(definition.get("consume_on_trigger", true)):
		consume_instant()
		return
	if str(definition.behavior) == "sun" and bool(definition.get("burst_once", false)):
		consume_instant()
		return
	if chewing_remaining <= 0.0 and not _squashing:
		animation.play_clip(get_current_idle_clip())

func update_damage_pose() -> void:
	if str(definition.behavior) != "block" or not alive or not _hit_clip.is_empty() or action_pending:
		return
	var clip: String = get_current_idle_clip()
	if health / max_health < 0.35:
		clip = str(definition.get("heavy_damage_clip", clip))
	elif health / max_health < 0.67:
		clip = str(definition.get("damage_clip", clip))
	if animation.clips.has(clip) and animation.current_clip != clip:
		animation.play_clip(clip)
