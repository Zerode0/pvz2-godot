class_name SampledActorPlayer
extends PamPlayer
## Renders compiled display lists; never parses or evaluates DragonBones at runtime.

var _actor: SampledAnimationData
var _rigs: Array[SampledAnimationData] = []
var _components: Array = []
var _event_frames: Dictionary = {}
var _arm_all_hand_keys: Array[String] = []
var _speed_curves: Dictionary = {}

func load_actor(path: String) -> Error:
	_actor = SampledAnimationData.acquire(path, "sampled_actor_v1")
	if _actor == null:
		return ERR_INVALID_DATA
	_components = _actor.data.get("components", [])
	if _components.is_empty():
		return ERR_INVALID_DATA
	fps = 30.0
	var names: Dictionary = {}
	for component: Dictionary in _components:
		var rig := SampledAnimationData.acquire(str(component.rig), "sampled_rig_v1")
		if rig == null or rig.data.get("clips", {}).is_empty():
			return ERR_INVALID_DATA
		_rigs.append(rig)
		fps = maxf(fps, float(rig.data.fps) * maxf(1.0, float(component.get("time_scale", 1.0))))
		if bool(component.get("visible", true)):
			for clip_name: String in rig.data.clips:
				names[clip_name] = true
	animation_asset = PamAnimationAsset.new()
	animation_asset.default_clip = str(_actor.data.default_clip)
	var origin: Array = _actor.data.get("origin", [0, 0])
	animation_asset.origin = Vector2(float(origin[0]), float(origin[1]))
	var offset := 0
	var primary := int(_actor.data.get("primary_component", 0))
	for clip_name: String in names:
		var duration := 0.0
		for index in _rigs.size():
			var rig := _rigs[index]
			if not bool(_components[index].get("visible", true)) or not rig.data.clips.has(clip_name):
				continue
			var actual := _component_clip(index, clip_name)
			var frames: Array = rig.data.clips[actual].frames
			var time_scale := maxf(0.001, absf(float(_components[index].get("time_scale", 1.0))))
			duration = maxf(duration, frames.size() / float(rig.data.fps) / time_scale)
			if index == primary:
				break
		var count := maxi(1, int(ceil(duration * fps)))
		clips[clip_name] = {"start": offset, "end": offset + count - 1}
		offset += count
	animation_asset.clips = clips
	if not clips.has(animation_asset.default_clip):
		return ERR_INVALID_DATA
	_additive = CanvasItemMaterial.new()
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	play_clip(animation_asset.default_clip)
	return OK

func _component_clip(index: int, requested: String) -> String:
	var available: Dictionary = _rigs[index].data.clips
	if available.has(requested):
		return requested
	for candidate: String in available:
		if candidate.to_lower() == requested.to_lower():
			return candidate
	var fallback := str(_components[index].get("default_clip", ""))
	return fallback if available.has(fallback) else str(available.keys()[0])

func _component_frame(index: int) -> int:
	var rig := _rigs[index]
	var clip_name := _component_clip(index, current_clip)
	var count: int = rig.data.clips[clip_name].frames.size()
	var seconds := (current_frame - int(clips[current_clip].start)) / fps
	var time_scale := absf(float(_components[index].get("time_scale", 1.0)))
	var frame := int(floor(seconds * float(rig.data.fps) * time_scale + 0.00001))
	return posmod(frame, count) if looping else mini(frame, count - 1)

func _component_transform(index: int) -> Transform2D:
	var component: Dictionary = _components[index]
	var local_transform := to_transform(component.transform)
	if component.has("attach"):
		var attachment: Dictionary = component.attach
		var parent_index := int(attachment.component)
		var clip: Dictionary = _rigs[parent_index].data.clips[_component_clip(parent_index, current_clip)]
		var bone_frames: Array = clip.bones[str(attachment.bone)]
		return _component_transform(parent_index) * to_transform(bone_frames[_component_frame(parent_index)]) * local_transform
	return local_transform

func play_clip(label: String, loop: bool = true) -> void:
	_event_frames.clear()
	super.play_clip(label, loop)

func seek_frame(frame: int) -> void:
	for label: String in clips:
		var clip: Dictionary = clips[label]
		if frame >= int(clip.start) and frame <= int(clip.end):
			current_clip = label
			current_frame = frame
			_time = 0.0
			_event_frames.clear()
			_apply_frame()
			return

func has_breakable_arm() -> bool:
	for index in _rigs.size():
		if not bool(_components[index].get("visible", true)):
			continue
		for slot_name in _rigs[index].data.get("slots", []):
			if str(slot_name).contains("_HAND"):
				return true
	return false

func create_arm_drop_visual() -> Node2D:
	var keys := _arm_drop_keys if not _arm_drop_keys.is_empty() else _arm_all_hand_keys
	return _build_arm_drop_visual(keys)

