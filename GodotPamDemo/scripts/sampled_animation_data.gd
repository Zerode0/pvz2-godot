class_name SampledAnimationData
extends RefCounted
## Project-owned display lists evaluated offline by the official DragonBones core.
## Weak caches share data while players use it, and release it when previews close.

static var _cache: Dictionary = {}
var data: Dictionary = {}
var textures: Array[Texture2D] = []

static func acquire(path: String, expected_format: String) -> SampledAnimationData:
	if _cache.has(path):
		var existing = (_cache[path] as WeakRef).get_ref()
		if existing != null:
			return existing as SampledAnimationData
	var json := JSON.new()
	if not FileAccess.file_exists(path):
		push_error("Cannot read sampled animation: " + path)
		return null
	var source: String
	if path.ends_with(".gz"):
		source = FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	else:
		source = FileAccess.get_file_as_string(path)
	if json.parse(source) != OK:
		push_error("Cannot read sampled animation: " + path)
		return null
	if not json.data is Dictionary or str(json.data.get("format", "")) != expected_format:
		push_error("Invalid sampled animation format: " + path)
		return null
	var result := SampledAnimationData.new()
	result.data = json.data
	for texture_path in result.data.get("textures", []):
		var texture := load(str(texture_path)) as Texture2D
		if texture == null:
			return null
		result.textures.append(texture)
	_cache[path] = weakref(result)
	return result
