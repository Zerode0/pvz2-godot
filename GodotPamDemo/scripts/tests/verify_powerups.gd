extends SceneTree
## Verifies PowerUp (金手指) attacks, all 14 authentic Power Mints, compiled DragonBones VFX,
## 14-mint switcher HUD, family-only 15s empowerment, zombie statuses, and reset cleanup.

var output: String

func _initialize() -> void:
	_run.call_deferred()

func require(ok: bool, message: String) -> void:
	if not ok:
		printerr("POWERUPS_FAILED: ", message)
		quit(1)
		assert(ok, message)

func move_mouse(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)

func press_mouse(at: Vector2, pressed: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	move_mouse(at)
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)

func press_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	root.push_input(ev, true)
	await process_frame

func click_control(control: Control) -> void:
	await process_frame
	await process_frame
	var center := control.get_global_transform_with_canvas() * (control.size * 0.5)
	press_mouse(center, true)
	press_mouse(center, false)
	await process_frame

func canvas_pos(node: Node2D, local_pos: Vector2) -> Vector2:
	return node.get_global_transform_with_canvas() * local_pos

func capture(level: FrontyardLevel, filename: String) -> void:
	level.hud.refresh(level)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join(filename))

func _reset_sandbox(sandbox: DevelopmentSandbox) -> void:
	sandbox.reset_level()
	await process_frame
	sandbox.powerups.bypass_cooldown = true
	sandbox.powerups.bypass_cost = true

func _arm_mint_from_picker(sandbox: DevelopmentSandbox, mint_id: String) -> void:
	if not sandbox.hud.mint_picker_panel.visible:
		await click_control(sandbox.hud.mint_toggle_button)
	require(sandbox.hud.mint_picker_panel.visible, "Mint picker opens for " + mint_id)
	await click_control(sandbox.hud.mint_buttons[mint_id])
	require(not sandbox.hud.mint_picker_panel.visible, "Mint picker closes after choosing " + mint_id)
	require(sandbox.powerups.equipped_mint == mint_id and sandbox.powerups.selected == mint_id, "Picker equips and arms " + mint_id)

func _has_visible_vfx(sandbox: DevelopmentSandbox) -> bool:
	for p: PamPlayer in sandbox.powerups._transient_players:
		if is_instance_valid(p) and p.visible_parts > 0:
			return true
	for m: Dictionary in sandbox.powerups._mint_missiles:
		var mp: PamPlayer = m.get("player")
		if is_instance_valid(mp) and mp.visible_parts > 0:
			return true
	for s: Dictionary in sandbox.powerups._mint_lane_shots:
		var sp: PamPlayer = s.get("node")
		if is_instance_valid(sp) and sp.visible_parts > 0:
			return true
	for lane: Dictionary in sandbox.powerups._pepper_lanes:
		for pp in lane.get("players", []):
			if is_instance_valid(pp) and (pp as PamPlayer).visible_parts > 0:
				return true
	return false

