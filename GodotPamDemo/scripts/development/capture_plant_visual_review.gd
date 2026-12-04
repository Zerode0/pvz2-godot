extends SceneTree
## Fixed-scale contact sheets of real LawnPlant / LawnZombie entities and their actual shadows.

const PLANT_TILE := Vector2i(512, 300)
const PLANT_ZOOM := 1.5
const PLANT_PER_PAGE := 24
const PLANT_FOOT_Y := 243.0

const ZOMBIE_TILE := Vector2i(512, 420)
const ZOMBIE_ZOOM := 1.0
const ZOMBIE_PER_PAGE := 20
const ZOMBIE_FOOT_Y := 365.0

const COLS := 4
var group_name := "plants"
var tile_size := PLANT_TILE
var zoom := PLANT_ZOOM
var per_page := PLANT_PER_PAGE
var foot_y := PLANT_FOOT_Y
var viewport: SubViewport
var stage: Node2D
var font: SystemFont
var output: String
var entries: Array[Dictionary] = []

class GridBackdrop extends Node2D:
	var show_zombie_guide := false
	func _draw() -> void:
		for x in range(-1, 2):
			for y in range(-3, 2):
				var rect := Rect2(-40.5 + x * 81, -99 + y * 108, 81, 108)
				draw_rect(rect, Color("7fa451") if posmod(x + y, 2) == 0 else Color("87ad59"))
				draw_rect(rect, Color("b1c67b"), false, 0.7)
		if show_zombie_guide:
			# Faint 125px line shows typical basic zombie head height for quick scale comparison.
			draw_line(Vector2(-38, -125), Vector2(38, -125), Color(1.0, 0.94, 0.55, 0.45), 1.0)
		# The cyan cross marks the unchanged production planting/ground foot point.
		z_index = 0

class FootMarker extends Node2D:
	func _draw() -> void:
		draw_line(Vector2(-4, 0), Vector2(4, 0), Color("58f4f2"), 0.7)
		draw_line(Vector2(0, -4), Vector2(0, 4), Color("58f4f2"), 0.7)

func _initialize() -> void:
	_run.call_deferred()

func _label(value: String, position: Vector2, width: float, size := 15) -> void:
	var label := Label.new()
	label.text = value
	label.position = position
	label.size.x = width
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("fff5ce"))
	label.add_theme_color_override("font_outline_color", Color("24361f"))
	label.add_theme_constant_override("outline_size", 3)
	stage.add_child(label)

func _write_index() -> void:
	var file := FileAccess.open(output.path_join("index.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"catalog": "res://data/actor_library.json", "group": group_name, "zoom": zoom,
		"cell": [81, 108], "tile_size": [tile_size.x, tile_size.y],
		"poses": ["configured default", "idle midpoint"], "per_page": per_page,
		"entries": entries,
	}, "\t"))

func _parse_args() -> Dictionary:
	var result := {"group": "plants", "output": ""}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if args[i] == "--group" and i + 1 < args.size():
			result.group = args[i + 1]
			i += 2
		elif args[i] == "--output" and i + 1 < args.size():
			result.output = args[i + 1]
			i += 2
		else:
			i += 1
	return result

