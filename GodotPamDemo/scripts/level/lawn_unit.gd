class_name LawnUnit
extends Node2D

const POWERUP_DEATH_EFFECTS := {
	&"power_zap": {"speed": 2.4, "max_hold": 0.28, "fade_duration": 0.25, "tint": "shock"},
	&"power_snow": {"speed": 1.8, "max_hold": 0.25, "fade_duration": 0.28, "tint": "frost"},
	&"power_mint": {"speed": 1.6, "max_hold": 0.25, "fade_duration": 0.28, "tint": "scorch"},
	&"power_mint_arma": {"speed": 1.6, "max_hold": 0.25, "fade_duration": 0.28, "tint": "scorch"},
	&"power_mint_pepper": {"speed": 1.6, "max_hold": 0.25, "fade_duration": 0.28, "tint": "scorch"},
	&"power_mint_fila": {"speed": 2.2, "max_hold": 0.28, "fade_duration": 0.25, "tint": "shock"},
	&"power_mint_winter": {"speed": 1.8, "max_hold": 0.25, "fade_duration": 0.28, "tint": "frost"},
}

signal died(unit: LawnUnit)
var definition: Dictionary
var kind: String
var row: int
var health: float
var max_health: float
var alive: bool = true
var show_health: bool = false
var animation: PamPlayer
var visual: Node2D
var _flash: float = 0.0
var _hit_clip: String = ""
var _reaction_return_clip: String = ""
var _death_clip: String = ""
var _death_fading := false
var _death_fade_elapsed := 0.0
var _death_context: DamageContext
var _death_response: Dictionary = {}
var _death_animation: PamPlayer
var _death_clips: Array[String] = []
var _death_step := 0
var _death_fade_duration := 0.3
var _death_advance_requested := false
var _death_elapsed := 0.0
var _death_speed_scale := 1.0
var _death_max_hold := -1.0
var _death_tint_mode := ""

func setup(unit_kind: String, lane: int, data: Dictionary) -> void:
	kind = unit_kind
	row = lane
	definition = data
	health = float(data.health)
	max_health = health
	alive = true
	var shadow := Sprite2D.new()
	shadow.name = "GroundShadow"
	shadow.texture = preload("res://assets/Shadow.png")
	var shadow_scale: Array = data.get("shadow_scale", [0.43, 0.34])
	var shadow_offset: Array = data.get("shadow_offset", [0.0, 0.0])
	shadow.scale = Vector2(float(shadow_scale[0]), float(shadow_scale[1]))
	shadow.position = Vector2(float(shadow_offset[0]), float(shadow_offset[1]))
	shadow.visible = bool(data.get("shadow_visible", true))
	add_child(shadow)
	visual = Node2D.new()
	add_child(visual)
	animation = ActorAnimationFactory.create(data)
	if animation == null:
		push_error("Could not load animation for " + kind)
		return
	animation.name = "Animation"
	visual.add_child(animation)
	animation.set_process(false)
	animation.clip_finished.connect(_on_reaction_finished)
	animation.animation_command.connect(_on_death_command)

func take_damage(amount: float, context: DamageContext = null) -> void:
	if not alive or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_flash = 0.13
	_update_hit_flash()
	queue_redraw()
	if health <= 0.0:
		alive = false
		_death_context = context.snapshot() if context != null else DamageContext.create()
		_begin_death()
		died.emit(self)
	else:
		_begin_hit_reaction()

## Action owners can defer a reaction while a source gameplay event is pending.
func _can_play_hit_reaction() -> bool:
	return true

func _begin_hit_reaction() -> void:
	var clip := str(definition.get("hit_clip", ""))
	if not _hit_clip.is_empty() or not animation.clips.has(clip) or not _can_play_hit_reaction():
		return
	_reaction_return_clip = animation.current_clip
	_hit_clip = clip
	animation.play_clip(clip, false)

