class_name PickupSystem
extends RefCounted

var world: Node

func _init(session: Node) -> void:
	world = session

func advance_sky(seconds: float) -> void:
	world.sky_clock -= seconds
	if world.sky_clock <= 0.0:
		var sky: Dictionary = world.level_data.sky_sun
		_add_sun(Vector2(world.rng.randf_range(float(sky.left), float(sky.right)), float(sky.spawn_y)), world.rng.randf_range(float(sky.target_top), float(sky.target_bottom)))
		world.sky_clock += float(world.level_data.sky_sun_interval)

func _produce_sun(plant: LawnPlant) -> void:
	if world.phase != world.Phase.PLAYING:
		return
	world.sunflower_events += 1
	var count := maxi(1, int(plant.definition.get("sun_count", 1)))
	var value_mult := float(plant.definition.get("sun_value_mult", 1.0)) * plant.sun_value_mult
	var base_value := int(world.level_data.sun_pickup.value)
	var sun_value := maxi(15, int(round(float(base_value) * value_mult)))
	for i in count:
		var spread := (float(i) - float(count - 1) * 0.5) * 26.0
		_add_sun(plant.position + Vector2(20.0 + spread, -58.0 - float(i % 2) * 8.0), plant.position.y + 8.0, sun_value)
	if plant.mint_buff_remaining > 0.0:
		_add_sun(plant.position + Vector2(-16, -50), plant.position.y + 10, sun_value)

func _add_sun(at: Vector2, target_y: float, value: int = -1) -> void:
	var picture := Sprite2D.new()
	picture.texture = preload("res://assets/Sun.png")
	var base_value := int(world.level_data.sun_pickup.value)
	var actual := base_value if value <= 0 else value
	var scale_mult := clampf(sqrt(float(actual) / maxf(1.0, float(base_value))), 0.72, 1.35)
	picture.scale = Vector2.ONE * 0.4 * scale_mult
	picture.position = at
	world.pickup_root.add_child(picture)
	world.suns.append({"view": picture, "target": target_y, "life": float(world.level_data.sun_pickup.lifetime), "value": actual})

func collect_sun_at(at: Vector2) -> bool:
	if world.phase != world.Phase.PLAYING or world.paused:
		return false
	for index in range(world.suns.size() - 1, -1, -1):
		if at.distance_to(world.suns[index].view.position) < float(world.level_data.sun_pickup.collect_radius):
			world.sun += int(world.suns[index].get("value", int(world.level_data.sun_pickup.value)))
			world.suns[index].view.queue_free()
			world.suns.remove_at(index)
			return true
	return false

func _advance_suns(seconds: float) -> void:
	for index in range(world.suns.size() - 1, -1, -1):
		var pickup: Dictionary = world.suns[index]
		pickup.life = float(pickup.life) - seconds
		pickup.view.position.y = move_toward(float(pickup.view.position.y), float(pickup.target), float(world.level_data.sun_pickup.fall_speed) * seconds)
		pickup.view.modulate.a = minf(1.0, float(pickup.life))
		if float(pickup.life) <= 0.0:
			pickup.view.queue_free()
			world.suns.remove_at(index)
