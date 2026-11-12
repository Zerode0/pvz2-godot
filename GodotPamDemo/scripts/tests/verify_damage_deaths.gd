extends SceneTree
## Real sandbox ownership and source assets; replacement is a weasel-only lifecycle fixture.

var sandbox: DevelopmentSandbox

func _initialize() -> void:
	_run.call_deferred()

func require(ok: bool, message: String) -> void:
	if not ok:
		printerr("DAMAGE_DEATHS_FAILED: ", message)
		quit(1)
		assert(ok, message)

func spawn(id: String = "pam_iceage_weasel") -> LawnZombie:
	var unit := sandbox.spawn_zombie(id, 0)
	unit.position.x = 1000
	unit.definition = unit.definition.duplicate(true)
	return unit

func response(unit: LawnUnit, data: Dictionary) -> void:
	unit.definition.death_responses = {"fire": data}

func _run() -> void:
	create_timer(45.0).timeout.connect(func():
		printerr("DAMAGE_DEATHS_FAILED: timed out")
		quit(1))
	sandbox = load("res://scenes/development_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await process_frame
	sandbox.set_physics_process(false)
	var unit := spawn()
	unit.take_damage(1, DamageContext.create(DamageContext.ELECTRIC, &"earlier_hit"))
	require(unit.get_death_context() == null, "Nonfatal hit retains no fatal context")
	var context := DamageContext.create(DamageContext.FIRE, &"fatal_source")
	unit.take_damage(unit.health, context)
	context.damage_type = DamageContext.ICE
	var snapshot := unit.get_death_context()
	require(snapshot.damage_type == DamageContext.FIRE and snapshot.source_id == &"fatal_source", "Fatal hit snapshots caller context")
	snapshot.source_id = &"mutated_reader"
	unit.take_damage(999, DamageContext.create(DamageContext.CRUSH))
	require(unit.get_death_context().source_id == &"fatal_source" and unit._death_clip == "weasel_burn", "Reader and repeated hit cannot overwrite death")
	var cases := [
		["pam_iceage_weasel", DamageContext.FIRE, "weasel_burn"],
		["pam_iceage_weasel", DamageContext.ELECTRIC, "weasel_shock"],
		["piano", DamageContext.EXPLOSION, "Death_Ash"],
		["feastivus_piano", DamageContext.FIRE, "Death_Ash"],
		["iceage_dodo", DamageContext.ELECTRIC, "Shock"],
		["stpatrick_dodo", DamageContext.ELECTRIC, "Shock"]]
	for item: Array in cases:
		unit = spawn(item[0])
		unit.take_damage(unit.health, DamageContext.create(item[1]))
		require(unit._death_clip == item[2] and not unit.animation.looping, "Verified source mapping " + str(item[0]))
	unit = spawn()
	unit.take_damage(unit.health, DamageContext.create(DamageContext.ELECTRIC, &"", &"ash"))
	require(unit._death_clip == "weasel_burn", "Explicit ash wins over electric")
	unit = spawn()
	unit.take_damage(unit.health, DamageContext.create(DamageContext.FIRE, &"", DamageContext.NORMAL))
	require(unit._death_clip == str(unit.definition.death_clip), "Explicit normal forces default")
	unit = spawn()
	response(unit, {"mode": "actor", "clips": ["missing_death"]})
	unit.take_damage(unit.health, DamageContext.create(DamageContext.FIRE))
	require(unit._death_clip == str(unit.definition.death_clip), "Unavailable clip falls back to source death")
	unit = spawn()
	response(unit, {"mode": "replace", "animation": "res://missing_death.tres", "clips": ["weasel_burn"]})
	unit.take_damage(unit.health, DamageContext.create(DamageContext.FIRE))
	require(unit.animation.visible and unit._death_animation == unit.animation, "Unavailable replacement preserves body and default death")
	# This asset belongs to this actor. It is not a generic ash effect.
	var replacement := spawn()
	response(replacement, {"mode": "replace", "animation": replacement.definition.animation,
		"clips": ["weasel_die", "weasel_burn", "weasel_shock"],
		"advance_commands": {"weasel_die": "PlaySample", "weasel_burn": "absent_command"}})
	replacement.take_damage(replacement.health, DamageContext.create(DamageContext.FIRE))
	var effect := replacement._death_animation
	require(effect != replacement.animation and not replacement.animation.visible and not replacement.get_node("GroundShadow").visible, "Replacement hides body and shadow")
	sandbox.advance_seconds(sandbox.STEP)
	require(replacement._death_step == 1 and effect.current_clip == "weasel_burn", "Real first-frame PlaySample advances one sequence step")
	var frame := effect.current_frame
	sandbox.set_paused(true)
	sandbox.advance_seconds(1)
	require(effect.current_frame == frame, "Pause freezes independent death player")
	sandbox.set_paused(false)
	for tick in 210:
		sandbox.combat.advance_deaths(1.0 / 60.0)
	require(replacement._death_step == 2 and effect.current_clip == "weasel_shock", "Missing advance command falls back at actual clip end")
	for tick in 150:
		sandbox.combat.advance_deaths(1.0 / 60.0)
	await process_frame
	require(not is_instance_valid(replacement) and not is_instance_valid(effect), "Sequence and independent player clean up together")
	unit = spawn()
	response(unit, {"mode": "disappear"})
	unit.take_damage(unit.health, DamageContext.create(DamageContext.FIRE))
	require(not unit.visible and unit.is_queued_for_deletion() and not sandbox.zombies.has(unit), "Disappear immediately hides and removes target")
	await process_frame
	require(not is_instance_valid(unit), "Disappear releases instance")
	sandbox.reset_level()
	await process_frame
	# Actual projectile creation and collision retain source and damage meaning.
	var cell := Vector2i(2, 0)
	require(sandbox.plant("peashooter", cell).ok, "Plant real projectile owner")
	var plant: LawnPlant = sandbox.plants[cell]
	plant.definition = plant.definition.duplicate(true)
	plant.definition.projectile.damage_type = "fire"
	unit = spawn()
	unit.health = 1
	unit.position.x = plant.position.x + 80
	sandbox.combat._shoot(plant)
	var projectile: Dictionary = sandbox.projectiles.back()
	require(projectile.damage_context.source_id == &"peashooter" and projectile.damage_context.damage_type == DamageContext.FIRE, "Projectile stores actual owner and configured type")
	sandbox.combat._advance_projectiles(0.4)
	require(not unit.alive and unit.get_death_context().source_id == &"peashooter" and unit._death_clip == "weasel_burn", "Projectile collision forwards context")
	var mower: LawnMower = sandbox.mowers[0]
	unit = spawn("tutorial")
	unit.position.x = mower.position.x + 20
	mower.active = true
	mower.advance(0.01, sandbox.zombies.duplicate())
	require(unit.get_death_context().damage_type == DamageContext.CRUSH and unit.get_death_context().source_id == &"lawn_mower", "Actual mower supplies crush context")
	var biter := spawn("tutorial")
	plant.health = 1
	biter.advance(0.01, plant)
	require(plant.get_death_context().damage_type == DamageContext.NORMAL and plant.get_death_context().source_id == &"tutorial", "Default bite supplies normal and zombie source")
	var ongoing := spawn()
	response(ongoing, {"mode": "replace", "animation": ongoing.definition.animation, "clips": ["weasel_burn"]})
	ongoing.take_damage(ongoing.health, DamageContext.create(DamageContext.FIRE))
	var ongoing_effect := ongoing._death_animation
	sandbox.reset_level()
	await process_frame
	require(not is_instance_valid(ongoing) and not is_instance_valid(ongoing_effect) and sandbox.dying_zombies.is_empty() and sandbox.dying_plants.is_empty(), "Restart clears death players and ownership")
	print("DAMAGE_DEATHS_OK: mappings, contexts, sequences, replacement lifecycle, combat and restart")
	sandbox.queue_free()
	await process_frame
	quit()
