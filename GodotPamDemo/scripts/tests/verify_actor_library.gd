extends SceneTree
## Loads every catalog entry through the real factory, including compressed rigs.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var catalog := ContentCatalog.new()
	if catalog.load_actor_catalog("res://data/actor_library.json") != OK:
		quit(1)
		return
	var actors := 0
	var actions := 0
	var armor_actors := 0
	for group: Dictionary in [catalog.plants, catalog.zombies]:
		for kind: String in group:
			var definition: Dictionary = group[kind]
			var player := ActorAnimationFactory.create(definition)
			if player == null:
				printerr("ACTOR_LIBRARY_FAILED: ", kind)
				quit(1)
				return
			root.add_child(player)
			player.set_process(false)
			if not player.clips.has(player.animation_asset.default_clip):
				printerr("ACTOR_LIBRARY_FAILED: default action ", kind)
				quit(1)
				return
			if player.visible_parts == 0:
				printerr("ACTOR_LIBRARY_FAILED: empty default pose ", kind)
				quit(1)
				return
			for clip_name: String in player.clips:
				player.play_clip(clip_name, false)
				var clip: Dictionary = player.clips[clip_name]
				player.seek_frame((int(clip.start) + int(clip.end)) / 2)
				player.seek_frame(int(clip.end))
				actions += 1
			if player is SampledActorPlayer:
				for component: Dictionary in player._components:
					if component.has("attach"):
						armor_actors += 1
						break
			player.free()
			actors += 1
			if actors % 50 == 0:
				print("Actor library: ", actors)
				await process_frame
	print("ACTOR_LIBRARY_OK actors=%d actions=%d armored=%d" % [actors, actions, armor_actors])
	quit(0)
