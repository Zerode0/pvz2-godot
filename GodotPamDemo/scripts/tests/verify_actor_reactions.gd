extends SceneTree
## Actual sandbox, catalogs and combat ownership; no standalone actor demo.

var sandbox: DevelopmentSandbox

func _initialize() -> void:
	_run.call_deferred()

func require(condition: bool, message: String) -> void:
	if not condition:
		printerr("ACTOR_REACTIONS_FAILED: ", message)
		quit(1)
		assert(condition, message)

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var output := ProjectSettings.globalize_path("res://../Artifacts/actor-reactions")
	DirAccess.make_dir_recursive_absolute(output)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))

func _run() -> void:
	sandbox = load("res://scenes/development_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await process_frame
	sandbox.set_physics_process(false)
	var mapping: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/actor_reactions.json"))
	for group: String in ["plants", "zombies"]:
		var definitions: Dictionary = sandbox.plant_data if group == "plants" else sandbox.zombie_data
		require(definitions.size() == mapping[group].size(), "Catalog coverage " + group)
		for id: String in definitions:
			if definitions[id].get("death_clip", "") != mapping[group][id].death_clip:
				require(false, "Applied mapping " + id)
				return
	# Two component types, real source Hit, fallback flash and source state death.
	for id: String in ["tutorial_armor2", "sky_arbiterx", "sky_airraid_arbiterx", "future_protector_shield", "zombossmech_modern1", "pam_iceage_weasel", "snowpea_test"]:
		var zombie := sandbox.spawn_zombie(id, 0)
		zombie.position.x = 900
		var original := zombie.animation.current_clip
		zombie.take_damage(1)
		var hit := str(zombie.definition.get("hit_clip", ""))
		if hit.is_empty():
			require(zombie.animation.current_clip == original, "Flash preserves animation " + id)
		else:
			require(zombie.animation.current_clip == hit and not zombie.animation.looping, "Source Hit " + id)
			await capture(id + "-hit")
			sandbox.advance_seconds(1.0)
			require(zombie._hit_clip.is_empty() and zombie.animation.current_clip != hit, "Hit resumes locomotion " + id)
		require(zombie.animation._hit_material != null, "Instance flash " + id)
		var defeated := sandbox.defeated
		zombie.take_damage(zombie.health)
		zombie.take_damage(999)
		require(sandbox.defeated == defeated + 1, "Death notification once " + id)
		require(not zombie.alive and not sandbox.zombies.has(zombie) and sandbox.dying_zombies.has(zombie), "Immediate target removal " + id)
		require(zombie.animation.current_clip == str(zombie.definition.death_clip) and not zombie.animation.looping, "Original source death " + id)
		var frame := zombie.animation.current_frame
		sandbox.set_paused(true)
		sandbox.advance_seconds(1)
		require(zombie.animation.current_frame == frame, "Paused corpse " + id)
		sandbox.set_paused(false)
		sandbox.set_speed(2)
		sandbox._physics_process(0.1)
		require(zombie.animation.current_frame >= frame + 5, "Scene speed advances corpse " + id)
		sandbox.set_speed(1)
		sandbox.advance_seconds(6)
		await process_frame
		require(not is_instance_valid(zombie), "Death cleanup " + id)
	# Death releases the grid before the source animation has ended.
	var cell := Vector2i(2, 2)
	require(sandbox.plant("library_wallnut", cell).ok, "Plant source Wall-nut")
	var plant: LawnPlant = sandbox.plants[cell]
	plant.take_damage(plant.health)
	require(not sandbox.plants.has(cell) and sandbox.dying_plants.has(plant) and plant.animation.current_clip == "Death1", "Plant state death frees occupancy")
	sandbox.advance_seconds(0.4)
	await capture("wallnut-death")
	require(sandbox.plant("library_peashooter", cell).ok, "Replant during corpse")
	var replacement: LawnPlant = sandbox.plants[cell]
	plant.take_damage(999)
	require(sandbox.plants[cell] == replacement, "Repeated damage cannot remove replacement")
	sandbox.advance_seconds(2)
	await process_frame
	require(not is_instance_valid(plant) and sandbox.dying_plants.is_empty(), "Plant corpse cleanup")
	# Actual launch/production events must survive damage before their source frame.
	sandbox.reset_level()
	await process_frame
	for id: String in ["peashooter", "sunflower"]:
		require(sandbox.plant(id, cell).ok, "Plant action owner " + id)
		var actor: LawnPlant = sandbox.plants[cell]
		actor.definition = actor.definition.duplicate(true)
		# Exercises a future configured reaction against the existing event owner.
		actor.definition.hit_clip = actor.definition.idle_clip
		actor.timer = 0
		actor.advance(0.01, true)
		require(actor.action_pending, "Action pending " + id)
		var action := actor.animation.current_clip
		var before := sandbox.shots_fired if id == "peashooter" else sandbox.sunflower_events
		actor.take_damage(1)
		require(actor.animation.current_clip == action and actor.action_pending, "Damage preserves pending action " + id)
		for tick in 180:
			actor.advance(1.0 / 60.0, true)
			if not actor.action_pending:
				break
		var after := sandbox.shots_fired if id == "peashooter" else sandbox.sunflower_events
		require(after == before + 1, "Exactly one gameplay source event " + id)
		actor.take_damage(actor.health)
		require(actor.animation._hit_material != null and sandbox.dying_plants.has(actor), "Fallback uses flash and fade " + id)
		sandbox.advance_seconds(0.1)
		require(actor.modulate.a < 1.0, "Fallback corpse fades " + id)
		sandbox.advance_seconds(0.3)
		await process_frame
		require(not is_instance_valid(actor), "Fallback releases " + id)
	# Reset clears both corpse types while their real clips are still running.
	sandbox.plant("library_peashooter", cell)
	var ongoing_plant: LawnPlant = sandbox.plants[cell]
	ongoing_plant.take_damage(ongoing_plant.health)
	var ongoing_zombie := sandbox.spawn_zombie("tutorial", 0)
	ongoing_zombie.take_damage(ongoing_zombie.health)
	sandbox.reset_level()
	await process_frame
	require(not is_instance_valid(ongoing_plant) and not is_instance_valid(ongoing_zombie) and sandbox.dying_plants.is_empty() and sandbox.dying_zombies.is_empty(), "Reset clears both corpse types")
	print("ACTOR_REACTIONS_OK: ", JSON.stringify(mapping.statistics))
	sandbox.queue_free()
	await process_frame
	quit()
