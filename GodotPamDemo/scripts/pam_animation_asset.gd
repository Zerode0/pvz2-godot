class_name PamAnimationAsset
extends Resource
## Shared immutable animation data; playback state stays on each PamPlayer.

@export_file("*.json") var pam_path: String
@export_file("*.json") var compiled_path: String
@export_dir var texture_directory: String
@export var default_clip: String = "idle"
@export var origin: Vector2 = Vector2.ZERO
@export var explode_origin: Vector2 = Vector2.ZERO
@export var hidden_sprite_prefixes: PackedStringArray = []
@export var hidden_sprite_names: PackedStringArray = []

var pam: Dictionary = {}
var compiled: Dictionary = {}
var clips: Dictionary = {}
var textures: Array[Texture2D] = []
var speed_curves: Dictionary = {}
var loaded: bool = false

func prepare() -> Error:
	if loaded:
		return OK
	var raw = JSON.parse_string(FileAccess.get_file_as_string(pam_path))
	var timeline = JSON.parse_string(FileAccess.get_file_as_string(compiled_path))
	if not raw is Dictionary or not timeline is Dictionary:
		push_error("Invalid animation JSON: " + pam_path)
		return ERR_PARSE_ERROR
	if raw.get("main_sprite") == null or timeline.get("main") == null:
		push_error("Animation requires a main sprite: " + pam_path)
		return ERR_INVALID_DATA
	var loaded_textures: Array[Texture2D] = []
	for image: Dictionary in raw.image:
		var filename: String = str(image.name).split("|")[0].replace("\\", "/").get_file()
		var texture := load(texture_directory.path_join(filename + ".png")) as Texture2D
		if texture == null:
			return ERR_FILE_NOT_FOUND
		loaded_textures.append(texture)
	var sections: Dictionary = {}
	var previous := ""
	var frames: Array = raw.main_sprite.frame
	for index in frames.size():
		var frame: Dictionary = frames[index]
		if frame.has("label"):
			if not previous.is_empty():
				sections[previous].end = index - 1
			previous = str(frame.label)
			sections[previous] = {"start": index, "end": frames.size() - 1}
		if frame.get("stop", false) and not previous.is_empty():
			sections[previous].end = index
	if not sections.has(default_clip):
		push_error("Missing default clip %s in %s" % [default_clip, pam_path])
		return ERR_INVALID_DATA
	pam = raw
	compiled = timeline
	clips = sections
	textures = loaded_textures
	loaded = true
	return OK

func is_hidden(sprite_name: String) -> bool:
	if sprite_name in hidden_sprite_names:
		return true
	for prefix in hidden_sprite_prefixes:
		if sprite_name.begins_with(prefix):
			return true
	return false

## Extracts a normalized per-frame horizontal speed curve from PAM ground_swatch motion.
func get_speed_curve(clip_name: String) -> PackedFloat32Array:
	if speed_curves.has(clip_name):
		return speed_curves[clip_name]
	var empty := PackedFloat32Array()
	if not loaded or not clips.has(clip_name):
		speed_curves[clip_name] = empty
		return empty
	var sprites: Array = pam.get("sprite", [])
	var swatch_index := -1
	for candidate_name in ["ground_swatch", "ground_swatch_plane"]:
		for i in sprites.size():
			if str(sprites[i].get("name", "")) == candidate_name:
				swatch_index = i
				break
		if swatch_index >= 0:
			break
	if swatch_index < 0:
		speed_curves[clip_name] = empty
		return empty
	var clip: Dictionary = clips[clip_name]
	var start_f := int(clip.start)
	var end_f := int(clip.end)
	var count := end_f - start_f + 1
	var main_frames: Array = compiled.get("main", [])
	if count < 2 or end_f >= main_frames.size():
		speed_curves[clip_name] = empty
		return empty
	var xs: Array[float] = []
	for f in range(start_f, end_f + 1):
		var found := false
		for layer: Dictionary in main_frames[f]:
			if bool(layer.get("is_sprite", false)) and int(layer.get("resource", -1)) == swatch_index:
				var tr: Array = layer.get("transform", [])
				if tr.size() >= 2:
					xs.append(float(tr[tr.size() - 2]))
					found = true
					break
		if not found:
			speed_curves[clip_name] = empty
			return empty
	var deltas := PackedFloat32Array()
	deltas.resize(count)
	var total := 0.0
	var min_d := INF
	var max_d := -INF
	for i in count - 1:
		var d := maxf(0.0, xs[i + 1] - xs[i])
		deltas[i] = d
		total += d
		min_d = minf(min_d, d)
		max_d = maxf(max_d, d)
	deltas[count - 1] = deltas[count - 2]
	total += deltas[count - 1]
	if total <= 1.0 or (max_d - min_d) <= 0.05:
		speed_curves[clip_name] = empty
		return empty
	var mean := total / float(count)
	for i in count:
		deltas[i] /= mean
	speed_curves[clip_name] = deltas
	return deltas
