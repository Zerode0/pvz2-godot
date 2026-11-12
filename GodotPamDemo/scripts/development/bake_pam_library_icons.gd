extends SceneTree
## Uses the production PAM renderer, including hidden costume layers and affine transforms.
## Run with a rendering backend after importing the prepared PNG parts.

func _initialize() -> void:
	_run.call_deferred()

func _bounds(node: Node, player: PamPlayer, current: Rect2) -> Rect2:
	if node is Sprite2D and node.is_visible_in_tree():
		var rectangle: Rect2 = node.get_rect()
		var matrix: Transform2D = player.global_transform.affine_inverse() * node.global_transform
		for point in [rectangle.position, Vector2(rectangle.end.x, rectangle.position.y), rectangle.end, Vector2(rectangle.position.x, rectangle.end.y)]:
			var at: Vector2 = matrix * point
			current = Rect2(at, Vector2(0.001, 0.001)) if current.size == Vector2.ZERO else current.expand(at)
	for child in node.get_children():
		current = _bounds(child, player, current)
	return current

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("PAM icon generation requires a rendering backend")
		quit(1)
		return
	var path := "res://data/pam_library.json"
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var output := ProjectSettings.globalize_path("res://assets/pam_library/icons")
	DirAccess.make_dir_recursive_absolute(output)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(256, 256)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var checked := 0
	for source: Dictionary in catalog.sources:
		var asset := load(str(source.animation)) as PamAnimationAsset
		var player := PamPlayer.new()
		viewport.add_child(player)
		if asset == null or player.load_animation(asset) != OK:
			printerr("PAM_LIBRARY_FAILED: ", source.id)
			quit(1)
			return
		player.set_process(false)
		var rectangle := _bounds(player, player, Rect2())
		if player.visible_parts == 0 or rectangle.size.x <= 0 or rectangle.size.y <= 0:
			printerr("PAM_LIBRARY_FAILED: empty default pose for ", source.id)
			quit(1)
			return
		if not bool(source.existing):
			asset.origin = Vector2(rectangle.get_center().x, rectangle.end.y)
			asset.explode_origin = rectangle.get_center()
			ResourceSaver.save(asset, str(source.animation))
			var definition: Dictionary = catalog[str(source.group)][str(source.id)]
			var target_height := 120.0 if source.group == "zombies" else 85.0
			if source.id == "pam_iceage_weasel":
				target_height = 32.0
			definition.display_scale = target_height / rectangle.size.y
			definition.height = target_height
			definition.preview_bounds = [rectangle.position.x, rectangle.position.y, rectangle.size.x, rectangle.size.y]
			definition.clips = player.clips.keys()
		var zoom := minf(232.0 / rectangle.size.x, 232.0 / rectangle.size.y)
		player.scale = Vector2.ONE * zoom
		player.position = Vector2(128, 128) - rectangle.get_center() * zoom
		await process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image.is_empty() or image.get_used_rect().size == Vector2i.ZERO:
			printerr("PAM_LIBRARY_FAILED: empty render for ", source.id)
			quit(1)
			return
		image.save_png(output.path_join(str(source.id) + ".png"))
		for clip: String in player.clips:
			player.play_clip(clip, false)
			player.advance_seconds(1.0 / player.fps)
		checked += 1
		print("PAM_LIBRARY_ACTOR ", source.id, " parts=", player.visible_parts, " clips=", player.clips.size())
		player.free()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(catalog, "  ") + "\n")
	file.close()
	print("PAM_LIBRARY_OK ", checked)
	quit(0)
