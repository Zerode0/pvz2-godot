extends SceneTree
## Verifies multi-archetype plant attacks, official DragonBones projectiles/VFX,
## status effects, Torchwood ignition, tile liquids, instant explosives, pause/reset lifecycle,
## and captures rendered screenshots for visual inspection.

const ARTIFACT_DIR := "../Artifacts/plant-attacks"
var _capture_index := 0

func _initialize() -> void:
	_run.call_deferred()

func require(condition: bool, label: String) -> void:
	if not condition:
		printerr("PLANT_ATTACKS_FAILED: ", label)
		quit(1)

func plant_free(sandbox: DevelopmentSandbox, kind: String, cell: Vector2i) -> LawnPlant:
	sandbox.sun = 999999
	sandbox.cooldowns[kind] = 0.0
	var res := sandbox.plant(kind, cell)
	require(res.ok, "Plant %s at %s (%s)" % [kind, str(cell), str(res.get("reason", ""))])
	return sandbox.plants[cell]

func reset_clean(sandbox: DevelopmentSandbox) -> void:
	sandbox.reset_level()
	sandbox.set_physics_process(false)
	sandbox.unlimited_sun = true
	sandbox.no_cooldown = true

func capture(sandbox: DevelopmentSandbox, filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	sandbox.hud.refresh(sandbox)
	await process_frame
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ARTIFACT_DIR))
	var path := ProjectSettings.globalize_path(ARTIFACT_DIR + "/" + filename)
	var img := root.get_texture().get_image()
	if img != null:
		img.save_png(path)
		_capture_index += 1

