extends SceneTree
## Exercises the real catalog palette, input, placement and shared combat.

var sandbox: DevelopmentSandbox

func _initialize() -> void:
	_run.call_deferred()

func _require(condition: bool, message: String) -> void:
	if not condition:
		printerr("SANDBOX_FAILED: ", message)
		quit(1)
		assert(condition, message)

func click_at(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame
	await process_frame

func click_control(control: Control) -> void:
	await process_frame
	await process_frame
	await click_at(control.get_global_transform_with_canvas() * (control.size * 0.5))

func click_cell(cell: Vector2i, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var at := (Vector2(cell) + Vector2(0.5, 0.5)) * sandbox.grid.cell_size
	await click_at(sandbox.grid.get_global_transform_with_canvas() * at, button)

func save_screenshot(file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var output := ProjectSettings.globalize_path("res://../Artifacts/development-sandbox")
	DirAccess.make_dir_recursive_absolute(output)
	root.get_texture().get_image().save_png(output.path_join(file_name))

func _run() -> void:
	var watchdog := Timer.new()
	watchdog.wait_time = 90
	watchdog.one_shot = true
	root.add_child(watchdog)
	watchdog.timeout.connect(func(): printerr("SANDBOX_FAILED: timeout"); quit(1))
	watchdog.start()
	sandbox = load("res://scenes/development_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await process_frame
	await process_frame
	sandbox.set_physics_process(false)
	_require(sandbox.phase == LevelSession.Phase.PLAYING and sandbox.plants.is_empty() and sandbox.zombies.is_empty(), "Empty live session")
	sandbox.advance_seconds(2.0)
	_require(sandbox.phase == LevelSession.Phase.PLAYING, "Empty sandbox stays active")
	_require(sandbox.filtered_ids.size() == sandbox.plant_data.size(), "All catalog plants available")
	_require(sandbox.cards.size() == mini(DevelopmentSandbox.PAGE_SIZE, sandbox.plant_data.size()), "Only one page of cards instantiated")
	var first_ids := sandbox.cards.keys()
	if sandbox.plant_data.size() > DevelopmentSandbox.PAGE_SIZE:
		await click_control(sandbox.next_button)
		_require(sandbox.page_index == 1 and sandbox.cards.keys() != first_ids, "Actual next-page click")
	sandbox.search.text = "无此角色__"
	sandbox.search.text_changed.emit(sandbox.search.text)
	_require(sandbox.cards.is_empty() and sandbox.empty_label.visible, "Search empty state")
	sandbox.search.text = "peashooter"
	sandbox.search.text_changed.emit(sandbox.search.text)
	_require(sandbox.cards.has("peashooter"), "English name search")
	await click_control(sandbox.cards.peashooter)
	_require(sandbox.selected_actor == "peashooter" and sandbox.selected_group == "plants", "Actual plant card click")
	_require(is_instance_valid(sandbox.preview_player) and sandbox.clip_picker.item_count == sandbox.preview_player.clips.size(), "Preview exposes every available action")
	var old_preview := sandbox.preview_player
	sandbox.unlimited_sun = false
	sandbox.no_cooldown = false
	var before := sandbox.sun
	await click_cell(Vector2i(2, 2))
	_require(sandbox.plants.has(Vector2i(2, 2)), "Real input plants at requested cell")
	_require(sandbox.sun == before - int(sandbox.plant_data.peashooter.cost), "Real cost")
	_require(not sandbox.place_selected(Vector2i(3, 2)), "Real cooldown")
	sandbox.no_cooldown = true
	sandbox.unlimited_sun = true
	_require(sandbox.place_selected(Vector2i(3, 2)), "Development planting options")
	_require(not sandbox.place_selected(Vector2i(3, 2)), "Occupied cells still enforced")
	sandbox.search.text = ""
	sandbox.search.text_changed.emit("")
	await click_control(sandbox.zombie_tab)
	_require(sandbox.active_group == "zombies" and sandbox.filtered_ids.size() == sandbox.zombie_data.size(), "All zombies use a separate card category")
	sandbox.search.text = "snowpea_test"
	sandbox.search.text_changed.emit(sandbox.search.text)
	await click_control(sandbox.cards.snowpea_test)
	_require(sandbox.selected_actor == "snowpea_test" and not is_instance_valid(old_preview), "Selecting zombie releases previous animation preview")
	await click_cell(Vector2i(7, 2))
	_require(sandbox.zombies.size() == 1 and sandbox.zombies[0].position == sandbox.grid.foot(Vector2i(7, 2)), "Zombie card places at the clicked column and row")
	await save_screenshot("sandbox-zombie.png")
	_require(not sandbox.spawn_test_zombie("missing", 2) and not sandbox.spawn_test_zombie("snowpea_test", 99), "Invalid spawn rejected")
	_require(sandbox.spawn_test_zombie_at("snowpea_test", Vector2i(99, 2)) == null, "Invalid column rejected")
	await click_cell(Vector2i(7, 2), MOUSE_BUTTON_RIGHT)
	_require(sandbox.selected_actor.is_empty() and not sandbox.shovel, "Right click cancels card placement")
	_require(not sandbox.place_selected(Vector2i(8, 2)), "Cancelled selection does not place")
	sandbox.advance_seconds(5.0)
	_require(sandbox.shots_fired > 0, "Real animation events and combat")
	sandbox.toggle_pause()
	var elapsed := sandbox.elapsed
	sandbox.advance_seconds(1.0)
	_require(sandbox.elapsed == elapsed and not sandbox.spawn_test_zombie("snowpea_test", 2), "Pause")
	sandbox.reset_level()
	await process_frame
	_require(sandbox.plants.is_empty() and sandbox.zombies.is_empty() and sandbox.projectiles.is_empty(), "Clear and restart")
	_require(sandbox.phase == LevelSession.Phase.PLAYING and sandbox.unlimited_sun and sandbox.no_cooldown, "Restart stays playable and keeps options")
	_require(sandbox.selected_actor == sandbox.selected and sandbox.selected_group == "plants" and sandbox.active_group == "plants" and not sandbox.selected_actor.is_empty(), "Restart restores matching placement and palette selections")
	_require(sandbox.selected_label.text == str(sandbox.plant_data[sandbox.selected].title), "Restart restores the selected actor details")
	var display_plant := ""
	for kind: String in sandbox.plant_data:
		if sandbox.plant_data[kind].get("animation_test", false):
			display_plant = kind
			break
	if not display_plant.is_empty():
		_require(sandbox.select_actor("plants", display_plant), "Library plant selection")
		_require(sandbox.place_selected(Vector2i(3, 2)), "Library plant uses actual entity placement")
		_require(sandbox.plants[Vector2i(3, 2)].animation.visible_parts > 0, "Library plant renders real component parts")
		for index in sandbox.clip_picker.item_count:
			var clip := str(sandbox.clip_picker.get_item_metadata(index))
			sandbox.clip_picker.item_selected.emit(index)
			_require(sandbox.preview_player.current_clip == clip, "Action selection plays " + clip)
			sandbox.preview_player.advance_seconds(0.1)
			break
		var frame := sandbox.preview_player.current_frame
		sandbox.preview_paused = true
		sandbox._physics_process(0.2)
		_require(sandbox.preview_player.current_frame == frame, "Preview pause freezes independent player")
		sandbox.preview_paused = false
	sandbox.search.text = ""
	sandbox.set_filter("", "plants")
	sandbox.hud.refresh(sandbox)
	await process_frame
	_require(sandbox.card_grid.get_global_rect().end.x < sandbox.grid.position.x, "Card palette stays outside the lawn")
	_require(sandbox.preview_host.get_global_rect().position.x > sandbox.grid.position.x + sandbox.grid.columns * sandbox.grid.cell_size.x, "Preview stays outside the lawn")
	for column in [sandbox.search.get_parent(), sandbox.selected_label.get_parent()]:
		var panel: PanelContainer = column.get_parent().get_parent()
		_require(panel.size.y <= 610.0 and panel.get_global_rect().end.y < 850.0, "Sidebar fits above the footer")
	_require(sandbox.status.get_global_rect().end.y <= 808.0, "Catalog status stays inside the panel's paper edge")
	await save_screenshot("sandbox.png")
	# Show actual catalog placement, including shared bodies with two armor variants.
	sandbox.reset_level()
	sandbox.set_physics_process(false)
	var examples := {
		"library_sunflower": Vector2i(0, 0), "library_peashooter": Vector2i(2, 0),
		"library_wallnut": Vector2i(4, 0), "bonkchoy": Vector2i(1, 2),
		"snapdragon": Vector2i(3, 2), "cabbagepult": Vector2i(0, 4),
		"potatomine": Vector2i(2, 4),
	}
	for kind: String in examples:
		_require(sandbox.select_actor("plants", kind) and sandbox.place_selected(examples[kind]), "Representative catalog plant placement: " + kind)
	for row in 3:
		var kind: String = ["tutorial", "tutorial_armor1", "tutorial_armor2"][row]
		_require(sandbox.select_actor("zombies", kind) and sandbox.place_selected(Vector2i(7, row * 2)), "Shared-body zombie placement: " + kind)
	sandbox.set_filter("", "zombies")
	sandbox.select_actor("zombies", "tutorial_armor2")
	sandbox.hud.refresh(sandbox)
	await process_frame
	await process_frame
	await save_screenshot("sandbox-library.png")
	sandbox.queue_free()
	await process_frame
	print("DEVELOPMENT_SANDBOX_OK")
	quit(0)
