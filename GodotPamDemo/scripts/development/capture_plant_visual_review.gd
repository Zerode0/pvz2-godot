extends SceneTree
## Fixed-scale contact sheets of real LawnPlant entities and their actual shadows.

const TILE := Vector2i(512, 300)
const ZOOM := 1.5
const PER_PAGE := 24
const COLS := 4
var viewport: SubViewport
var stage: Node2D
var font: SystemFont
var output: String
var entries: Array[Dictionary] = []

class GridBackdrop extends Node2D:
	func _draw() -> void:
		for x in range(-1, 2):
			for y in range(-1, 2):
				var rect := Rect2(-40.5 + x * 81, -99 + y * 108, 81, 108)
				draw_rect(rect, Color("7fa451") if posmod(x + y, 2) == 0 else Color("87ad59"))
				draw_rect(rect, Color("b1c67b"), false, 0.7)
		# The cyan cross marks the unchanged production planting foot point.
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
		"catalog": "res://data/actor_library.json", "zoom": ZOOM,
		"cell": [81, 108], "tile_size": [TILE.x, TILE.y],
		"poses": ["configured default", "idle midpoint"], "per_page": PER_PAGE,
		"entries": entries,
	}, "\t"))

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("PLANT_VISUAL_CAPTURE_FAILED: rendering display required")
		quit(1)
		return
	output = ProjectSettings.globalize_path("res://../Artifacts/plant-visual-review")
	DirAccess.make_dir_recursive_absolute(output.path_join("plants"))
	DirAccess.make_dir_recursive_absolute(output.path_join("pages"))
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Segoe UI"])
	viewport = SubViewport.new()
	viewport.size = TILE
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	stage = Node2D.new()
	viewport.add_child(stage)
	var catalog := ContentCatalog.new()
	if catalog.load_actor_catalog("res://data/actor_library.json") != OK:
		quit(1)
		return
	var ids := catalog.plants.keys()
	ids.sort()
	var sheet: Image
	for index in ids.size():
		print("PLANT_VISUAL_CAPTURE index=%d id=%s" % [index, ids[index]])
		for child in stage.get_children():
			child.free()
		var kind: String = ids[index]
		var data: Dictionary = catalog.plants[kind]
		var pose_frames: Array[int] = []
		var clip_name := ""
		for pose in 2:
			var holder := Node2D.new()
			holder.position = Vector2(128 + pose * 256, 243)
			holder.scale = Vector2.ONE * ZOOM
			stage.add_child(holder)
			holder.add_child(GridBackdrop.new())
			var plant := LawnPlant.new()
			plant.configure(kind, Vector2i.ZERO, data)
			holder.add_child(plant)
			clip_name = plant.animation.current_clip
			if pose == 1:
				var clip: Dictionary = plant.animation.clips[clip_name]
				plant.animation.seek_frame((int(clip.start) + int(clip.end)) / 2)
			pose_frames.append(plant.animation.current_frame)
			var marker := FootMarker.new()
			marker.z_index = 100
			holder.add_child(marker)
		_label("%03d  %s  %s" % [index, kind, data.get("title", "")], Vector2(7, 2), 500, 15)
		_label("default", Vector2(8, 26), 190, 13)
		_label("idle middle", Vector2(265, 26), 230, 13)
		_label("81×108 cell · 1.5× · %s · scale %.3f" % [clip_name, data.get("display_scale", 1.0)], Vector2(7, 275), 500, 13)
		await process_frame
		RenderingServer.force_draw(false)
		var picture := viewport.get_texture().get_image()
		var file_name := "%03d_%s.png" % [index, kind]
		picture.save_png(output.path_join("plants").path_join(file_name))
		var slot := index % PER_PAGE
		var page := index / PER_PAGE
		if slot == 0:
			sheet = Image.create(TILE.x * COLS, TILE.y * 6, false, Image.FORMAT_RGBA8)
			sheet.fill(Color("263d25"))
		var at := Vector2i((slot % COLS) * TILE.x, (slot / COLS) * TILE.y)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), at)
		entries.append({
			"index": index, "id": kind, "title": data.get("title", ""),
			"clip": clip_name, "frames": pose_frames,
			"display_scale": data.get("display_scale", 1.0), "height": data.get("height", 0),
			"image": "plants/" + file_name, "page": page,
			"page_image": "pages/page-%02d.png" % page,
			"rect": [at.x, at.y, TILE.x, TILE.y],
		})
		if slot == PER_PAGE - 1 or index == ids.size() - 1:
			sheet.save_png(output.path_join("pages/page-%02d.png" % page))
			_write_index()
			print("PLANT_VISUAL_PAGE_READY page=%d through=%d" % [page, index])
	print("PLANT_VISUAL_CAPTURE_OK plants=%d" % entries.size())
	quit(0)