func get_speed_curve(clip_name: String) -> PackedFloat32Array:
	if _speed_curves.has(clip_name):
		return _speed_curves[clip_name]
	var empty := PackedFloat32Array()
	if _rigs.is_empty() or _actor == null:
		_speed_curves[clip_name] = empty
		return empty
	var primary := int(_actor.data.get("primary_component", 0))
	if primary < 0 or primary >= _rigs.size():
		_speed_curves[clip_name] = empty
		return empty
	var rig := _rigs[primary]
	var actual := _component_clip(primary, clip_name)
	var clip_data: Dictionary = rig.data.get("clips", {}).get(actual, {})
	var frames: Array = clip_data.get("frames", [])
	var slots: Array = rig.data.get("slots", [])
	if frames.size() < 4 or slots.is_empty():
		_speed_curves[clip_name] = empty
		return empty
	var foot_indices: Array[int] = []
	for fname in ["foot_there_root", "foot_here_root", "foot_there", "foot_here"]:
		var idx := slots.find(fname)
		if idx >= 0:
			foot_indices.append(idx)
	if foot_indices.is_empty():
		_speed_curves[clip_name] = empty
		return empty
	var count := frames.size()
	var deltas := PackedFloat32Array()
	deltas.resize(count)
	var total := 0.0
	var min_d := INF
	var max_d := -INF
	for i in count:
		var next_i := (i + 1) % count
		var best_dx := 0.0
		for si in foot_indices:
			var x0 := _slot_x(frames[i], si)
			var x1 := _slot_x(frames[next_i], si)
			if is_finite(x0) and is_finite(x1):
				var dx := x1 - x0
				# Ignore large wrap/lift jumps when a foot snaps back forward.
				if dx > 0.0 and dx < 12.0:
					best_dx = maxf(best_dx, dx)
		deltas[i] = best_dx
		total += best_dx
		min_d = minf(min_d, best_dx)
		max_d = maxf(max_d, best_dx)
	if total <= 1.0 or (max_d - min_d) <= 0.35:
		_speed_curves[clip_name] = empty
		return empty
	var mean := total / float(count)
	for i in count:
		deltas[i] = maxf(0.25, deltas[i] / mean)
	# Re-normalize after flooring to preserve exact cycle mean = 1.0.
	var norm_sum := 0.0
	for v in deltas:
		norm_sum += v
	var renorm := norm_sum / float(count)
	for i in count:
		deltas[i] /= renorm
	_speed_curves[clip_name] = deltas
	return deltas

func _slot_x(snapshot: Array, slot_index: int) -> float:
	for pose: Dictionary in snapshot:
		if int(pose.get("slot", -1)) == slot_index:
			var tr: Array = pose.get("transform", [])
			if tr.size() >= 2:
				return float(tr[tr.size() - 2])
	return NAN

func _apply_frame() -> void:
	for part: Sprite2D in _nodes.values():
		part.visible = false
	_arm_drop_keys.clear()
	_arm_all_hand_keys.clear()
	visible_parts = 0
	for index in _components.size():
		var component: Dictionary = _components[index]
		if not bool(component.get("visible", true)):
			continue
		var rig := _rigs[index]
		var slots: Array = rig.data.get("slots", [])
		var clip := _component_clip(index, current_clip)
		var snapshot: Array = rig.data.clips[clip].frames[_component_frame(index)]
		var parent_transform := _component_transform(index)
		for pose: Dictionary in snapshot:
			var slot_idx := int(pose.slot)
			var slot_name := str(slots[slot_idx]) if slot_idx >= 0 and slot_idx < slots.size() else ""
			if arm_visible and slot_name.contains("_ARM"):
				continue
			if not arm_visible and slot_name.contains("_HAND"):
				continue
			var key := "%d/%s" % [index, str(pose.slot)]
			var part: Sprite2D = _nodes.get(key)
			if part == null:
				part = Sprite2D.new()
				part.centered = false
				part.region_enabled = true
				part.region_filter_clip_enabled = true
				add_child(part)
				_nodes[key] = part
			part.visible = true
			part.texture = rig.textures[int(pose.texture)]
			var rect: Array = pose.region
			part.region_rect = Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
			var local_transform := to_transform(pose.transform)
			if bool(pose.get("rotated", false)):
				local_transform *= Transform2D(Vector2(0, -1), Vector2(1, 0), Vector2(0, float(rect[2])))
			part.transform = parent_transform * local_transform
			var color: Array = pose.color
			part.modulate = Color(float(color[0]), float(color[1]), float(color[2]), float(color[3]))
			if slot_name.contains("_HAND") and float(color[3]) > 0.01:
				_arm_all_hand_keys.append(key)
				if not slot_name.begins_with("arm_here_") and not slot_name.begins_with("arm_there_"):
					_arm_drop_keys.append(key)
			var additive := bool(pose.get("additive", false))
			if _hit_material != null:
				part.material = _hit_additive_material if additive else _hit_material
			else:
				part.material = _additive if additive else null
			move_child(part, -1)
			visible_parts += 1
	frame_changed.emit(current_frame)

func _dispatch_commands() -> void:
	for index in _components.size():
		if not bool(_components[index].get("visible", true)):
			continue
		var clip_name := _component_clip(index, current_clip)
		var frame := _component_frame(index)
		var key := "%s/%d" % [clip_name, frame]
		if str(_event_frames.get(index, "")) == key:
			continue
		_event_frames[index] = key
		var events: Dictionary = _rigs[index].data.clips[clip_name].get("events", {})
		for event: Dictionary in events.get(str(frame), []):
			animation_command.emit(str(event.get("name", "")), str(event.get("type", "")))
