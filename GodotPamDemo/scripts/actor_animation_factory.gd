class_name ActorAnimationFactory
extends RefCounted
## Both animation formats expose the established PamPlayer playback/event interface.

static func create(definition: Dictionary) -> PamPlayer:
	var path := str(definition.get("animation", ""))
	var player: PamPlayer
	if path.get_extension() == "json":
		var sampled := SampledActorPlayer.new()
		if sampled.load_actor(path) != OK:
			sampled.free()
			return null
		player = sampled
	else:
		var asset := load(path) as PamAnimationAsset
		if asset == null:
			return null
		player = PamPlayer.new()
		if player.load_animation(asset) != OK:
			player.free()
			return null
	var zoom := float(definition.get("display_scale", 1.0))
	player.scale = Vector2.ONE * zoom
	player.position = -player.animation_asset.origin * zoom
	var offset: Array = definition.get("visual_offset", [0.0, 0.0])
	player.position += Vector2(float(offset[0]), float(offset[1]))
	return player
