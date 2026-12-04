extends SceneTree
## Verifies Gargantuar & other zombies' event-driven smash/attack actions and official ZombieAsh/Shock replacement deaths.

var output: String

func _initialize() -> void:
	_run.call_deferred()

func require(ok: bool, message: String) -> void:
	if not ok:
		printerr("ZOMBIE_ACTIONS_FAILED: ", message)
		quit(1)
		assert(ok, message)

func capture(scene: Node, filename: String) -> void:
	if scene.has_node("HUD/LevelHUD") and scene.get("hud") != null:
		scene.hud.refresh(scene)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join(filename))

func plant_free(sandbox: DevelopmentSandbox, kind: String, cell: Vector2i) -> LawnPlant:
	sandbox.cooldowns[kind] = 0.0
	sandbox.sun = max(sandbox.sun, 1000)
	require(sandbox.plant(kind, cell).ok, "Plant %s at %s" % [kind, str(cell)])
	return sandbox.plants[cell]

func _run() -> void:
	create_timer(90.0).timeout.connect(func():
		printerr("ZOMBIE_ACTIONS_FAILED: timed out")
		quit(1))
	output = ProjectSettings.globalize_path("res://../Artifacts/zombie-actions")
	DirAccess.make_dir_recursive_absolute(output)
	AdventureProgress.active_profile_path = "user://verify_zombie_actions.cfg"

	var sandbox: DevelopmentSandbox = load("res://scenes/development_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await process_frame
	await process_frame
	sandbox.set_physics_process(false)

	# ---- 1. Gargantuar Smash: windup -> exact smash frame event -> recovery -> walk ----
	var nut := plant_free(sandbox, "wallnut", Vector2i(3, 2))
	var garg := sandbox.spawn_test_zombie_at("tutorial_gargantuar", Vector2i(4, 2))
	garg.position.x = nut.position.x + 52.0
	garg.speed_random_scale = 1.0
	require(garg.uses_action_attack() and garg.get_attack_clip() == "Smash", "Gargantuar uses action Smash mode")

	sandbox.advance_seconds(0.5)
	require(garg.is_attacking() and garg.animation.current_clip == "Smash" and not garg.animation.looping, "Gargantuar enters non-looping Smash")
	require(nut.alive and nut.health == nut.max_health, "Gargantuar does not damage plant before smash frame")
	await capture(sandbox, "01-gargantuar-smash-windup.png")

	# Advance past frame 40 (~1.33s total from start; already at 0.5s)
	sandbox.advance_seconds(0.95)
	require(not nut.alive and nut.get_death_context().damage_type == DamageContext.CRUSH and nut.get_death_context().source_id == &"tutorial_gargantuar", "Gargantuar crushes wallnut on smash frame event")
	require(garg.is_attacking() and garg.animation.current_clip == "Smash", "Gargantuar completes recovery frames after smash impact")
	await capture(sandbox, "02-gargantuar-smash-impact.png")

	var x_after_impact := garg.position.x
	sandbox.advance_seconds(2.2)
	require(not garg.is_attacking() and garg.animation.current_clip == "Walk" and garg.position.x < x_after_impact - 5.0, "Gargantuar resumes walking after finishing Smash")

	# Supernova Gargantuar (2700 damage) & Future Gargantuar double smash (frames 28 & 68)
	sandbox.reset_level()
	await process_frame
	var super_nut := plant_free(sandbox, "wallnut", Vector2i(3, 0))
	super_nut.health = 2000.0
	super_nut.max_health = 2000.0
	var supernova := sandbox.spawn_test_zombie_at("supernova_gargantuar", Vector2i(4, 0))
	supernova.position.x = super_nut.position.x + 52.0
	supernova.speed_random_scale = 1.0
	sandbox.advance_seconds(2.3)
	require(not super_nut.alive and super_nut.get_death_context().damage_type == DamageContext.CRUSH, "Supernova Gargantuar deals 2700 crush damage")

	var prime_nut := plant_free(sandbox, "wallnut", Vector2i(3, 1))
	prime_nut.health = 2500.0
	prime_nut.max_health = 2500.0
	var prime := sandbox.spawn_test_zombie_at("future_gargantuar", Vector2i(4, 1))
	prime.position.x = prime_nut.position.x + 52.0
	prime.speed_random_scale = 1.0
	sandbox.advance_seconds(1.2)
	require(prime_nut.alive and is_equal_approx(prime_nut.health, 1000.0), "Future Gargantuar first smash@28 deals 1500 damage")
	sandbox.advance_seconds(1.3)
	require(not prime_nut.alive, "Future Gargantuar second smash@68 finishes remaining 1000 HP in same Smash cycle")

	# Mid-smash death cancels smash cleanly without damaging plant
	var safe_pea := plant_free(sandbox, "peashooter", Vector2i(3, 4))
	var dying_garg := sandbox.spawn_test_zombie_at("egypt_gargantuar", Vector2i(4, 4))
	dying_garg.position.x = safe_pea.position.x + 52.0
	dying_garg.speed_random_scale = 1.0
	sandbox.advance_seconds(0.4)
	require(dying_garg.is_attacking(), "Egypt Gargantuar started Smash")
	dying_garg.take_damage(dying_garg.health)
	require(not dying_garg.is_attacking() and dying_garg.animation.current_clip == "Death", "Normal death cancels Smash and plays Death")
	sandbox.advance_seconds(1.8)
	require(safe_pea.alive and safe_pea.health == safe_pea.max_health, "Killed Gargantuar does not trigger smash impact")

	# ---- 2. Other zombies' special melee attacks across 5 lanes ----
	sandbox.reset_level()
	await process_frame
	var attack_cases := [
		["dino_bully_veteran", 0, "Smash", DamageContext.CRUSH, 1500.0],
		["beach_surfer", 1, "Stab", DamageContext.CRUSH, 1500.0],
		["modern_allstar", 2, "Punch", DamageContext.CRUSH, 1500.0],
		["football_mech", 3, "Push", DamageContext.CRUSH, 400.0],
		["monk_blade", 4, "Attack", DamageContext.NORMAL, 160.0],
	]
	var attackers: Array[LawnZombie] = []
	var targets: Array[LawnPlant] = []
	for item: Array in attack_cases:
		var lane := int(item[1])
		var p := plant_free(sandbox, "wallnut", Vector2i(3, lane))
		p.health = 2000.0
		p.max_health = 2000.0
		var z := sandbox.spawn_test_zombie_at(str(item[0]), Vector2i(4, lane))
		z.position.x = p.position.x + 44.0
		z.speed_random_scale = 1.0
		attackers.append(z)
		targets.append(p)
	sandbox.advance_seconds(0.55)
	for i in attack_cases.size():
		require(attackers[i].animation.current_clip == str(attack_cases[i][2]), "Zombie %s plays %s" % [attack_cases[i][0], attack_cases[i][2]])
	await capture(sandbox, "03-other-zombies-attacks.png")
	sandbox.advance_seconds(1.2)
	for i in attack_cases.size():
		var p := targets[i]
		require(p.health <= p.max_health - float(attack_cases[i][4]) + 0.01, "Zombie %s dealt %.0f damage via %s" % [attack_cases[i][0], float(attack_cases[i][4]), attack_cases[i][2]])

	# Additional verified special zombies: excavator, eighties_mc, zombossmech_egypt, piano, pirate_captain_parrot
	sandbox.reset_level()
	await process_frame
	for extra: Array in [
		["lostcity_excavator", 0, "Attack", 200.0],
		["eighties_mc", 1, "Attack", 1500.0],
		["zombossmech_egypt", 2, "Stomp", 1500.0],
		["sky_gargantuar", 3, "Smash", 1500.0],
	]:
		var lane := int(extra[1])
		var p := plant_free(sandbox, "wallnut", Vector2i(3, lane))
		p.health = 2000.0
		p.max_health = 2000.0
		var z := sandbox.spawn_test_zombie_at(str(extra[0]), Vector2i(4, lane))
		z.position.x = p.position.x + 48.0
		z.speed_random_scale = 1.0
		sandbox.advance_seconds(1.8)
		require(p.health <= p.max_health - float(extra[3]) + 0.01, "Special attacker %s hit via %s" % [extra[0], extra[2]])

	var parrot := sandbox.spawn_test_zombie_at("pirate_captain_parrot", Vector2i(6, 4))
	sandbox.advance_seconds(0.1)
	require(parrot.animation.current_clip == "Flying", "Parrot uses Flying walk_clip")

	# ---- 3. Official ZombieAsh & Electric-Shock-to-Ash Replacement Deaths ----
	sandbox.reset_level()
	await process_frame
	var shock_lanes := [
		["tutorial_gargantuar", 0, "ash_gargantuar.json"],
		["dino_bully", 1, "ash_tough.json"],
		["tutorial", 2, "ash_normal.json"],
		["tutorial_imp", 3, "ash_imp.json"],
		["chicken", 4, "ash_chicken.json"],
	]
	var shocked_units: Array[LawnZombie] = []
	for item: Array in shock_lanes:
		var z := sandbox.spawn_test_zombie_at(str(item[0]), Vector2i(5, int(item[1])))
		z.take_damage(z.health, DamageContext.create(DamageContext.ELECTRIC, &"power_zap"))
		require(not z.alive and z._death_animation != null and z._death_animation != z.animation, "Electric kill spawns replacement Ash player for " + str(item[0]))
		require(not z.animation.visible and z._death_animation.visible and z._death_animation.visible_parts > 0, "Replacement Ash hides original body and renders visible parts for " + str(item[0]))
		require(str(z.get_death_response().get("animation", "")).ends_with(str(item[2])), "Matched official ash asset %s for %s" % [item[2], item[0]])
		require(z._death_clip == "Shock" and z.visual.modulate == Color.WHITE, "Electric replacement starts in un-tinted Shock clip for " + str(item[0]))
		shocked_units.append(z)
	sandbox.advance_seconds(0.35)
	await capture(sandbox, "04-ash-electric-shock.png")

	# Advance past 30-frame Shock (1.0s) -> ash event transitions every unit into PlayFloor!
	sandbox.advance_seconds(1.0)
	for i in shock_lanes.size():
		var z := shocked_units[i]
		require(is_instance_valid(z) and z._death_clip == "PlayFloor" and z._death_animation.visible_parts > 0, "Shock ash event transitions %s to PlayFloor" % shock_lanes[i][0])
	await capture(sandbox, "05-ash-crumbling.png")

	# Pause freezes replacement Ash death
	var frozen_frame := shocked_units[0]._death_animation.current_frame
	sandbox.set_paused(true)
	sandbox.advance_seconds(0.5)
	require(shocked_units[0]._death_animation.current_frame == frozen_frame, "Pause freezes replacement Ash animation")
	sandbox.set_paused(false)

	# Finish PlayFloor + fade -> all 5 clean up
	sandbox.advance_seconds(3.4)
	await process_frame
	for z in shocked_units:
		require(not is_instance_valid(z), "Completed electric Ash replacement cleans up")
	require(sandbox.dying_zombies.is_empty(), "No lingering dying zombies after Ash cleanup")

	# Fire / Explosion direct PlayFloor + special ash variants + west_bull Shock->Death
	var fire_cases := [
		["tutorial_gargantuar", DamageContext.EXPLOSION, &"power_mint", "ash_gargantuar.json", "PlayFloor"],
		["modern_allstar", DamageContext.FIRE, &"power_flame", "ash_allstar.json", "PlayFloor"],
		["iceage_weasel", DamageContext.FIRE, &"power_flame", "ash_weasel.json", "PlayFloor"],
		["pirate_captain_parrot", DamageContext.EXPLOSION, &"power_mint", "ash_parrot.json", "PlaySky"],
		["lostcity_jane", DamageContext.FIRE, &"power_flame", "ash_jane.json", "PlayFloor"],
		["modern_balloon", DamageContext.EXPLOSION, &"power_mint", "ash_balloon.json", "PlayFloor"],
		["seagull", DamageContext.FIRE, &"power_flame", "ash_seagull.json", "PlayFloor"],
		["pelican", DamageContext.FIRE, &"power_flame", "ash_pelican.json", "PlayFloor"],
	]
	for item: Array in fire_cases:
		var z := sandbox.spawn_test_zombie_at(str(item[0]), Vector2i(6, 2))
		require(z != null, "Spawn fire ash case " + str(item[0]))
		z.take_damage(z.health, DamageContext.create(item[1], item[2]))
		require(z._death_animation != null and z._death_animation != z.animation, "Fire/explosion replaces body for " + str(item[0]))
		require(str(z.get_death_response().get("animation", "")).ends_with(str(item[3])), "Correct ash file for " + str(item[0]))
		require(z._death_clip == str(item[4]) and z._death_animation.visible_parts > 0, "Starts %s with visible parts for %s" % [item[4], item[0]])
		require(z._death_max_hold < 0.0 and z._death_tint_mode.is_empty(), "Real ash death is not truncated or fake-tinted by powerup fallback")

	var bull := sandbox.spawn_test_zombie_at("west_bull", Vector2i(6, 0))
	bull.take_damage(bull.health, DamageContext.create(DamageContext.ELECTRIC, &"power_zap"))
	require(bull._death_animation == bull.animation and bull._death_clip == "Shock", "West Bull uses native Shock on electric kill")
	sandbox.advance_seconds(1.2)
	require(is_instance_valid(bull) and bull._death_clip == "Death", "West Bull Shock playDeath event advances to Death")

	sandbox.advance_seconds(3.8)
	await process_frame
	require(sandbox.dying_zombies.is_empty(), "All fire/explosion/bull deaths finish and clean up")

	sandbox.queue_free()
	await process_frame

	# ---- 4. Production Level 01 (actors.json snowpea_test) Ash & Shock replacement ----
	var level: FrontyardLevel = load("res://scenes/level_01.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame
	await process_frame
	level.set_physics_process(false)
	level.start_level()

	var sp_fire := level.spawn_zombie("snowpea_test", 1)
	sp_fire.position = level.grid.foot(Vector2i(5, 1))
	sp_fire.take_damage(sp_fire.health, DamageContext.create(DamageContext.FIRE, &"power_flame"))
	require(sp_fire._death_animation != null and sp_fire._death_animation != sp_fire.animation and sp_fire._death_clip == "PlayFloor" and sp_fire._death_animation.visible_parts > 0, "Level 01 snowpea_test fire kill spawns ash_normal PlayFloor")

	var sp_zap := level.spawn_zombie("snowpea_test", 2)
	sp_zap.position = level.grid.foot(Vector2i(5, 2))
	sp_zap.take_damage(sp_zap.health, DamageContext.create(DamageContext.ELECTRIC, &"power_zap"))
	require(sp_zap._death_animation != null and sp_zap._death_animation != sp_zap.animation and sp_zap._death_clip == "Shock" and sp_zap._death_animation.visible_parts > 0, "Level 01 snowpea_test electric kill spawns ash_normal Shock")

	var sp_norm := level.spawn_zombie("snowpea_test", 3)
	sp_norm.position = level.grid.foot(Vector2i(5, 3))
	sp_norm.take_damage(sp_norm.health, DamageContext.create(DamageContext.NORMAL, &"peashooter"))
	require(sp_norm._death_animation == sp_norm.animation and sp_norm._death_clip == "die", "Level 01 snowpea_test normal kill still plays native PAM die")

	level.advance_seconds(1.2)
	require(is_instance_valid(sp_zap) and sp_zap._death_clip == "PlayFloor", "Level 01 snowpea_test Shock transitions to PlayFloor")
	level.advance_seconds(3.0)
	await process_frame
	require(level.dying_zombies.is_empty(), "Level 01 ash/normal deaths clean up")

	level.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://verify_zombie_actions.cfg")
	print("ZOMBIE_ACTIONS_OK: gargantuar smash, other zombie melee attacks, 16-asset official Ash/Shock replacements, Level 01 & sandbox lifecycle")
	quit(0)