func _run() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func(): printerr("POWERUPS_FAILED: timeout"); quit(1))

	output = ProjectSettings.globalize_path("res://../Artifacts/powerups")
	DirAccess.make_dir_recursive_absolute(output)
	AdventureProgress.active_profile_path = "user://verify_powerups.cfg"

	# 1. Production Level01 HUD, 14-mint switcher, Zap attack & VFX, pause, cooldown.
	var level: FrontyardLevel = load("res://scenes/level_01.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame
	await process_frame
	level.set_physics_process(false)
	level.start_level()

	require(level.hud.powerup_buttons.size() == 5 and level.hud.powerup_buttons.has("mint"), "Level01 HUD builds all 5 PowerUp buttons including mint")
	require(level.hud.mint_buttons.size() == 14 and not level.hud.mint_picker_panel.visible, "Level01 HUD builds hidden 14-mint picker")
	await press_key(KEY_Y)
	require(level.hud.mint_picker_panel.visible, "Y key opens 14-mint picker in Level01")
	await capture(level, "08-mint-picker-level01.png")
	await click_control(level.hud.mint_buttons.mint_winter)
	require(not level.hud.mint_picker_panel.visible and level.powerups.equipped_mint == "mint_winter" and level.powerups.selected == "mint_winter", "Clicking mint in Level01 picker equips and arms it")
	var right_pos := canvas_pos(level.grid, Vector2(200, 200))
	press_mouse(right_pos, true, MOUSE_BUTTON_RIGHT)
	press_mouse(right_pos, false, MOUSE_BUTTON_RIGHT)
	await process_frame
	require(level.powerups.selected.is_empty(), "Right click cancels armed PowerUp")
	await press_key(KEY_T)
	require(level.powerups.selected == "mint_winter", "T key arms currently equipped mint")
	press_mouse(right_pos, true, MOUSE_BUTTON_RIGHT)
	press_mouse(right_pos, false, MOUSE_BUTTON_RIGHT)
	await process_frame

	await click_control(level.hud.powerup_buttons.zap)
	require(level.powerups.selected == "zap" and level.selected.is_empty(), "Clicking Zap button selects PowerZap and clears plant card")
	var z1 := level.spawn_zombie("snowpea_test", 2)
	var z2 := level.spawn_zombie("snowpea_test", 2)
	z1.position = level.grid.foot(Vector2i(6, 2))
	z2.position = level.grid.foot(Vector2i(7, 2))
	var zap_world := z1.get_body_center() + Vector2(36, 0)
	press_mouse(canvas_pos(level, zap_world), true)
	await process_frame
	level.advance_seconds(0.1)
	require(level.powerups.active_kind == "zap" and level.powerups.is_locked(), "PowerZap activates and locks timer")
	require(is_instance_valid(level.powerups._finger_player) and level.powerups._finger_player.visible_parts > 0, "PowerZapFinger renders compiled DragonBones parts")
	require(level.powerups._point_players.size() == 2 and level.powerups._point_players[0].visible_parts > 0, "PowerZapPoint spawns lightning arcs to each target")
	await capture(level, "01-power-zap.png")

	var frozen_rem := level.powerups.active_remaining
	level.set_paused(true)
	var frozen_vfx: PamPlayer = level.powerups._transient_players.back()
	var frozen_frame := frozen_vfx.current_frame
	level.advance_seconds(1.0)
	require(level.powerups.active_remaining == frozen_rem and frozen_vfx.current_frame == frozen_frame, "Pause freezes PowerUp timer and VFX")
	level.set_paused(false)
	press_mouse(canvas_pos(level, zap_world), true)
	await process_frame

	level.advance_seconds(0.35)
	require(not z1.alive and z1.get_death_context().damage_type == DamageContext.ELECTRIC, "PowerZap records electric death context")
	require(not z2.alive and level.defeated >= 2, "PowerZap kills nearby zombies")
	press_mouse(canvas_pos(level, zap_world), false)
	await process_frame
	require(level.powerups._finger_player == null and not level.powerups._transient_players.is_empty(), "Releasing mouse transitions finger VFX to Die clip")

	level.advance_seconds(2.6)
	require(level.powerups.active_kind.is_empty() and float(level.powerups.cooldowns.zap) > 0.0, "Completed PowerZap enters cooldown")
	require(not level.select_powerup("zap"), "PowerZap cannot re-arm during cooldown in production level")
	level.advance_seconds(1.5)
	await process_frame
	require(not is_instance_valid(z1) and not is_instance_valid(z2) and level.dying_zombies.is_empty(), "PowerZap-killed zombies finish electric death sequence and disappear")

	var snap := level.get_run_state()
	require(snap.powerups.mints.size() == 14 and snap.powerups.equipped_mint == "mint_winter", "Snapshot exposes all 14 mints and equipped_mint")
	snap.powerups.cooldowns.zap = 0.0
	require(float(level.powerups.cooldowns.zap) > 0.0, "get_run_state().powerups is detached from live state")
	level.queue_free()
	await process_frame

	# 2. Sandbox: Power Zap, Toss, Flame, Snow, and Bombard-mint baseline.
	var sandbox: DevelopmentSandbox = load("res://scenes/development_sandbox.tscn").instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await process_frame
	await process_frame
	sandbox.set_physics_process(false)
	sandbox.powerups.bypass_cooldown = true
	sandbox.powerups.bypass_cost = true

	require(sandbox.hud.mint_buttons.size() == 14, "Sandbox HUD builds 14-mint picker")
	await click_control(sandbox.hud.mint_toggle_button)
	require(sandbox.hud.mint_picker_panel.visible, "Sandbox toggle button opens 14-mint picker")
	await capture(sandbox, "09-mint-picker-sandbox.png")
	await click_control(sandbox.hud.mint_picker_close_button)
	require(not sandbox.hud.mint_picker_panel.visible, "Sandbox close button closes 14-mint picker")

	await click_control(sandbox.hud.powerup_buttons.zap)
	var dodo := sandbox.spawn_test_zombie_at("iceage_dodo", Vector2i(6, 2))
	var dodo_at := dodo.get_body_center()
	press_mouse(canvas_pos(sandbox, dodo_at), true)
	sandbox.advance_seconds(0.45)
	require(not dodo.alive and dodo.get_death_context().damage_type == DamageContext.ELECTRIC and dodo._death_clip == "Shock", "PowerZap triggers electric death response on dodo")
	press_mouse(canvas_pos(sandbox, dodo_at), false)
	sandbox.advance_seconds(4.4)
	await process_frame
	require(not is_instance_valid(dodo) and sandbox.dying_zombies.is_empty(), "PowerZap-killed dodo finishes shock sequence and disappears")

	await click_control(sandbox.hud.powerup_buttons.toss)
	require(sandbox.powerups.selected == "toss" and sandbox.selected_actor.is_empty(), "Selecting PowerToss in sandbox clears actor palette selection")
	var tossed := sandbox.spawn_test_zombie_at("tutorial", Vector2i(5, 2))
	var start_pos := tossed.get_body_center() - Vector2(55, 0)
	var end_pos := tossed.get_body_center() + Vector2(85, -10)
	press_mouse(canvas_pos(sandbox, start_pos), true)
	move_mouse(canvas_pos(sandbox, end_pos))
	await process_frame
	sandbox.advance_seconds(0.05)
	require(tossed.is_airborne() and not tossed.is_flinging(), "First PowerToss swipe launches zombie into airborne leap")
	require(not sandbox.powerups._transient_players.is_empty(), "PowerToss spawns PowerTossWind VFX")
	sandbox.advance_seconds(0.2)
	require(tossed.visual.position.y < -20.0, "Leaping zombie rises in parabolic arc")
	await capture(sandbox, "02-power-toss.png")
	press_mouse(canvas_pos(sandbox, end_pos), false)
	await process_frame

	var air_center := tossed.position + tossed.visual.position + Vector2(0, -50)
	press_mouse(canvas_pos(sandbox, air_center - Vector2(45, 0)), true)
	move_mouse(canvas_pos(sandbox, air_center + Vector2(65, -20)))
	await process_frame
	require(tossed.is_flinging(), "Second swipe on airborne zombie flings it off-screen")
	press_mouse(canvas_pos(sandbox, air_center), false)
	sandbox.advance_seconds(1.5)
	await process_frame
	require(not is_instance_valid(tossed) and sandbox.defeated >= 1, "Flung zombie exits screen and counts as defeated")
	sandbox.advance_seconds(4.0)

	await click_control(sandbox.hud.powerup_buttons.flame)
	var weasel := sandbox.spawn_test_zombie_at("pam_iceage_weasel", Vector2i(5, 1))
	var flame_p0 := sandbox.grid.foot(Vector2i(5, 1)) - Vector2(0, 40)
	var flame_p1 := sandbox.grid.foot(Vector2i(5, 2)) - Vector2(0, 40)
	press_mouse(canvas_pos(sandbox, flame_p0), true)
	sandbox.advance_seconds(0.1)
	move_mouse(canvas_pos(sandbox, flame_p1))
	await process_frame
	sandbox.advance_seconds(0.1)
	require(sandbox.powerups.active_kind == "flame" and sandbox.powerups._ground_fires.size() >= 2, "PowerFlame ignites lingering ground fire tiles")
	require(is_instance_valid(sandbox.powerups._finger_player) and sandbox.powerups._finger_player.visible_parts > 0, "PowerFireFinger renders compiled DragonBones parts")
	await capture(sandbox, "03-power-flame.png")
	sandbox.advance_seconds(0.5)
	require(not weasel.alive and weasel.get_death_context().damage_type == DamageContext.FIRE and weasel._death_clip == "weasel_burn", "PowerFlame triggers fire death response")
	press_mouse(canvas_pos(sandbox, flame_p1), false)
	var walker := sandbox.spawn_test_zombie_at("tutorial", Vector2i(5, 2))
	var walker_hp := walker.health
	sandbox.advance_seconds(0.6)
	require(walker.health < walker_hp, "Lingering ground fire continues burning zombies")
	sandbox.advance_seconds(4.5)

	await click_control(sandbox.hud.powerup_buttons.snow)
	var chilled_target := sandbox.spawn_test_zombie_at("tutorial", Vector2i(6, 3))
	var snow_at := chilled_target.get_body_center()
	press_mouse(canvas_pos(sandbox, snow_at), true)
	sandbox.advance_seconds(0.2)
	require(sandbox.powerups._snowballs.size() >= 2, "PowerSnow lobs spinning snowballs")
	await capture(sandbox, "04-power-snow-flight.png")
	sandbox.advance_seconds(0.28)
	require(chilled_target.chill_remaining > 0.0 and chilled_target.chill_factor < 1.0, "PowerSnow chills zombie on splash impact")
	require(not chilled_target.alive or chilled_target.health < chilled_target.max_health, "PowerSnow deals ice splash damage")
	require(not sandbox.powerups._bursts.is_empty(), "PowerSnow spawns icy splat burst on impact")
	await capture(sandbox, "05-power-snow-splat.png")
	press_mouse(canvas_pos(sandbox, snow_at), false)
	sandbox.advance_seconds(0.85)
	await process_frame
	require(not is_instance_valid(chilled_target) and sandbox.dying_zombies.is_empty(), "PowerSnow-killed zombie finishes frost fade and disappears")
	sandbox.advance_seconds(3.6)

	# 3. Bombard-mint (mint): 3 click-to-cast blasts, time limit, family-only 15s aura lifecycle.
	var shooter_res := sandbox.plant("peashooter", Vector2i(1, 2))
	var blocker_res := sandbox.plant("wallnut", Vector2i(3, 3))
	var bombard_res := sandbox.plant("explodeonut", Vector2i(3, 2))
	require(shooter_res.ok and blocker_res.ok and bombard_res.ok, "Plant peashooter, wallnut, and explodeonut before Mint activation")
	var shooter: LawnPlant = sandbox.plants[Vector2i(1, 2)]
	var blocker: LawnPlant = sandbox.plants[Vector2i(3, 3)]
	var bombard_ally: LawnPlant = sandbox.plants[Vector2i(3, 2)]
	await click_control(sandbox.hud.powerup_buttons.mint)
	require(sandbox.powerups.selected == "mint", "Clicking Mint button arms Bombard-mint PowerUp")
	var piano := sandbox.spawn_test_zombie_at("piano", Vector2i(6, 2))
	var chain_target := sandbox.spawn_test_zombie_at("tutorial", Vector2i(0, 4))
	var third_target := sandbox.spawn_test_zombie_at("tutorial", Vector2i(4, 0))
	var mint_at := piano.get_body_center()
	press_mouse(canvas_pos(sandbox, mint_at), true)
	await process_frame
	sandbox.advance_seconds(0.15)
	require(sandbox.powerups.active_kind == "mint" and sandbox.powerups._mint_blasts_remaining == 2, "First Mint click activates window and consumes 1 blast charge")
	require(shooter.mint_buff_remaining == 0.0 and blocker.mint_buff_remaining == 0.0 and shooter._mint_aura == null, "Mint does not empower non-bombard plants (peashooter/wallnut)")
	require(bombard_ally.mint_buff_remaining > 14.5 and bombard_ally.mint_damage_mult == 2.0 and bombard_ally.mint_rate_mult == 1.6, "Mint empowers bombard-family plants for 15s")
	require(is_instance_valid(bombard_ally._mint_aura) and bombard_ally._mint_aura.visible_parts > 0, "Empowered bombard plant displays persistent MintFX aura")
	var ally_hp_before := bombard_ally.health
	bombard_ally.take_damage(40.0)
	require(is_equal_approx(ally_hp_before - bombard_ally.health, 20.0), "Empowered bombard plant takes halved damage")
	require(_has_visible_vfx(sandbox), "Mint click spawns Explosion VFX without mint plant body")
	require(not piano.alive and piano.get_death_context().damage_type == DamageContext.EXPLOSION and piano._death_clip == "Death_Ash", "Mint blast kills piano with explosion ash response")
	await capture(sandbox, "06-power-mint.png")
	press_mouse(canvas_pos(sandbox, mint_at), false)

	sandbox.advance_seconds(0.6)
	require(chain_target.alive and third_target.alive, "Mint only explodes where clicked")

	var second_at := chain_target.get_body_center()
	press_mouse(canvas_pos(sandbox, second_at), true)
	await process_frame
	sandbox.advance_seconds(0.15)
	require(sandbox.powerups._mint_blasts_remaining == 1 and not chain_target.alive and chain_target.get_death_context().damage_type == DamageContext.EXPLOSION, "Second Mint click consumes charge and blasts clicked target")
	await capture(sandbox, "07-power-mint-barrage.png")
	press_mouse(canvas_pos(sandbox, second_at), false)

	var third_at := third_target.get_body_center()
	press_mouse(canvas_pos(sandbox, third_at), true)
	await process_frame
	press_mouse(canvas_pos(sandbox, third_at), false)
	require(not third_target.alive and third_target.get_death_context().damage_type == DamageContext.EXPLOSION, "Third Mint click blasts final target")
	require(sandbox.powerups.active_kind.is_empty() and sandbox.powerups._mint_blasts_remaining == 0, "Spending all Mint blast charges ends active window")
	sandbox.advance_seconds(2.8)
	await process_frame
	require(sandbox.powerups._transient_players.is_empty() and sandbox.dying_zombies.is_empty(), "Slower Mint VFX and dying zombies finish cleanly")
	require(bombard_ally.mint_buff_remaining > 10.0 and is_instance_valid(bombard_ally._mint_aura) and bombard_ally._mint_aura.current_clip == "Idle", "Empowered bombard plant keeps MintFX Idle aura looping during 15s buff")
	sandbox.advance_seconds(12.0)
	require(bombard_ally.mint_buff_remaining == 0.0 and bombard_ally._mint_aura_retiring, "Bombard empowerment expires after 15s and retires MintFX aura to Die")
	sandbox.advance_seconds(2.5)
	await process_frame
	require(bombard_ally._mint_aura == null, "Retired MintFX aura frees cleanly after Die clip")

	await click_control(sandbox.hud.powerup_buttons.mint)
	var timeout_pos := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 30)
	press_mouse(canvas_pos(sandbox, timeout_pos), true)
	await process_frame
	press_mouse(canvas_pos(sandbox, timeout_pos), false)
	require(sandbox.powerups.active_kind == "mint" and sandbox.powerups._mint_blasts_remaining == 2, "Mint remains active with unused charges before timeout")
	sandbox.advance_seconds(4.6)
	require(sandbox.powerups.active_kind.is_empty() and sandbox.powerups._mint_blasts_remaining == 0, "Mint active window ends when time limit expires")

	# 4. Verify all 13 additional Power Mints with authentic original mechanics!

	# 4a. mint_appease (平射薄荷): 1-click launches 6 Giant Peas (pea_g) that split into 10 pea2 child peas on hit!
	await _reset_sandbox(sandbox)
	require(sandbox.plant("peashooter", Vector2i(1, 2)).ok and sandbox.plant("wallnut", Vector2i(2, 3)).ok, "Plant appease and control plants")
	var app_ally: LawnPlant = sandbox.plants[Vector2i(1, 2)]
	var app_ctrl: LawnPlant = sandbox.plants[Vector2i(2, 3)]
	var z_app_front := sandbox.spawn_test_zombie_at("piano", Vector2i(5, 2))
	var z_app_upper := sandbox.spawn_test_zombie_at("tutorial", Vector2i(7, 1))
	var z_app_lower := sandbox.spawn_test_zombie_at("tutorial", Vector2i(7, 3))
	await _arm_mint_from_picker(sandbox, "mint_appease")
	var app_click := sandbox.grid.foot(Vector2i(2, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, app_click), true)
	await process_frame
	press_mouse(canvas_pos(sandbox, app_click), false)
	require(sandbox.powerups.selected.is_empty() and sandbox.powerups.active_kind.is_empty(), "Instant Appease-mint casts in 1 click without locking cursor")
	require(app_ally.mint_buff_remaining > 14.5 and is_instance_valid(app_ally._mint_aura) and app_ctrl.mint_buff_remaining == 0.0, "Appease-mint empowers only appease-family plants")
	require(sandbox.powerups._mint_lane_shots.size() == 1 and sandbox.powerups._mint_lane_shots[0].shot_type == "giant_pea", "Appease-mint fires first Giant Pea (pea_g) immediately")
	require(sandbox.powerups._mint_scheduled.size() == 5, "Appease-mint schedules 5 more Giant Peas (total 6)")
	# Advance until giant pea #1 hits piano and splits into 10 child pea2s, while giant pea #2 is also airborne!
	sandbox.advance_seconds(0.50)
	var split_count := 0
	var giant_count := 0
	for s: Dictionary in sandbox.powerups._mint_lane_shots:
		if s.shot_type == "split_pea":
			split_count += 1
		elif s.shot_type == "giant_pea":
			giant_count += 1
	require(split_count >= 5 and giant_count >= 1 and _has_visible_vfx(sandbox), "Giant Pea bursts into 10 split pea2 projectiles while volley continues")
	await capture(sandbox, "13-mint-appease-giant-pea.png")
	sandbox.advance_seconds(2.2)
	require(not z_app_front.alive and (z_app_upper.health < z_app_upper.max_health or z_app_lower.health < z_app_lower.max_health), "6 Giant Peas + split peas destroy front piano and spread damage to adjacent lanes")

	# 4b. mint_ail (剧毒薄荷): 1-click poisons ALL zombies across the ENTIRE lawn (50 DPS for 12s).
	await _reset_sandbox(sandbox)
	require(sandbox.plant("fumeshroom", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant ail and control plants")
	var ail_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var ail_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_ail_a := sandbox.spawn_test_zombie_at("tutorial", Vector2i(1, 0))
	var z_ail_b := sandbox.spawn_test_zombie_at("tutorial", Vector2i(7, 4))
	await _arm_mint_from_picker(sandbox, "mint_ail")
	var ail_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, ail_click), true)
	await process_frame
	sandbox.advance_seconds(0.1)
	press_mouse(canvas_pos(sandbox, ail_click), false)
	require(ail_ally.mint_buff_remaining > 14.5 and ail_ctrl.mint_buff_remaining == 0.0, "Ail-mint empowers only ail-family plants")
	require(z_ail_a.poison_remaining > 11.0 and z_ail_b.poison_remaining > 11.0 and _has_visible_vfx(sandbox), "Ail-mint poisons ALL zombies across distant lanes for 12s")
	var ail_hp_b := z_ail_b.health
	sandbox.advance_seconds(1.0)
	require(z_ail_b.health < ail_hp_b, "Ail-mint poison DoT continues damaging distant zombies")

	# 4c. mint_arma (军械薄荷): 1-click rains 5 mortar shells (1st at click + 4 scheduled) with 5s stun.
	await _reset_sandbox(sandbox)
	require(sandbox.plant("applemortar", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant arma and control plants")
	var arma_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var arma_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_arma := sandbox.spawn_test_zombie_at("piano", Vector2i(6, 2))
	await _arm_mint_from_picker(sandbox, "mint_arma")
	press_mouse(canvas_pos(sandbox, z_arma.get_body_center()), true)
	await process_frame
	press_mouse(canvas_pos(sandbox, z_arma.get_body_center()), false)
	require(arma_ally.mint_buff_remaining > 14.5 and arma_ctrl.mint_buff_remaining == 0.0, "Arma-mint empowers only arma-family plants")
	require(sandbox.powerups._mint_missiles.size() == 1 and sandbox.powerups._mint_scheduled.size() == 4 and _has_visible_vfx(sandbox), "Arma-mint launches 1st mortar and schedules 4 more (total 5)")
	sandbox.advance_seconds(0.55)
	require(z_arma.stun_remaining > 4.0 and z_arma.health < z_arma.max_health, "Arma-mint mortar impacts, damages, and stuns target for 5s")

	# 4d. mint_conceal (暗影薄荷): 1-click drags up to 6 zombies across the entire lawn into shadow!
	await _reset_sandbox(sandbox)
	require(sandbox.plant("dusklobber", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant conceal and control plants")
	var con_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var con_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var con_zombies: Array[LawnZombie] = []
	for cell in [Vector2i(1, 0), Vector2i(7, 0), Vector2i(4, 2), Vector2i(7, 2), Vector2i(2, 4), Vector2i(7, 4), Vector2i(8, 4)]:
		con_zombies.append(sandbox.spawn_test_zombie_at("tutorial", cell))
	var con_defeated_before := sandbox.defeated
	await _arm_mint_from_picker(sandbox, "mint_conceal")
	var con_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, con_click), true)
	await process_frame
	sandbox.advance_seconds(0.1)
	press_mouse(canvas_pos(sandbox, con_click), false)
	require(con_ally.mint_buff_remaining > 14.5 and con_ctrl.mint_buff_remaining == 0.0, "Conceal-mint empowers only conceal-family plants")
	require(sandbox.defeated == con_defeated_before + 6 and sandbox.zombies.size() == 1 and sandbox.dying_zombies.is_empty() and _has_visible_vfx(sandbox), "Conceal-mint drags up to 6 zombies across the lawn into shadow portals cleanly")

	# 4e. mint_contain (滞缓薄荷): 1-click stuns ALL zombies across the entire lawn for 10s!
	await _reset_sandbox(sandbox)
	require(sandbox.plant("buttercup", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant contain and control plants")
	var cnt_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var cnt_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_cnt_a := sandbox.spawn_test_zombie_at("tutorial", Vector2i(1, 0))
	var z_cnt_b := sandbox.spawn_test_zombie_at("tutorial", Vector2i(7, 4))
	await _arm_mint_from_picker(sandbox, "mint_contain")
	var cnt_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, cnt_click), true)
	await process_frame
	sandbox.advance_seconds(0.1)
	press_mouse(canvas_pos(sandbox, cnt_click), false)
	require(cnt_ally.mint_buff_remaining > 14.5 and cnt_ctrl.mint_buff_remaining == 0.0, "Contain-mint empowers only contain-family plants")
	require(z_cnt_a.stun_remaining > 9.5 and z_cnt_b.stun_remaining > 9.5 and _has_visible_vfx(sandbox), "Contain-mint stuns ALL zombies across the lawn for 10s")
	var stunned_x := z_cnt_b.position.x
	sandbox.advance_seconds(0.5)
	require(is_equal_approx(z_cnt_b.position.x, stunned_x), "Stunned distant zombie cannot advance")

	# 4f. mint_enchant (魔法薄荷): 1-click hypnotizes up to 3 zombies (closest to click first) with _smk VFX!
	await _reset_sandbox(sandbox)
	require(sandbox.plant("hypnoshroom", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant enchant and control plants")
	var enc_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var enc_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_charm1 := sandbox.spawn_test_zombie_at("tutorial", Vector2i(4, 2))
	var z_charm2 := sandbox.spawn_test_zombie_at("tutorial", Vector2i(4, 1))
	var z_charm3 := sandbox.spawn_test_zombie_at("tutorial", Vector2i(4, 3))
	var z_foe := sandbox.spawn_test_zombie_at("tutorial", Vector2i(6, 2))
	await _arm_mint_from_picker(sandbox, "mint_enchant")
	press_mouse(canvas_pos(sandbox, z_charm1.get_body_center()), true)
	await process_frame
	sandbox.advance_seconds(0.12)
	press_mouse(canvas_pos(sandbox, z_charm1.get_body_center()), false)
	require(enc_ally.mint_buff_remaining > 14.5 and enc_ctrl.mint_buff_remaining == 0.0, "Enchant-mint empowers only enchant-family plants")
	require(z_charm1.charmed and z_charm2.charmed and z_charm3.charmed and not z_foe.charmed and _has_visible_vfx(sandbox), "Enchant-mint hypnotizes 3 nearest zombies across lawn and leaves 4th as enemy")
	await capture(sandbox, "10-mint-enchant.png")
	var charm_start_x := z_charm1.position.x
	sandbox.advance_seconds(5.5)
	require(z_charm1.position.x > charm_start_x and z_foe.health < z_foe.max_health, "Charmed zombie walks right and bites remaining enemy zombie")

	# 4g. mint_enforce (健壮薄荷): 1-click shrinks up to 10 zombies across lawn (0.55 scale, 2x dmg taken, 0.75x speed).
	await _reset_sandbox(sandbox)
	require(sandbox.plant("bonkchoy", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant enforce and control plants")
	var enf_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var enf_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_enf_a := sandbox.spawn_test_zombie_at("piano", Vector2i(1, 0))
	var z_enf_b := sandbox.spawn_test_zombie_at("piano", Vector2i(7, 4))
	await _arm_mint_from_picker(sandbox, "mint_enforce")
	var enf_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, enf_click), true)
	await process_frame
	sandbox.advance_seconds(0.1)
	press_mouse(canvas_pos(sandbox, enf_click), false)
	require(enf_ally.mint_buff_remaining > 14.5 and enf_ctrl.mint_buff_remaining == 0.0, "Enforce-mint empowers only enforce-family plants")
	require(z_enf_a.shrunk and z_enf_b.shrunk and z_enf_b.visual.scale.y < 0.6 and is_equal_approx(z_enf_b._shrink_speed_scale, 0.75) and _has_visible_vfx(sandbox), "Enforce-mint shrinks zombies across lawn with 0.75x speed")
	var enf_hp_before := z_enf_b.health
	z_enf_b.take_damage(10.0)
	require(is_equal_approx(enf_hp_before - z_enf_b.health, 20.0), "Shrunk zombie takes doubled damage")

	# 4h. mint_enlighten (启明薄荷): 1-click drops 6 suns (150 sun) + triggers instant bonus sun from sunflower + empowers 15s (does NOT damage/stun zombies).
	await _reset_sandbox(sandbox)
	require(sandbox.plant("sunflower", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant enlighten and control plants")
	var enl_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var enl_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_enl := sandbox.spawn_test_zombie_at("tutorial", Vector2i(6, 2))
	var suns_before := sandbox.suns.size()
	await _arm_mint_from_picker(sandbox, "mint_enlighten")
	var enl_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, enl_click), true)
	await process_frame
	sandbox.advance_seconds(0.1)
	press_mouse(canvas_pos(sandbox, enl_click), false)
	require(enl_ally.mint_buff_remaining > 14.5 and enl_ctrl.mint_buff_remaining == 0.0, "Enlighten-mint empowers only enlighten-family plants")
	require(sandbox.suns.size() >= suns_before + 8 and z_enl.stun_remaining == 0.0 and is_equal_approx(z_enl.health, z_enl.max_health) and _has_visible_vfx(sandbox), "Enlighten-mint produces 6 suns (150) + instant sunflower bonus suns without harming zombies")

	# 4i. mint_fila (电能薄荷): 1-click arcs lightning to ALL zombies across the entire lawn (400 electric dmg).
	await _reset_sandbox(sandbox)
	require(sandbox.plant("citron", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant fila and control plants")
	var fila_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var fila_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_fila_a := sandbox.spawn_test_zombie_at("iceage_dodo", Vector2i(1, 0))
	var z_fila_b := sandbox.spawn_test_zombie_at("tutorial", Vector2i(7, 4))
	await _arm_mint_from_picker(sandbox, "mint_fila")
	var fila_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, fila_click), true)
	await process_frame
	sandbox.advance_seconds(0.1)
	press_mouse(canvas_pos(sandbox, fila_click), false)
	require(fila_ally.mint_buff_remaining > 14.5 and fila_ctrl.mint_buff_remaining == 0.0, "Fila-mint empowers only fila-family plants")
	require(not z_fila_b.alive and z_fila_b.get_death_context().damage_type == DamageContext.ELECTRIC and z_fila_a.health < z_fila_a.max_health and _has_visible_vfx(sandbox), "Fila-mint shocks ALL zombies across distant lanes with 400 electric damage")

	# 4j. mint_pepper (热辣薄荷): 1-click cascades burning ground fire across ALL 5 rows!
	await _reset_sandbox(sandbox)
	require(sandbox.plant("firepeashooter", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant pepper and control plants")
	var pep_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var pep_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_pep_top := sandbox.spawn_test_zombie_at("pam_iceage_weasel", Vector2i(7, 0))
	var z_pep_bot := sandbox.spawn_test_zombie_at("pam_iceage_weasel", Vector2i(6, 4))
	await _arm_mint_from_picker(sandbox, "mint_pepper")
	var pep_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, pep_click), true)
	await process_frame
	press_mouse(canvas_pos(sandbox, pep_click), false)
	sandbox.advance_seconds(0.30)
	require(pep_ally.mint_buff_remaining > 14.5 and pep_ctrl.mint_buff_remaining == 0.0, "Pepper-mint empowers only pepper-family plants")
	require(sandbox.powerups._pepper_lanes.size() == 5 and _has_visible_vfx(sandbox), "Pepper-mint cascades fire across ALL 5 rows")
	await capture(sandbox, "14-mint-pepper-all-lanes.png")
	sandbox.advance_seconds(1.8)
	require(not z_pep_top.alive and z_pep_top.get_death_context().damage_type == DamageContext.FIRE and not z_pep_bot.alive and z_pep_bot.get_death_context().damage_type == DamageContext.FIRE, "Pepper-mint burns zombies across top and bottom lanes with fire death")

	# 4k. mint_reinforce (防御薄荷): 1-click knocks ALL zombies back 1.4 tiles + heals & grants 1200 shield to reinforce plants!
	await _reset_sandbox(sandbox)
	require(sandbox.plant("wallnut", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant reinforce and control plants")
	var rei_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var rei_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	rei_ally.take_damage(150.0)
	var z_rei_a := sandbox.spawn_test_zombie_at("tutorial", Vector2i(2, 0))
	var z_rei_b := sandbox.spawn_test_zombie_at("tutorial", Vector2i(5, 4))
	await _arm_mint_from_picker(sandbox, "mint_reinforce")
	var rei_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, rei_click), true)
	await process_frame
	sandbox.advance_seconds(0.1)
	press_mouse(canvas_pos(sandbox, rei_click), false)
	require(rei_ally.mint_buff_remaining > 14.5 and is_equal_approx(rei_ally.health, rei_ally.max_health) and is_equal_approx(rei_ally.mint_shield, 1200.0) and rei_ctrl.mint_buff_remaining == 0.0, "Reinforce-mint heals and grants 1200 shield only to reinforce-family plants")
	rei_ally.take_damage(200.0)
	require(is_equal_approx(rei_ally.health, rei_ally.max_health) and rei_ally.mint_shield < 1200.0, "Reinforce-mint shield absorbs incoming damage before plant HP")
	require(z_rei_a.is_airborne() and z_rei_b.is_airborne() and _has_visible_vfx(sandbox), "Reinforce-mint knocks ALL zombies backward across the lawn")

	# 4l. mint_spear (穿刺薄荷): 1-click launches 5 simultaneous Sawblades across ALL 5 rows!
	await _reset_sandbox(sandbox)
	require(sandbox.plant("cactus", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant spear and control plants")
	var spr_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var spr_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_spr_top := sandbox.spawn_test_zombie_at("tutorial", Vector2i(5, 0))
	var z_spr_mid := sandbox.spawn_test_zombie_at("tutorial", Vector2i(5, 2))
	var z_spr_bot := sandbox.spawn_test_zombie_at("tutorial", Vector2i(6, 4))
	await _arm_mint_from_picker(sandbox, "mint_spear")
	var spr_click := sandbox.grid.foot(Vector2i(4, 2)) - Vector2(0, 35)
	press_mouse(canvas_pos(sandbox, spr_click), true)
	await process_frame
	sandbox.advance_seconds(0.45)
	press_mouse(canvas_pos(sandbox, spr_click), false)
	require(spr_ally.mint_buff_remaining > 14.5 and spr_ctrl.mint_buff_remaining == 0.0, "Spear-mint empowers only spear-family plants")
	require(sandbox.powerups._mint_lane_shots.size() == 5 and _has_visible_vfx(sandbox), "Spear-mint launches 5 simultaneous spinning Sawblades across all 5 rows")
	await capture(sandbox, "11-mint-spear-saw.png")
	sandbox.advance_seconds(2.2)
	require(z_spr_top.health < z_spr_top.max_health and z_spr_mid.health < z_spr_mid.max_health and z_spr_bot.health < z_spr_bot.max_health, "5-lane Sawblades slice zombies across top, middle, and bottom rows")

	# 4m. mint_winter (寒冻薄荷): 1-click full-lawn blizzard fog chilling ALL zombies 10s + freezing focal area!
	await _reset_sandbox(sandbox)
	require(sandbox.plant("coldsnapdragon", Vector2i(2, 2)).ok and sandbox.plant("peashooter", Vector2i(1, 3)).ok, "Plant winter and control plants")
	var win_ally: LawnPlant = sandbox.plants[Vector2i(2, 2)]
	var win_ctrl: LawnPlant = sandbox.plants[Vector2i(1, 3)]
	var z_win_focus := sandbox.spawn_test_zombie_at("piano", Vector2i(6, 2))
	var z_win_far := sandbox.spawn_test_zombie_at("tutorial", Vector2i(1, 0))
	await _arm_mint_from_picker(sandbox, "mint_winter")
	press_mouse(canvas_pos(sandbox, z_win_focus.get_body_center()), true)
	await process_frame
	sandbox.advance_seconds(0.15)
	press_mouse(canvas_pos(sandbox, z_win_focus.get_body_center()), false)
	require(win_ally.mint_buff_remaining > 14.5 and win_ctrl.mint_buff_remaining == 0.0, "Winter-mint empowers only winter-family plants")
	require(z_win_focus.frozen and z_win_focus.chill_remaining > 9.5 and z_win_far.chill_remaining > 9.5 and _has_visible_vfx(sandbox), "Winter-mint chills ALL zombies 10s across lawn and freezes focal area with frost fog")
	await capture(sandbox, "12-mint-winter.png")

	# 5. Reset cleans up active missiles, scheduled waves, pepper lanes, lane shots, open picker, and equipped mint.
	await _reset_sandbox(sandbox)
	await _arm_mint_from_picker(sandbox, "mint_arma")
	var cleanup_pos := sandbox.grid.foot(Vector2i(5, 2)) - Vector2(0, 30)
	press_mouse(canvas_pos(sandbox, cleanup_pos), true)
	await process_frame
	sandbox.advance_seconds(0.05)
	press_mouse(canvas_pos(sandbox, cleanup_pos), false)
	require(not sandbox.powerups._mint_missiles.is_empty() and not sandbox.powerups._mint_scheduled.is_empty(), "Active arma missile and scheduled barrage exist before reset")
	await click_control(sandbox.hud.mint_toggle_button)
	require(sandbox.hud.mint_picker_panel.visible, "Mint picker open before reset")
	sandbox.reset_level()
	await process_frame
	require(sandbox.powerups.active_kind.is_empty() and sandbox.powerups.selected.is_empty() and sandbox.powerups._mint_blasts_remaining == 0, "Reset clears PowerUp selection, timer, and blast charges")
	require(sandbox.powerups.equipped_mint == "mint" and not sandbox.hud.mint_picker_panel.visible, "Reset restores default equipped mint and closes mint picker")
	require(sandbox.powerups._ground_fires.is_empty() and sandbox.powerups._pepper_lanes.is_empty() and sandbox.powerups._snowballs.is_empty() and sandbox.powerups._bursts.is_empty(), "Reset clears ground fires, pepper lanes, snowballs, and bursts")
	require(sandbox.powerups._mint_missiles.is_empty() and sandbox.powerups._mint_lane_shots.is_empty() and sandbox.powerups._mint_scheduled.is_empty(), "Reset clears active mint missiles, lane shots, and scheduled waves")
	require(sandbox.powerups._root.get_child_count() == 1, "Reset frees all transient PowerUp nodes except overlay")

	sandbox.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://verify_powerups.cfg")
	print("POWERUPS_OK")
	quit(0)
