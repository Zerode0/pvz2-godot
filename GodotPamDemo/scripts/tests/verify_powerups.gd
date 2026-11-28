extends SceneTree
## Verifies PowerUp (金手指) attacks, compiled DragonBones VFX, HUD, input, chill/toss states, and cleanup.

var output: String

func _initialize() -> void:
	_run.call_deferred()

func require(ok: bool, message: String) -> void:
	if not ok:
		printerr("POWERUPS_FAILED: ", message)
		quit(1)
		assert(ok, message)

func move_mouse(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)

func press_mouse(at: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	move_mouse(at)
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)

func click_control(control: Control) -> void:
	await process_frame
	await process_frame
	var center := control.get_global_transform_with_canvas() * (control.size * 0.5)
	press_mouse(center, true)
	press_mouse(center, false)
	await process_frame

func canvas_pos(node: Node2D, local_pos: Vector2) -> Vector2:
	return node.get_global_transform_with_canvas() * local_pos

func capture(level: FrontyardLevel, filename: String) -> void:
	level.hud.refresh(level)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join(filename))

func _run() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func(): printerr("POWERUPS_FAILED: timeout"); quit(1))

	output = ProjectSettings.globalize_path("res://../Artifacts/powerups")
	DirAccess.make_dir_recursive_absolute(output)
	AdventureProgress.active_profile_path = "user://verify_powerups.cfg"

	# 1. Production Level01 HUD, selection, Zap attack & VFX, pause, cooldown.
	var level: FrontyardLevel = load("res://scenes/level_01.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame
	await process_frame
	level.set_physics_process(false)
	level.start_level()

	require(level.hud.powerup_buttons.size() == 4, "Level01 HUD builds all 4 PowerUp buttons")
	await click_control(level.hud.powerup_buttons.zap)
	require(level.powerups.selected == "zap" and level.selected.is_empty(), "Clicking Zap button selects PowerZap and clears plant card")
	var right_pos := canvas_pos(level.grid, Vector2(200, 200))
	press_mouse(right_pos, true, MOUSE_BUTTON_RIGHT)
	press_mouse(right_pos, false, MOUSE_BUTTON_RIGHT)
	await process_frame
	require(level.powerups.selected.is_empty(), "Right click cancels armed PowerUp")

	# Re-select Zap, spawn snowpea_test zombies, zap them via mouse input.
	await click_control(level.hud.powerup_buttons.zap)
	var z1 := level.spawn_zombie("snowpea_test", 2)
	var z2 := level.spawn_zombie("snowpea_test", 2)
	z1.position = level.grid.foot(Vector2i(6, 2))
	z2.position = level.grid.foot(Vector2i(7, 2))
	var zap_world := z1.get_body_center() + Vector2(36, 0)
	press_mouse(canvas_pos(level, zap_world), true)
	await process_frame
	level.advance_seconds(0.1)
	require(level.powerups.active_kind == "zap" and level.powerups.is_locked(), "PowerZap activates and locks timer")
	require(is_instance_valid(level.powerups._finger_player) and level.powerups._finger_player.visible_parts > 0, "PowerZapFinger renders compiled DragonBones parts")
	require(level.powerups._point_players.size() == 2 and level.powerups._point_players[0].visible_parts > 0, "PowerZapPoint spawns lightning arcs to each target")
	await capture(level, "01-power-zap.png")

	# Pause freezes active_remaining and VFX.
	var frozen_rem := level.powerups.active_remaining
	level.set_paused(true)
	var frozen_vfx: PamPlayer = level.powerups._transient_players.back()
	var frozen_frame := frozen_vfx.current_frame
	level.advance_seconds(1.0)
	require(level.powerups.active_remaining == frozen_rem and frozen_vfx.current_frame == frozen_frame, "Pause freezes PowerUp timer and VFX")
	level.set_paused(false)
	press_mouse(canvas_pos(level, zap_world), true)
	await process_frame

	# Finish zap lethal damage.
	level.advance_seconds(0.35)
	require(not z1.alive and z1.get_death_context().damage_type == DamageContext.ELECTRIC, "PowerZap records electric death context")
	require(not z2.alive and level.defeated >= 2, "PowerZap kills nearby zombies")
	press_mouse(canvas_pos(level, zap_world), false)
	await process_frame
	require(level.powerups._finger_player == null and not level.powerups._transient_players.is_empty(), "Releasing mouse transitions finger VFX to Die clip")

	# Drain remaining timer -> enters cooldown and confirms Zap-killed zombies disappear.
	level.advance_seconds(0.85)
	await process_frame
	require(not is_instance_valid(z1) and not is_instance_valid(z2) and level.dying_zombies.is_empty(), "PowerZap-killed zombies finish shock fade and disappear")
	level.advance_seconds(2.15)
	require(level.powerups.active_kind.is_empty() and float(level.powerups.cooldowns.zap) > 0.0, "Completed PowerZap enters cooldown")
	require(not level.select_powerup("zap"), "PowerZap cannot re-arm during cooldown in production level")

	# Snapshot isolation check.
	var snap := level.get_run_state()
	snap.powerups.cooldowns.zap = 0.0
	require(float(level.powerups.cooldowns.zap) > 0.0, "get_run_state().powerups is detached from live state")
	level.queue_free()
	await process_frame

	# 2. Sandbox: Power Toss, Power Flame, Power Snow, and Reset cleanup.
	var sandbox: DevelopmentSandbox = load("res://scenes/development_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await process_frame
	await process_frame
	sandbox.set_physics_process(false)
	sandbox.powerups.bypass_cooldown = true
	sandbox.powerups.bypass_cost = true

	# Power Zap in sandbox on electric-mapped iceage_dodo -> triggers verified "Shock" clip and disappears cleanly!
	await click_control(sandbox.hud.powerup_buttons.zap)
	var dodo := sandbox.spawn_test_zombie_at("iceage_dodo", Vector2i(6, 2))
	var dodo_at := dodo.get_body_center()
	press_mouse(canvas_pos(sandbox, dodo_at), true)
	sandbox.advance_seconds(0.45)
	require(not dodo.alive and dodo.get_death_context().damage_type == DamageContext.ELECTRIC and dodo._death_clip == "Shock", "PowerZap triggers electric death response on dodo")
	press_mouse(canvas_pos(sandbox, dodo_at), false)
	sandbox.advance_seconds(0.85)
	await process_frame
	require(not is_instance_valid(dodo) and sandbox.dying_zombies.is_empty(), "PowerZap-killed dodo finishes shock fade and disappears")
	sandbox.advance_seconds(2.65)

	# Power Toss: swipe once -> leap; swipe again airborne -> fling off-screen!
	await click_control(sandbox.hud.powerup_buttons.toss)
	require(sandbox.powerups.selected == "toss" and sandbox.selected_actor.is_empty(), "Selecting PowerToss in sandbox clears actor palette selection")
	var tossed := sandbox.spawn_test_zombie_at("tutorial", Vector2i(5, 2))
	var start_pos := tossed.get_body_center() - Vector2(55, 0)
	var end_pos := tossed.get_body_center() + Vector2(85, -10)
	press_mouse(canvas_pos(sandbox, start_pos), true)
	move_mouse(canvas_pos(sandbox, end_pos))
	await process_frame
	sandbox.advance_seconds(0.05)
	require(tossed.is_airborne() and not tossed.is_flinging(), "First PowerToss swipe launches zombie into airborne leap")
	require(not sandbox.powerups._transient_players.is_empty(), "PowerToss spawns PowerTossWind VFX")
	sandbox.advance_seconds(0.2)
	require(tossed.visual.position.y < -20.0, "Leaping zombie rises in parabolic arc")
	await capture(sandbox, "02-power-toss.png")
	press_mouse(canvas_pos(sandbox, end_pos), false)
	await process_frame

	# Second swipe while airborne flings zombie off-screen.
	var air_center := tossed.position + tossed.visual.position + Vector2(0, -50)
	press_mouse(canvas_pos(sandbox, air_center - Vector2(45, 0)), true)
	move_mouse(canvas_pos(sandbox, air_center + Vector2(65, -20)))
	await process_frame
	require(tossed.is_flinging(), "Second swipe on airborne zombie flings it off-screen")
	press_mouse(canvas_pos(sandbox, air_center), false)
	sandbox.advance_seconds(1.5)
	await process_frame
	require(not is_instance_valid(tossed) and sandbox.defeated >= 1, "Flung zombie exits screen and counts as defeated")
	sandbox.advance_seconds(4.0)

	# Power Flame: finger flame, tile burst, lingering ground fire, fire death response!
	await click_control(sandbox.hud.powerup_buttons.flame)
	var weasel := sandbox.spawn_test_zombie_at("pam_iceage_weasel", Vector2i(5, 1))
	var flame_p0 := sandbox.grid.foot(Vector2i(5, 1)) - Vector2(0, 40)
	var flame_p1 := sandbox.grid.foot(Vector2i(5, 2)) - Vector2(0, 40)
	press_mouse(canvas_pos(sandbox, flame_p0), true)
	sandbox.advance_seconds(0.1)
	move_mouse(canvas_pos(sandbox, flame_p1))
	await process_frame
	sandbox.advance_seconds(0.1)
	require(sandbox.powerups.active_kind == "flame" and sandbox.powerups._ground_fires.size() >= 2, "PowerFlame ignites lingering ground fire tiles")
	require(is_instance_valid(sandbox.powerups._finger_player) and sandbox.powerups._finger_player.visible_parts > 0, "PowerFireFinger renders compiled DragonBones parts")
	await capture(sandbox, "03-power-flame.png")
	sandbox.advance_seconds(0.5)
	require(not weasel.alive and weasel.get_death_context().damage_type == DamageContext.FIRE and weasel._death_clip == "weasel_burn", "PowerFlame triggers fire death response")
	press_mouse(canvas_pos(sandbox, flame_p1), false)
	var walker := sandbox.spawn_test_zombie_at("tutorial", Vector2i(5, 2))
	var walker_hp := walker.health
	sandbox.advance_seconds(0.6)
	require(walker.health < walker_hp, "Lingering ground fire continues burning zombies")
	sandbox.advance_seconds(4.5)

	# Power Snow: lobbed snowballs, icy splat, chill slow!
	await click_control(sandbox.hud.powerup_buttons.snow)
	var chilled_target := sandbox.spawn_test_zombie_at("tutorial", Vector2i(6, 3))
	var snow_at := chilled_target.get_body_center()
	press_mouse(canvas_pos(sandbox, snow_at), true)
	sandbox.advance_seconds(0.2)
	require(sandbox.powerups._snowballs.size() >= 2, "PowerSnow lobs spinning snowballs")
	await capture(sandbox, "04-power-snow-flight.png")
	sandbox.advance_seconds(0.28)
	require(chilled_target.chill_remaining > 0.0 and chilled_target.chill_factor < 1.0, "PowerSnow chills zombie on splash impact")
	require(not chilled_target.alive or chilled_target.health < chilled_target.max_health, "PowerSnow deals ice splash damage")
	require(not sandbox.powerups._bursts.is_empty(), "PowerSnow spawns icy splat burst on impact")
	await capture(sandbox, "05-power-snow-splat.png")
	press_mouse(canvas_pos(sandbox, snow_at), false)
	sandbox.advance_seconds(0.85)
	await process_frame
	require(not is_instance_valid(chilled_target) and sandbox.dying_zombies.is_empty(), "PowerSnow-killed zombie finishes frost fade and disappears")

	# Reset cleans up all active FX, snowballs, ground fires, and state.
	sandbox.reset_level()
	await process_frame
	require(sandbox.powerups.active_kind.is_empty() and sandbox.powerups.selected.is_empty(), "Reset clears PowerUp selection and timer")
	require(sandbox.powerups._ground_fires.is_empty() and sandbox.powerups._snowballs.is_empty() and sandbox.powerups._bursts.is_empty(), "Reset clears ground fires, snowballs, and bursts")
	require(sandbox.powerups._root.get_child_count() == 1, "Reset frees all transient PowerUp nodes except overlay")

	sandbox.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://verify_powerups.cfg")
	print("POWERUPS_OK")
	quit(0)