func _begin_death() -> void:
	visual.position = Vector2.ZERO
	visual.rotation = 0.0
	visual.modulate = Color.WHITE
	_death_elapsed = 0.0
	var by_idle: Dictionary = definition.get("death_clips_by_idle", {})
	var previous := _reaction_return_clip if not _hit_clip.is_empty() else animation.current_clip
	_hit_clip = ""
	var responses: Dictionary = definition.get("death_responses", {})
	# Explicit normal overrides elemental damage; otherwise try style, then type.
	var keys: Array[StringName] = [_death_context.death_style, _death_context.damage_type]
	var started := false
	var matched_specific := false
	for key in keys:
		if key == DamageContext.NORMAL:
			break
		if responses.has(String(key)) and _try_death_response(responses[String(key)]):
			started = true
			matched_specific = true
			break
	if not started:
		var normal_clip := str(by_idle.get(previous, definition.get("death_clip", "")))
		started = _try_death_response({"mode": "actor", "clips": [normal_clip]})
	if not started:
		_death_response = {"mode": "fade", "clips": []}
		_death_fade_duration = float(definition.get("death_fade_duration", 0.3))
		animation.playing = false
		_death_fading = true
	_configure_powerup_death(matched_specific)
	if not matched_specific and _death_context != null and POWERUP_DEATH_EFFECTS.has(_death_context.source_id) and not is_queued_for_deletion():
		_death_fade_duration = float(POWERUP_DEATH_EFFECTS[_death_context.source_id].fade_duration)
		_update_death_tint()

func _configure_powerup_death(matched_specific: bool = false) -> void:
	if matched_specific or _death_context == null or not POWERUP_DEATH_EFFECTS.has(_death_context.source_id):
		_death_speed_scale = 1.0
		_death_max_hold = -1.0
		_death_tint_mode = ""
		return
	var cfg: Dictionary = POWERUP_DEATH_EFFECTS[_death_context.source_id]
	_death_speed_scale = float(cfg.get("speed", 1.0))
	_death_max_hold = float(cfg.get("max_hold", -1.0))
	_death_tint_mode = str(cfg.get("tint", ""))

func _update_death_tint() -> void:
	match _death_tint_mode:
		"shock":
			var pulse := 0.5 + 0.5 * sin(_death_elapsed * 75.0)
			visual.modulate = Color(0.75 + 0.25 * pulse, 0.55 + 0.45 * pulse, 1.0, 1.0)
		"frost":
			visual.modulate = Color(0.58, 0.86, 1.0, 1.0)
		"scorch":
			visual.modulate = Color(0.32, 0.26, 0.24, 1.0)

## Snapshots let completion listeners inspect the fatal hit without retaining its source node.
func get_death_context() -> DamageContext:
	return _death_context.snapshot() if _death_context != null else null

func get_death_response() -> Dictionary:
	return _death_response.duplicate(true)

func _try_death_response(response: Dictionary) -> bool:
	var mode := str(response.get("mode", "actor"))
	if mode == "disappear":
		_death_response = response.duplicate(true)
		animation.playing = false
		visible = false
		queue_free()
		return true
	if mode not in ["actor", "replace"]:
		return false
	var player := animation
	if mode == "replace":
		var path := str(response.get("animation", ""))
		var exists := FileAccess.file_exists(path) if path.ends_with(".json") else ResourceLoader.exists(path)
		if not exists:
			return false
		player = ActorAnimationFactory.create(response)
		if player == null:
			return false
		if bool(response.get("scale_to_unit_height", false)) and player is SampledActorPlayer:
			var sampled := player as SampledActorPlayer
			if sampled._actor != null:
				var bounds: Array = sampled._actor.data.get("bounds", [])
				if bounds.size() >= 4 and float(bounds[3]) > 1.0:
					var target_height := float(definition.get("height", 120.0)) * float(response.get("scale_multiplier", 1.0))
					var zoom := target_height / float(bounds[3])
					player.scale = Vector2.ONE * zoom
					player.position = -player.animation_asset.origin * zoom
					var offset: Array = response.get("visual_offset", [0.0, 0.0])
					player.position += Vector2(float(offset[0]), float(offset[1]))
	var clips: Array[String] = []
	clips.assign(response.get("clips", []))
	var valid := not clips.is_empty()
	for clip in clips:
		valid = valid and player.clips.has(clip)
	if not valid:
		if player != animation:
			player.free()
		return false
	# Only replace the body after the entire sequence and resource are available.
	_death_response = response.duplicate(true)
	_death_animation = player
	_death_clips = clips
	_death_step = 0
	_death_fade_duration = float(response.get("fade_duration", definition.get("death_fade_duration", 0.3)))
	if player != animation:
		animation.playing = false
		animation.visible = false
		get_node("GroundShadow").visible = bool(response.get("shadow_visible", false))
		player.name = "DeathEffect"
		visual.add_child(player)
		player.set_process(false)
		player.clip_finished.connect(_on_reaction_finished)
		player.animation_command.connect(_on_death_command)
	_death_clip = _death_clips[0]
	player.play_clip(_death_clip, false)
	return true