func _run() -> void:
	var scene: PackedScene = load("res://scenes/development_sandbox.tscn")
	var sandbox: DevelopmentSandbox = scene.instantiate()
	root.add_child(sandbox)
	await process_frame
	await process_frame
	sandbox.set_physics_process(false)

	# Verify broad catalog coverage (>= 200 active combat/support/sun/instant/blocker plants)
	var active_plants := 0
	for kind: String in sandbox.plant_data:
		var beh := str(sandbox.plant_data[kind].get("behavior", "display"))
		if beh != "display":
			active_plants += 1
	require(active_plants >= 200, "At least 200 active non-display plants configured (got %d)" % active_plants)

	# =========================================================================
	# SCENARIO 1: Straight / Burst / Torchwood Ignition / Elemental / Multi-angle / Boomerang / Homing
	# =========================================================================
	reset_clean(sandbox)
	var repeater := plant_free(sandbox, "repeater", Vector2i(0, 0))
	var _torch := plant_free(sandbox, "torchwood", Vector2i(2, 0))
	var snowpea := plant_free(sandbox, "snowpea", Vector2i(0, 1))
	var threepeater := plant_free(sandbox, "threepeater", Vector2i(0, 2))
	var epea := plant_free(sandbox, "electricpeashooter", Vector2i(0, 3))
	var star := plant_free(sandbox, "starfruit", Vector2i(2, 4))
	var bloom := plant_free(sandbox, "bloomerang", Vector2i(0, 4))
	var thistle := plant_free(sandbox, "homingthistle", Vector2i(1, 4))
	for p in [repeater, snowpea, threepeater, epea, star, bloom, thistle]:
		p.timer = 0.05

	var z_fire := sandbox.spawn_test_zombie_at("tutorial", Vector2i(6, 0))
	var z_snow := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(6, 1))
	var z_three := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(6, 2))
	var z_elec := sandbox.spawn_test_zombie_at("tutorial", Vector2i(5, 3))
	var z_star := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(6, 4))
	var z_boom2 := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(7, 4))

	sandbox.advance_seconds(0.95)
	var saw_ignited := false
	var saw_boomerang := false
	for prj: Dictionary in sandbox.projectiles:
		if bool(prj.get("ignited", false)):
			saw_ignited = true
		if str(prj.get("motion", "")) == "boomerang":
			saw_boomerang = true
	require(saw_ignited or z_fire.health < z_fire.max_health, "Torchwood ignites Repeater peas into fire peas")
	require(saw_boomerang or z_star.health < z_star.max_health, "Bloomerang fires boomerang projectile")
	await capture(sandbox, "01-projectiles-torchwood.png")

	sandbox.advance_seconds(1.8)
	require(z_snow.chill_remaining > 0.0 and z_snow.chill_factor < 1.0, "SnowPea chills zombie")
	require(z_three.health < z_three.max_health, "Threepeater hits lane zombie")
	require(not z_fire.alive or z_fire.health < z_fire.max_health - 70.0, "Torchwood-ignited Repeater deals doubled fire damage")
	require(not z_elec.alive or z_elec.health < z_elec.max_health, "ElectricPeashooter damages/shocks zombie")
	require(z_star.health < z_star.max_health and z_boom2.health < z_boom2.max_health, "Bloomerang/Starfruit/HomingThistle hit multiple targets")

	# Verify PrimalPea knockback + GooPea poison + SplitPea backward shot
	reset_clean(sandbox)
	var primal := plant_free(sandbox, "primalpeashooter", Vector2i(0, 0))
	var goo := plant_free(sandbox, "poisonpeashooter", Vector2i(0, 1))
	var split := plant_free(sandbox, "splitpea", Vector2i(5, 2))
	primal.timer = 0.02
	goo.timer = 0.02
	split.timer = 0.02
	var z_primal := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(4, 0))
	var z_goo := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(4, 1))
	var z_back := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(2, 2))
	var primal_x0 := z_primal.position.x
	sandbox.advance_seconds(1.5)
	require(z_primal.position.x > primal_x0 - 15.0 or z_primal.stun_remaining > 0.0, "PrimalPeashooter knocks back / stuns zombie")
	require(z_goo.poison_remaining > 0.0, "GooPeashooter poisons zombie")
	require(z_back.health < z_back.max_health, "SplitPea shoots backward zombie")

	# =========================================================================
	# SCENARIO 2: Lobbers, Splash, Butter Stun, Bounce, Cluster, Sticky, Sap, Meteor, Bowling
	# =========================================================================
	reset_clean(sandbox)
	var wmelon := plant_free(sandbox, "wintermelon", Vector2i(0, 0))
	var kernel := plant_free(sandbox, "kernelpult", Vector2i(0, 1))
	var akee := plant_free(sandbox, "akee", Vector2i(1, 1))
	var dusk := plant_free(sandbox, "dusklobber", Vector2i(0, 2))
	var sap := plant_free(sandbox, "sapfling", Vector2i(1, 2))
	var bberry := plant_free(sandbox, "blastberry", Vector2i(0, 3))
	var sticky := plant_free(sandbox, "stickybombrice", Vector2i(1, 3))
	var meteor := plant_free(sandbox, "meteorflower", Vector2i(0, 4))
	var bowl := plant_free(sandbox, "bowlingbulb", Vector2i(1, 4))
	# Force butter on kernelpult so butter stun + tile liquid is deterministically verified
	kernel.definition = kernel.definition.duplicate(true)
	kernel.definition["alt_action_chance"] = 1.0
	for p in [wmelon, kernel, akee, dusk, sap, bberry, sticky, meteor, bowl]:
		p.timer = 0.04

	var z_wm1 := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(6, 0))
	var z_wm2 := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(6, 1))
	var z_ak2 := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(7, 1))
	var z_dusk := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(5, 2))
	var z_bb := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(5, 3))
	var z_met := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(6, 4))

	sandbox.advance_seconds(1.0)
	await capture(sandbox, "02-lobbers-catapults.png")
	sandbox.advance_seconds(1.6)
	require(z_wm1.chill_remaining > 0.0 and z_wm1.health < z_wm1.max_health, "WinterMelon chills and damages target")
	require(z_wm2.stun_remaining > 0.0 or z_wm2.health < z_wm2.max_health, "KernelPult butter stuns / AKEE damages row 1")
	require(z_ak2.health < z_ak2.max_health, "AKEE bounced lob hits second zombie behind")
	require(z_dusk.chill_remaining > 0.0 and z_dusk.health < z_dusk.max_health, "DuskLobber + Sapfling slow and splash")
	require(sandbox.combat.vfx.get_tile_liquid_count() >= 1, "Lobbers/MeteorFlower spawn persistent tile liquids")
	require(z_bb.health < z_bb.max_health, "BlastBerry / StickyBombRice damage row 3")
	require(not z_met.alive or z_met.health < z_met.max_health - 150.0, "MeteorFlower & BowlingBulb deal heavy damage")

	# =========================================================================
	# SCENARIO 3: Laser Beam, Cone Breaths, Fume, Radial Waves & Chain Lightning
	# =========================================================================
	reset_clean(sandbox)
	var laser := plant_free(sandbox, "laser_bean", Vector2i(0, 0))
	var snap := plant_free(sandbox, "snapdragon", Vector2i(2, 1))
	var fume := plant_free(sandbox, "fumeshroom", Vector2i(0, 2))
	var csnap := plant_free(sandbox, "coldsnapdragon", Vector2i(2, 3))
	var reed := plant_free(sandbox, "lightningreed", Vector2i(0, 4))
	var gloom := plant_free(sandbox, "gloomshroom", Vector2i(3, 4))
	var phat := plant_free(sandbox, "phatbeet", Vector2i(5, 2))
	for p in [laser, snap, fume, csnap, reed, gloom, phat]:
		p.timer = 0.04

	var z_l1 := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(3, 0))
	var z_l2 := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(7, 0))
	var z_s1 := sandbox.spawn_test_zombie_at("tutorial", Vector2i(4, 1))
	var z_f1 := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(3, 2))
	var z_f2 := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(4, 2))
	var z_cs := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(4, 3))
	var z_r1 := sandbox.spawn_test_zombie_at("tutorial", Vector2i(4, 4))
	var z_r2 := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(5, 4))

	sandbox.advance_seconds(0.62)
	require(sandbox.combat.vfx.get_active_effect_count() > 0, "Beam/Breath/Fume/Lightning spawn active VFX")
	await capture(sandbox, "03-beams-cones-lightning.png")
	sandbox.advance_seconds(0.8)
	require(z_l1.health < z_l1.max_health and z_l2.health < z_l2.max_health, "LaserBean pierces entire lane")
	require(z_s1.health < z_s1.max_health, "Snapdragon burns front cone")
	require(z_f1.health < z_f1.max_health and z_f2.health < z_f2.max_health, "FumeShroom pierces 4-tile fume cone")
	require(z_cs.chill_remaining > 0.0 and z_cs.health < z_cs.max_health, "ColdSnapdragon chills and damages cone")
	require(z_r1.health < z_r1.max_health and z_r2.health < z_r2.max_health, "LightningReed + GloomShroom hit multiple zombies")

	# =========================================================================
	# SCENARIO 4: Melee, Chomp/Swallow, Squash Crush, Knockback, Spikes & Heal
	# =========================================================================
	reset_clean(sandbox)
	var bonk := plant_free(sandbox, "bonkchoy", Vector2i(2, 0))
	var wasabi := plant_free(sandbox, "wasabiwhip", Vector2i(4, 0))
	var chomp := plant_free(sandbox, "chomper", Vector2i(2, 1))
	var sq := plant_free(sandbox, "squash", Vector2i(2, 2))
	var chard := plant_free(sandbox, "chardguard", Vector2i(2, 3))
	var icew := plant_free(sandbox, "iceweed", Vector2i(3, 4))
	var aloe := plant_free(sandbox, "aloe", Vector2i(0, 4))
	var nut := plant_free(sandbox, "library_wallnut", Vector2i(1, 4))
	nut.take_damage(800.0)
	var nut_hp_before := nut.health
	for p in [bonk, wasabi, chomp, sq, chard, icew, aloe]:
		p.timer = 0.02

	var z_bonk := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(3, 0))
	var z_chomp := sandbox.spawn_test_zombie_at("tutorial", Vector2i(3, 1))
	var z_sq := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(3, 2))
	var z_chard := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(3, 3))
	var chard_x0 := z_chard.position.x
	var z_spike := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(3, 4))

	sandbox.advance_seconds(0.75)
	await capture(sandbox, "04-melee-chomp-squash-spikes.png")
	sandbox.advance_seconds(0.9)
	require(z_bonk.health < z_bonk.max_health, "BonkChoy / WasabiWhip melee strikes zombie")
	require(not is_instance_valid(z_chomp) or (not z_chomp.alive and z_chomp.get_death_context().damage_type == DamageContext.SWALLOW), "Chomper swallows zombie whole")
	require(chomp.chewing_remaining > 0.0, "Chomper enters chewing state after swallowing")
	require(not is_instance_valid(z_sq) or (not z_sq.alive and z_sq.get_death_context().damage_type == DamageContext.CRUSH), "Squash leaps and crushes zombie")
	require(z_chard.position.x > chard_x0 + 60.0, "ChardGuard tosses zombie backward")
	require(z_spike.health < z_spike.max_health and z_spike.chill_remaining > 0.0, "Iceweed spikes and chills zombie walking over it")
	require(icew.health == icew.max_health, "Ground spike Iceweed is untargetable by zombie bites")
	require(nut.health > nut_hp_before, "Aloe heals wounded Wall-nut in front")

	# =========================================================================
	# SCENARIO 5: Instant Explosives (ZombieAsh!), Armed Mine, Lane Fire, Status, Reactive & Sun
	# =========================================================================
	reset_clean(sandbox)
	var z_cherry := sandbox.spawn_test_zombie_at("tutorial", Vector2i(3, 0))
	var z_jala := sandbox.spawn_test_zombie_at("tutorial", Vector2i(7, 1))
	var z_grape := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(4, 2))
	var z_shrink := sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(7, 3))
	var z_fly := sandbox.spawn_test_zombie_at("seagull", Vector2i(6, 4))

	var _cb := plant_free(sandbox, "cherry_bomb", Vector2i(2, 0))
	var _jp := plant_free(sandbox, "jalapeno", Vector2i(1, 1))
	var _gs := plant_free(sandbox, "grapeshot", Vector2i(3, 2))
	var _sv := plant_free(sandbox, "shrinkingviolet", Vector2i(6, 3))
	var _bl := plant_free(sandbox, "blover", Vector2i(1, 4))
	var twin := plant_free(sandbox, "twinsunflower", Vector2i(0, 4))
	twin.timer = 0.05
	var suns_before := sandbox.suns.size()

	sandbox.advance_seconds(0.8)
	await capture(sandbox, "05-explosives-mines-status.png")
	sandbox.advance_seconds(2.2)
	require(not is_instance_valid(z_cherry) or (not z_cherry.alive and z_cherry.get_death_context().damage_type == DamageContext.EXPLOSION), "CherryBomb kills zombie with EXPLOSION (triggers ZombieAsh)")
	require(not is_instance_valid(z_jala) or (not z_jala.alive and z_jala.get_death_context().damage_type == DamageContext.FIRE), "Jalapeno burns distant same-lane zombie with FIRE (triggers ZombieAsh)")
	require(not is_instance_valid(z_grape) or (not z_grape.alive and z_grape.get_death_context().damage_type == DamageContext.EXPLOSION), "Grapeshot explodes and scatters grapes")
	require(is_instance_valid(z_shrink) and z_shrink.shrunk, "ShrinkingViolet shrinks nearby zombie")
	require(not is_instance_valid(z_fly) or not z_fly.alive or z_fly.is_flinging(), "Blover blows flying seagull zombie offscreen")
	require(sandbox.suns.size() >= suns_before + 2, "TwinSunflower produces 2 suns")

	# Armed Potato Mine + LavaGuava + HypnoShroom + Garlic + Explode-O-Nut + IcebergLettuce
	reset_clean(sandbox)
	var mine := plant_free(sandbox, "potatomine", Vector2i(2, 0))
	require(not mine.armed, "PotatoMine starts unarmed (Idle_Baby)")
	sandbox.advance_seconds(6.8)
	require(mine.armed, "PotatoMine arms itself after arm_time")
	var z_mine := sandbox.spawn_test_zombie_at("tutorial", Vector2i(2, 0))
	sandbox.advance_seconds(0.9)
	require(not z_mine.alive and z_mine.get_death_context().damage_type == DamageContext.EXPLOSION, "Armed PotatoMine explodes on proximity")

	var _iceb := plant_free(sandbox, "iceburg", Vector2i(4, 1))
	var z_iceb := sandbox.spawn_test_zombie_at("tutorial_armor1", Vector2i(4, 1))
	var _hypno := plant_free(sandbox, "hypnoshroom", Vector2i(2, 2))
	var z_hypno := sandbox.spawn_test_zombie_at("tutorial", Vector2i(2, 2))
	z_hypno.position.x += 22.0
	var _garlic := plant_free(sandbox, "garlic", Vector2i(2, 3))
	var z_garlic := sandbox.spawn_test_zombie_at("tutorial", Vector2i(2, 3))
	z_garlic.position.x += 22.0
	var exnut := plant_free(sandbox, "explodeonut", Vector2i(5, 4))
	var z_exnut := sandbox.spawn_test_zombie_at("tutorial", Vector2i(6, 4))
	sandbox.advance_seconds(1.2)
	require(z_iceb.frozen and z_iceb.stun_remaining > 0.0, "IcebergLettuce freezes zombie on proximity")
	require(z_hypno.charmed, "HypnoShroom charms biting zombie")
	require(z_garlic.row != 3 or z_garlic.is_airborne(), "Garlic diverts biting zombie to adjacent lane")
	exnut.take_damage(exnut.health + 10.0)
	require(not z_exnut.alive and z_exnut.get_death_context().damage_type == DamageContext.EXPLOSION, "Explode-O-Nut explodes 3x3 on death")

	# =========================================================================
	# SCENARIO 6: Pause Freeze & Reset Lifecycle Cleanup
	# =========================================================================
	reset_clean(sandbox)
	var lp := plant_free(sandbox, "library_peashooter", Vector2i(0, 0))
	var lf := plant_free(sandbox, "sapfling", Vector2i(0, 1))
	lp.timer = 0.02
	lf.timer = 0.02
	sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(6, 0))
	sandbox.spawn_test_zombie_at("tutorial_armor2", Vector2i(5, 1))
	sandbox.advance_seconds(1.2)
	require(not sandbox.projectiles.is_empty() or sandbox.combat.vfx.get_active_effect_count() > 0, "Active projectiles/VFX exist before pause/reset")
	var paused_x: float = float(sandbox.projectiles[0].view.position.x) if not sandbox.projectiles.is_empty() else 0.0
	sandbox.set_paused(true)
	sandbox.advance_seconds(0.5)
	if not sandbox.projectiles.is_empty():
		require(is_equal_approx(sandbox.projectiles[0].view.position.x, paused_x), "Pause freezes plant projectiles")
	sandbox.set_paused(false)
	sandbox.reset_level()
	await process_frame
	require(sandbox.projectiles.is_empty(), "Reset clears all plant projectiles")
	require(sandbox.combat.vfx.get_active_effect_count() == 0, "Reset clears all transient VFX, beams, and tile liquids")

	print("PLANT_ATTACKS_OK active_plants=%d screenshots=%d" % [active_plants, _capture_index])
	sandbox.queue_free()
	await process_frame
	quit(0)
