class_name DevelopmentSandboxHUD
extends LevelHUD
## A compact HUD for the catalog sandbox; the board keeps production coordinates.

const UI_STYLE = preload("res://scripts/development/sandbox_ui_style.gd")

func build(_definitions: Dictionary, title: String, _deck: Array[String]) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Segoe UI"])
	_panel(Rect2(0, 0, 1440, 58), Color("142b1e"))
	_text(title, Rect2(28, 9, 620, 39), 25)
	_text("组合动画 · 自由布阵", Rect2(700, 17, 340, 28), 16, MUTED)
	speed_button = _button("1×", Rect2(1170, 11, 90, 35), func(): speed_requested.emit())
	pause_button = _button("暂停", Rect2(1274, 11, 138, 35), func(): pause_requested.emit())
	_paper_panel(Rect2(24, 77, 112, 126))
	_image("res://assets/Sun.png", Rect2(57, 83, 48, 48))
	sun_value = _text("", Rect2(26, 130, 108, 42), 25, UI_STYLE.INK)
	sun_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text("阳光", Rect2(62, 174, 70, 23), 14, UI_STYLE.MUTED)
	_paper_panel(Rect2(151, 77, 360, 126))
	_text("选一张卡牌，再点击草坪放置", Rect2(169, 86, 326, 32), 20, UI_STYLE.INK)
	_text("植物与僵尸可连续放置；右键取消，S 铲子。", Rect2(169, 124, 326, 26), 14, UI_STYLE.MUTED)
	_text("右侧预览动作；中间栏启用金手指。", Rect2(169, 158, 326, 24), 14, UI_STYLE.MUTED)
	shovel_button = _button("", Rect2(830, 77, 110, 126), func(): shovel_selected.emit())
	UI_STYLE.card(shovel_button)
	_image("res://assets/level/Shovel.png", Rect2(10, 23, 90, 56), shovel_button)
	_text("[S] 铲除", Rect2(14, 94, 90, 28), 14, UI_STYLE.INK, shovel_button)
	_paper_panel(Rect2(960, 77, 454, 126))
	wave_text = _text("", Rect2(980, 88, 415, 31), 20, UI_STYLE.INK)
	kills_text = _text("", Rect2(980, 124, 415, 27), 15, UI_STYLE.MUTED)
	clock_text = _text("", Rect2(980, 160, 415, 27), 14, UI_STYLE.MUTED)
	_panel(Rect2(0, 850, 1440, 50), Color("142b1e"))
	notice_text = _text("", Rect2(28, 859, 1130, 30), 16, Color("eff5b6"))
	map_button = _button("返回地图", Rect2(1240, 859, 174, 33), func(): map_requested.emit())
	_build_modal()
	UI_STYLE.button(map_button, true)
	UI_STYLE.button(modal_map_button, true)

func _paper_panel(rect: Rect2) -> Panel:
	var panel := _panel(rect, Color.WHITE)
	panel.add_theme_stylebox_override("panel", UI_STYLE.paper())
	return panel

func _button(value: String, rect: Rect2, action: Callable, parent: Node = self) -> Button:
	var button := super._button(value, rect, action, parent)
	UI_STYLE.button(button)
	return button

func build_powerups(definitions: Dictionary, powerup_order: Array[String], _rect: Rect2 = Rect2(518, 77, 304, 126), mints: Array[String] = []) -> void:
	super.build_powerups(definitions, powerup_order, Rect2(518, 77, 304, 126), mints)
	if is_instance_valid(powerup_panel):
		powerup_panel.add_theme_stylebox_override("panel", UI_STYLE.paper())
		for child in powerup_panel.get_children():
			if child is Label and child != powerup_status_text:
				child.add_theme_color_override("font_color", UI_STYLE.INK)
			elif child == powerup_status_text:
				child.add_theme_color_override("font_color", UI_STYLE.MUTED)
	for kind: String in powerup_buttons:
		UI_STYLE.card(powerup_buttons[kind])
	if is_instance_valid(mint_toggle_button):
		UI_STYLE.button(mint_toggle_button)
	if is_instance_valid(mint_picker_panel):
		mint_picker_panel.add_theme_stylebox_override("panel", UI_STYLE.paper())
		if is_instance_valid(mint_picker_title):
			mint_picker_title.add_theme_color_override("font_color", UI_STYLE.INK)
		if is_instance_valid(mint_picker_close_button):
			UI_STYLE.button(mint_picker_close_button, true)
		for kind: String in mint_buttons:
			UI_STYLE.card(mint_buttons[kind])
		for kind: String in mint_labels:
			(mint_labels[kind] as Label).add_theme_color_override("font_color", UI_STYLE.INK)

func refresh(world: LevelSession) -> void:
	# Avoid allocating hundreds of card snapshots every frame for a small visible page.
	sun_value.text = str(world.sun)
	pause_button.text = "继续" if world.paused else "暂停"
	speed_button.text = "%d×" % world.speed
	wave_text.text = "植物 %d  /  僵尸 %d" % [world.plants.size(), world.zombies.size()]
	kills_text.text = "弹体 %d  ·  已击退 %d" % [world.projectiles.size(), world.defeated]
	clock_text.text = "%02d:%02d  ·  手动放置，不自动刷怪" % [int(world.elapsed) / 60, int(world.elapsed) % 60]
	notice_text.text = world.notice if world.notice_time > 0.0 else "左侧卡牌可按名称搜索、翻页；空场不会结束，测试不记录地图通关。"
	shovel_button.modulate = Color("d7f79f") if world.shovel else Color.WHITE
	if world.powerups != null:
		refresh_powerups(world.powerups.get_snapshot())
	var ended := world.phase in [LevelSession.Phase.VICTORY, LevelSession.Phase.DEFEAT]
	modal.visible = ended or world.paused
	if modal.visible:
		modal_title.text = "本轮测试结束" if ended else "测试已暂停"
		modal_subtitle.text = "清空后可以继续放置全部角色。" if ended else "草坪与动画已暂停。"
		modal_action.text = "重新开始" if ended else "继续防守"
