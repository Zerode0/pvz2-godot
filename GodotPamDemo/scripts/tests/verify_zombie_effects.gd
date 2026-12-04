extends SceneTree
## Exercises the actual level scene, projectile path and session death lifecycle.

var level: FrontyardLevel
var output: String

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> bool:
	if not condition:
		printerr("ZOMBIE_EFFECTS_FAILED: ", message)
		quit(1)
	return condition

func capture(label: String) -> void:
	level.hud.refresh(level)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join(label + ".png"))

func _run() -> void:
	AdventureProgress.active_profile_path = "user://verify_zombie_effects.cfg"
	output = ProjectSettings.globalize_path("res://../Artifacts/zombie-effects")
	DirAccess.make_dir_recursive_absolute(output)
	level = load("res://scenes/development_sandbox.tscn").instantiate()
	level.level_path = "res://data/levels/development_sandbox.json"
	level.automatic_victory = false
	root.add_child(level)
	current_scene = level
	await process_frame
	level.set_physics_process(false)
	level.start_level()
	if not check(level.plant("peashooter", Vector2i(2, 2)).ok, "Plant a real shooter"):
		return
	var zombie := level.spawn_zombie("snowpea_test", 2)
	zombie.position.x = 860.0
	var other := level.spawn_zombie("snowpea_test", 1)
	other.position.x = 950.0
	zombie.take_damage(0.0)
	if not check(zombie.animation._hit_material == null, "Zero damage must not flash"):
		return
	await capture("01-walking")
	for tick in 240:
		level.advance_seconds(level.STEP)
		if zombie.health < zombie.max_health:
			break
	if not check(zombie.max_health == 300.0 and zombie.health == zombie.max_health - 25.0 and level.shots_fired > 0, "Actual pea collision damages the doubled-health zombie"):
		return
	if not check(zombie.animation._hit_material != null and other.animation._hit_material == null, "Hit flash is isolated to the damaged instance"):
		return
	await capture("02-hit")
	level.advance_seconds(0.15)
	if not check(is_zero_approx(float(zombie.animation._hit_material.get_shader_parameter("hit_flash"))), "Flash recovers after the hit"):
		return
	# Verify H key toggles health display across living plants and zombies.
	var key_h := InputEventKey.new()
	key_h.keycode = KEY_H
	key_h.pressed = true
	level._unhandled_input(key_h)
	if not check(level.show_health and level.get_run_state().show_health and zombie.show_health and level.plants[Vector2i(2, 2)].show_health, "H key enables health display for units"):
		return
	await capture("02b-health-key")
	level._unhandled_input(key_h)
	if not check(not level.show_health and not zombie.show_health, "H key toggles health display off"):
		return
	# Verify speed randomness and speed curve across spawned zombies.
	var random_scales := {}
	for i in 6:
		var sample_z := level.spawn_zombie("snowpea_test", 0)
		random_scales[sample_z.speed_random_scale] = true
		sample_z.queue_free()
		level.zombies.erase(sample_z)
	if not check(random_scales.size() >= 2, "Zombie speed randomness varies across instances"):
		return
	var curve_samples := {}
	for step_i in 15:
		curve_samples[snappedf(zombie.get_speed_curve_multiplier(), 0.01)] = true
		level.advance_seconds(0.1)
	if not check(curve_samples.size() >= 3, "Zombie walk speed follows a non-flat speed curve"):
		return
	# Verify arm loss at <= 50% HP for both PAM (snowpea_test) and sampled (tutorial) zombies.
	var arm_test := level.spawn_zombie("tutorial", 3)
	arm_test.position.x = 920.0
	if not check(arm_test.max_health == 360.0 and arm_test.have_arm and arm_test.animation.arm_visible, "Tutorial zombie has doubled health and intact arm"):
		return
	arm_test.take_damage(100.0)
	if not check(arm_test.have_arm and arm_test.animation.arm_visible, "Arm remains intact above 50% health"):
		return
	arm_test.take_damage(90.0)
	if not check(not arm_test.have_arm and not arm_test.animation.arm_visible and not level.dropped_arms.is_empty(), "Arm breaks at <= 50% health and spawns dropped arm"):
		return
	await capture("02c-arm-broken")
	level.advance_seconds(2.2)
	await process_frame
	if not check(level.dropped_arms.is_empty(), "Dropped arm settles, fades, and cleans up"):
		return
	arm_test.queue_free()
	level.zombies.erase(arm_test)
	if zombie.have_arm:
		zombie.take_damage(zombie.health - zombie.max_health * 0.5)
	if not check(not zombie.have_arm and not zombie.animation.arm_visible, "Snowpea PAM zombie also drops arm at <= 50% health"):
		return
	zombie.take_damage(zombie.health)
	var death_frame := zombie.animation.current_frame
	var death_position := zombie.position
	zombie.take_damage(999.0)
	if not check(not zombie.alive and zombie.visible and zombie.animation.current_clip == "die" and not zombie.animation.looping, "Lethal damage starts the original death clip once"):
		return
	if not check(level.defeated == 1 and not level.zombies.has(zombie) and level.dying_zombies.has(zombie), "Death immediately removes the combat target and counts once"):
		return
	level.set_paused(true)
	level.advance_seconds(2.0)
	if not check(zombie.animation.current_frame == death_frame and zombie.position == death_position, "Pause freezes the death and hit flash"):
		return
	level.set_paused(false)
	level.set_speed(2)
	level._physics_process(0.1)
	if not check(zombie.animation.current_frame >= death_frame + 5, "Scene speed drives the death animation"):
		return
	level.set_speed(1)
	level.advance_seconds(0.2)
	await capture("03-dying")
	# The same projectile path must pass the corpse and hit the next living zombie.
	var next := level.spawn_zombie("snowpea_test", 2)
	next.position.x = death_position.x + 200.0
	level.advance_seconds(0.5)
	await capture("04-falling")
	level.advance_seconds(0.5)
	await capture("05-fallen")
	level.advance_seconds(0.5)
	await capture("06-fading")
	if not check(zombie.position == death_position and zombie.modulate.a < 1.0, "Death stays in place, then fades after the clip"):
		return
	level.advance_seconds(0.4)
	await process_frame
	if not check(not is_instance_valid(zombie) and level.dying_zombies.is_empty() and next.health < next.max_health, "Finished corpse is freed and does not intercept projectiles"):
		return
	# Death stops biting; reset clears corpses that have not finished their clip.
	if not check(level.plant("wallnut", Vector2i(5, 1)).ok, "Plant a real bite target"):
		return
	var nut: LawnPlant = level.plants[Vector2i(5, 1)]
	other.position.x = nut.position.x + 20.0
	level.advance_seconds(0.1)
	if not check(nut.health < nut.max_health, "Living zombie bites"):
		return
	other.take_damage(other.health)
	var nut_health := nut.health
	level.advance_seconds(1.0)
	if not check(nut.health == nut_health, "Dying zombie cannot bite"):
		return
	level.reset_level()
	await process_frame
	if not check(not is_instance_valid(other) and level.dying_zombies.is_empty(), "Restart clears ongoing deaths"):
		return
	# The last kill must finish visibly before the result screen covers the board.
	level.automatic_victory = true
	level.start_level()
	var last := level.spawn_zombie("snowpea_test", 2)
	last.take_damage(last.health)
	level.advance_seconds(0.1)
	if not check(level.phase == level.Phase.PLAYING and level.get_run_state().zombie_count == 0, "Last corpse delays victory without counting as an enemy"):
		return
	level.advance_seconds(2.5)
	await process_frame
	if not check(level.phase == level.Phase.VICTORY and not is_instance_valid(last) and level.defeated == 1, "Victory follows death cleanup"):
		return
	# A mower uses the same death path, including when the run ends in defeat.
	level.reset_level()
	level.automatic_victory = false
	level.start_level()
	var mowed := level.spawn_zombie("snowpea_test", 0)
	mowed.position.x = level.grid.position.x - 30.0
	level.advance_seconds(0.1)
	if not check(not mowed.alive and level.dying_zombies.has(mowed), "Mower kill plays the same death"):
		return
	level.set_phase(level.Phase.DEFEAT)
	var ended_at := level.elapsed
	level.advance_seconds(2.5)
	await process_frame
	if not check(not is_instance_valid(mowed) and level.elapsed == ended_at, "End screen drains corpses without advancing combat"):
		return
	print("ZOMBIE_EFFECTS_OK: projectile hit/flash, original death, pause/speed, targeting/bites, reset, victory, mower/defeat")
	level.queue_free()
	await process_frame
	quit()