func _measure_bounds(node: Node, root_node: Node2D, current: Rect2) -> Rect2:
	if node is Sprite2D and node.is_visible_in_tree() and node.texture != null:
		var rectangle: Rect2 = node.get_rect()
		var matrix: Transform2D = root_node.global_transform.affine_inverse() * node.global_transform
		for point in [rectangle.position, Vector2(rectangle.end.x, rectangle.position.y), rectangle.end, Vector2(rectangle.position.x, rectangle.end.y)]:
			var at: Vector2 = matrix * point
			current = Rect2(at, Vector2(0.001, 0.001)) if current.size == Vector2.ZERO else current.expand(at)
	for child in node.get_children():
		current = _measure_bounds(child, root_node, current)
	return current

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("ACTOR_VISUAL_CAPTURE_FAILED: rendering display required")
		quit(1)
		return
	var opts := _parse_args()
	group_name = str(opts.group)
	if group_name == "zombies":
		tile_size = ZOMBIE_TILE
		zoom = ZOMBIE_ZOOM
		per_page = ZOMBIE_PER_PAGE
		foot_y = ZOMBIE_FOOT_Y
	var default_dir := "res://../Artifacts/" + ("zombie-visual-review" if group_name == "zombies" else "plant-visual-review")
	output = ProjectSettings.globalize_path(opts.output if not str(opts.output).is_empty() else default_dir)
	var item_dir := group_name
	DirAccess.make_dir_recursive_absolute(output.path_join(item_dir))
	DirAccess.make_dir_recursive_absolute(output.path_join("pages"))
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Segoe UI"])
	viewport = SubViewport.new()
	viewport.size = tile_size
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	stage = Node2D.new()
	viewport.add_child(stage)
	var catalog := ContentCatalog.new()
	if catalog.load_actor_catalog("res://data/actor_library.json") != OK:
		quit(1)
		return
	var source_dict: Dictionary = catalog.zombies if group_name == "zombies" else catalog.plants
	var ids := source_dict.keys()
	ids.sort()
	var sheet: Image
	var rows := ceili(float(per_page) / COLS)
	for index in ids.size():
		print("ACTOR_VISUAL_CAPTURE group=%s index=%d id=%s" % [group_name, index, ids[index]])
		for child in stage.get_children():
			child.free()
		var kind: String = ids[index]
		var data: Dictionary = source_dict[kind]
		var pose_frames: Array[int] = []
		var clip_name := ""
		var measured := Rect2()
		for pose in 2:
			var holder := Node2D.new()
			holder.position = Vector2(128 + pose * 256, foot_y)
			holder.scale = Vector2.ONE * zoom
			stage.add_child(holder)
			var backdrop := GridBackdrop.new()
			backdrop.show_zombie_guide = group_name == "zombies"
			holder.add_child(backdrop)
			var unit: LawnUnit
			if group_name == "zombies":
				var zombie := LawnZombie.new()
				zombie.configure(kind, 0, data)
				unit = zombie
			else:
				var plant := LawnPlant.new()
				plant.configure(kind, Vector2i.ZERO, data)
				unit = plant
			holder.add_child(unit)
			clip_name = unit.animation.current_clip
			var clip: Dictionary = unit.animation.clips[clip_name]
			if pose == 0:
				unit.animation.seek_frame(int(clip.start))
				measured = _measure_bounds(unit.animation, unit, Rect2())
			else:
				unit.animation.seek_frame((int(clip.start) + int(clip.end)) / 2)
			pose_frames.append(unit.animation.current_frame)
			var marker := FootMarker.new()
			marker.z_index = 100
			holder.add_child(marker)
		_label("%03d  %s  %s" % [index, kind, data.get("title", "")], Vector2(7, 2), 500, 15)
		_label("default", Vector2(8, 26), 190, 13)
		_label("mid frame", Vector2(265, 26), 230, 13)
		_label("81×108 cell · %.1f× · %s · scale %.3f · %.0f×%.0f" % [zoom, clip_name, data.get("display_scale", 1.0), measured.size.x, measured.size.y], Vector2(7, tile_size.y - 25), 500, 13)
		await process_frame
		RenderingServer.force_draw(false)
		var picture := viewport.get_texture().get_image()
		var file_name := "%03d_%s.png" % [index, kind]
		picture.save_png(output.path_join(item_dir).path_join(file_name))
		var slot := index % per_page
		var page := index / per_page
		if slot == 0:
			sheet = Image.create(tile_size.x * COLS, tile_size.y * rows, false, Image.FORMAT_RGBA8)
			sheet.fill(Color("263d25"))
		var at := Vector2i((slot % COLS) * tile_size.x, (slot / COLS) * tile_size.y)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, tile_size), at)
		entries.append({
			"index": index, "id": kind, "title": data.get("title", ""),
			"clip": clip_name, "frames": pose_frames,
			"display_scale": data.get("display_scale", 1.0), "height": data.get("height", 0),
			"measured_rect": [measured.position.x, measured.position.y, measured.size.x, measured.size.y],
			"image": item_dir + "/" + file_name, "page": page,
			"page_image": "pages/page-%02d.png" % page,
			"rect": [at.x, at.y, tile_size.x, tile_size.y],
		})
		if slot == per_page - 1 or index == ids.size() - 1:
			sheet.save_png(output.path_join("pages/page-%02d.png" % page))
			_write_index()
			print("ACTOR_VISUAL_PAGE_READY group=%s page=%d through=%d" % [group_name, page, index])
	print("ACTOR_VISUAL_CAPTURE_OK group=%s count=%d" % [group_name, entries.size()])
	quit(0)