func _advance_death_clip() -> void:
	_death_advance_requested = false
	if _death_fading:
		return
	_death_step += 1
	if _death_step < _death_clips.size():
		_death_clip = _death_clips[_death_step]
		_death_animation.play_clip(_death_clip, false)
	else:
		_death_animation.playing = false
		_death_fading = true

func _on_death_command(command: String, _argument: String) -> void:
	if alive or _death_fading or _death_advance_requested or _death_animation == null:
		return
	var commands: Dictionary = _death_response.get("advance_commands", {})
	if commands.has(_death_clip) and command == str(commands[_death_clip]):
		# Finish dispatching this source frame before selecting the next clip.
		_death_animation.playing = false
		_death_advance_requested = true

## Driven by the session clock after removal from occupancy and target lists.
func advance_death(seconds: float) -> void:
	_death_elapsed += seconds
	_update_death_tint()
	if _death_advance_requested:
		_advance_death_clip()
	advance_visual(seconds, _death_speed_scale)
	if _death_animation != null and _death_animation != animation:
		_death_animation.advance_seconds(seconds * _death_speed_scale)
	if _death_advance_requested:
		_advance_death_clip()
	if _death_max_hold >= 0.0 and not _death_fading and _death_elapsed >= _death_max_hold:
		if _death_animation != null:
			_death_animation.playing = false
		_death_fading = true
	if not _death_fading:
		return
	_death_fade_elapsed += seconds
	var duration := _death_fade_duration
	modulate.a = maxf(0.0, 1.0 - _death_fade_elapsed / duration) if duration > 0.0 else 0.0
	if modulate.a <= 0.0:
		queue_free()

func _on_reaction_finished(clip: String) -> void:
	if not alive:
		if clip == _death_clip:
			_advance_death_clip()
		return
	if clip == _hit_clip:
		_hit_clip = ""
		animation.play_clip(_reaction_return_clip)

func advance_visual(seconds: float, playback_scale: float = 1.0) -> void:
	_flash = maxf(0.0, _flash - seconds)
	_update_hit_flash()
	animation.advance_seconds(seconds * playback_scale)

func _update_hit_flash() -> void:
	animation.set_hit_flash(0.7 * clampf(_flash / 0.13, 0.0, 1.0))

func set_show_health(enabled: bool) -> void:
	if show_health != enabled:
		show_health = enabled
		queue_redraw()

func _draw() -> void:
	if not alive:
		return
	if not show_health and health >= max_health:
		return
	var top := -float(definition.get("height", 100)) - 8.0
	var ratio := clampf(health / maxf(1.0, max_health), 0.0, 1.0)
	var bar_color := Color("b9e652")
	if ratio <= 0.25:
		bar_color = Color("f05a46")
	elif ratio <= 0.5:
		bar_color = Color("f3c24b")
	draw_rect(Rect2(-26, top, 52, 5), Color(0.08, 0.12, 0.06, 0.9))
	draw_rect(Rect2(-25, top + 1, 50.0 * ratio, 3), bar_color)
	if show_health:
		var font := ThemeDB.fallback_font
		if font != null:
			var label := "%d/%d" % [ceili(health), ceili(max_health)]
			var font_size := 12
			var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var text_pos := Vector2(-text_size.x * 0.5, top - 4.0)
			draw_string_outline(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0.04, 0.08, 0.04, 0.95))
			draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("f6fae6"))
