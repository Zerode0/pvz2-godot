class_name DevelopmentSandbox
extends FrontyardLevel
## Catalog browsing and development controls over the actual level systems.

const PAGE_SIZE := 8
const UI_STYLE = preload("res://scripts/development/sandbox_ui_style.gd")
var unlimited_sun := true
var no_cooldown := true
var active_group := "plants"
var selected_group := "plants"
var selected_actor := ""
var filtered_ids: Array[String] = []
var page_index := 0
var cards: Dictionary = {}
var search: LineEdit
var plant_tab: Button
var zombie_tab: Button
var card_grid: GridContainer
var page_label: Label
var previous_button: Button
var next_button: Button
var empty_label: Label
var selected_label: Label
var selected_details: Label
var selected_portrait: TextureRect
var sun_input: SpinBox
var show_health_toggle: CheckBox
var status: Label
var clip_picker: OptionButton
var preview_host: Control
var preview_player: PamPlayer
var preview_paused := false
var preview_pause_button: Button
var _preview_definition: Dictionary = {}

func _ready() -> void:
	super._ready()
	if planting == null:
		return
	deck.assign(plant_data.keys())
	for kind in deck:
		cooldowns[kind] = 0.0
	selected_actor = selected
	_build_controls()
	set_filter("", "plants")
	select_actor("plants", selected_actor)
	start_level()
	if is_instance_valid(hud.mint_picker_panel):
		hud.move_child(hud.mint_picker_panel, -1)
	hud.move_child(hud.modal, -1)

func _build_controls() -> void:
	var column := _column(Rect2(24, 216, 274, 610))
	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	plant_tab = _button(tabs, "植物 %d" % plant_data.size(), func(): set_filter(search.text, "plants"))
	zombie_tab = _button(tabs, "僵尸 %d" % zombie_data.size(), func(): set_filter(search.text, "zombies"))
	search = LineEdit.new()
	search.placeholder_text = "搜索中文名 / 英文名"
	search.clear_button_enabled = true
	search.add_theme_font_override("font", hud.font)
	search.custom_minimum_size.y = 32
	search.text_changed.connect(func(query): set_filter(query, active_group))
	column.add_child(search)
	card_grid = GridContainer.new()
	card_grid.columns = 2
	card_grid.add_theme_constant_override("h_separation", 8)
	card_grid.add_theme_constant_override("v_separation", 6)
	card_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(card_grid)
	empty_label = _label(column, "没有匹配的角色", 16)
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pager := HBoxContainer.new()
	column.add_child(pager)
	previous_button = _button(pager, "上一页", func(): show_page(page_index - 1))
	previous_button.icon = load(UI_STYLE.ROOT + "arrow_left.png")
	previous_button.expand_icon = true
	previous_button.add_theme_constant_override("icon_max_width", 15)
	page_label = _label(pager, "", 14)
	page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_button = _button(pager, "下一页", func(): show_page(page_index + 1))
	next_button.icon = load(UI_STYLE.ROOT + "arrow_right.png")
	next_button.expand_icon = true
	next_button.add_theme_constant_override("icon_max_width", 15)
	status = _label(column, "", 13)
	var details := _column(Rect2(1080, 216, 334, 610))
	selected_label = _label(details, "请选择卡牌", 22)
	selected_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview_host = Control.new()
	preview_host.custom_minimum_size = Vector2(300, 132)
	preview_host.clip_contents = true
	preview_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_host.resized.connect(_layout_preview)
	details.add_child(preview_host)
	var display := Panel.new()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.add_theme_stylebox_override("panel", UI_STYLE.texture_style("plant_packet.png", 12.0))
	preview_host.add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	selected_portrait = TextureRect.new()
	selected_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	selected_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	selected_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_host.add_child(selected_portrait)
	selected_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var actions := HBoxContainer.new()
	details.add_child(actions)
	clip_picker = OptionButton.new()
	clip_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_picker.custom_minimum_size.x = 180
	clip_picker.fit_to_longest_item = false
	clip_picker.add_theme_font_override("font", hud.font)
	clip_picker.add_theme_font_size_override("font_size", 13)
	UI_STYLE.button(clip_picker)
	clip_picker.item_selected.connect(_on_clip_selected)
	actions.add_child(clip_picker)
	preview_pause_button = _button(actions, "暂停预览", func():
		preview_paused = not preview_paused
		preview_pause_button.text = "继续预览" if preview_paused else "暂停预览"
	)
	selected_details = _label(details, "", 14)
	selected_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selected_details.custom_minimum_size.y = 52
	var separator := HSeparator.new()
	details.add_child(separator)
	_label(details, "测试选项", 18)
	_toggle(details, "无限阳光", unlimited_sun, func(value): unlimited_sun = value)
	_toggle(details, "取消种植冷却", no_cooldown, func(value): no_cooldown = value)
	show_health_toggle = _toggle(details, "显示血量 [H]", show_health, func(value): set_show_health(value))
	show_health_changed.connect(func(enabled: bool):
		if is_instance_valid(show_health_toggle):
			show_health_toggle.set_pressed_no_signal(enabled))
	var sun_row := HBoxContainer.new()
	details.add_child(sun_row)
	sun_input = SpinBox.new()
	sun_input.max_value = 999999
	sun_input.step = 25
	sun_input.value = sun
	sun_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sun_row.add_child(sun_input)
	_button(sun_row, "设置阳光", func(): sun = int(sun_input.value))
	var clear_button := _button(details, "清空草坪 / 重新开始", reset_level)
	UI_STYLE.button(clear_button, true)
	var hint := _label(details, "辅助默认开启；关闭后可测试费用和冷却。", 13)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func set_filter(query: String, group: String = "plants") -> void:
	if group not in ["plants", "zombies"]:
		return
	active_group = group
	filtered_ids.clear()
	var definitions: Dictionary = plant_data if group == "plants" else zombie_data
	var needle := query.strip_edges().to_lower()
	for kind: String in definitions:
		var data: Dictionary = definitions[kind]
		var haystack := "%s %s %s" % [kind, data.get("title", kind), data.get("source_name", "")]
		if needle.is_empty() or haystack.to_lower().contains(needle):
			filtered_ids.append(kind)
	plant_tab.modulate = Color("d7f79f") if group == "plants" else Color.WHITE
	zombie_tab.modulate = Color("d7f79f") if group == "zombies" else Color.WHITE
	show_page(0)

func show_page(index: int) -> void:
	var count := maxi(1, ceili(float(filtered_ids.size()) / PAGE_SIZE))
	page_index = clampi(index, 0, count - 1)
	for child in card_grid.get_children():
		child.free()
	cards.clear()
	var definitions: Dictionary = plant_data if active_group == "plants" else zombie_data
	for offset in PAGE_SIZE:
		var at := page_index * PAGE_SIZE + offset
		if at >= filtered_ids.size():
			break
		var kind := filtered_ids[at]
		var definition: Dictionary = definitions[kind]
		var card := _card(kind, definition)
		card_grid.add_child(card)
		cards[kind] = card
	empty_label.visible = filtered_ids.is_empty()
	previous_button.disabled = page_index == 0
	next_button.disabled = page_index == count - 1
	page_label.text = "%d / %d" % [page_index + 1, count]
	status.text = "共 %d 张卡牌 · 每页 %d 张" % [filtered_ids.size(), PAGE_SIZE]
	_refresh_cards()

func _card(kind: String, data: Dictionary) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(121, 100)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.focus_mode = Control.FOCUS_NONE
	card.tooltip_text = "%s\n%s" % [data.get("title", kind), kind]
	UI_STYLE.card(card)
	var backdrop := Panel.new()
	backdrop.position = Vector2(6, 5)
	backdrop.size = Vector2(109, 60)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_theme_stylebox_override("panel", UI_STYLE.texture_style("plant_packet.png" if active_group == "plants" else "zombie_packet.png", 12.0))
	card.add_child(backdrop)
	var portrait := TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture = _icon(data)
	card.add_child(portrait)
	portrait.position = Vector2(10, 8)
	portrait.size = Vector2(101, 54)
	var title := _label(card, str(data.get("title", kind)), 14)
	title.position = Vector2(5, 65)
	title.size = Vector2(111, 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var subtitle := _label(card, "", 11)
	subtitle.position = Vector2(5, 84)
	subtitle.size = Vector2(111, 14)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.text = "动画展示" if data.get("animation_test", false) else "%d 阳光" % int(data.get("cost", 0)) if active_group == "plants" else "实战角色"
	var group := active_group
	card.pressed.connect(func(): select_actor(group, kind))
	return card

func _icon(data: Dictionary) -> Texture2D:
	var path := str(data.get("icon", ""))
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null

func select_actor(group: String, kind: String) -> bool:
	if powerups != null and powerups.is_locked():
		return false
	var definitions: Dictionary = plant_data if group == "plants" else zombie_data
	if group not in ["plants", "zombies"] or not definitions.has(kind):
		return false
	hud.close_mint_picker()
	cancel_powerup()
	selected_group = group
	selected_actor = kind
	shovel = false
	if group == "plants":
		super.select_plant(kind)
	else:
		selected = ""
	var definition: Dictionary = definitions[kind]
	selected_label.text = str(definition.get("title", kind))
	selected_portrait.texture = _icon(definition)
	selected_details.text = ("植物 · 点击空格种植" if group == "plants" else "僵尸 · 点击任意格子放置") + "\n"
	selected_details.text += "组合部件动画展示；特殊技能尚未接入。" if definition.get("animation_test", false) else "使用正式战斗行为和动画事件。"
	_load_preview(definition)
	_refresh_cards()
	return true

func select_plant(kind: String) -> void:
	if is_instance_valid(selected_label):
		select_actor("plants", kind)
	else:
		super.select_plant(kind)

func select_powerup(kind: String) -> bool:
	var ok := super.select_powerup(kind)
	if ok and powerups != null and not powerups.selected.is_empty():
		selected_actor = ""
		_refresh_cards()
	return ok

func cancel_selection() -> void:
	super.cancel_selection()
	selected_actor = ""
	_refresh_cards()

func _refresh_cards() -> void:
	for kind: String in cards:
		cards[kind].modulate = Color("d7f79f") if kind == selected_actor and active_group == selected_group and not shovel else Color.WHITE

func _physics_process(delta: float) -> void:
	if unlimited_sun:
		sun = 999999
	if no_cooldown:
		for kind in cooldowns:
			cooldowns[kind] = 0.0
	if powerups != null:
		powerups.bypass_cooldown = no_cooldown
		powerups.bypass_cost = unlimited_sun
	super._physics_process(delta)
	if is_instance_valid(preview_player) and not preview_paused and not paused:
		preview_player.advance_seconds(delta * speed)

func _update_hover() -> void:
	if powerups != null and not powerups.selected.is_empty():
		grid.hover = Vector2i(-1, -1)
		grid.queue_redraw()
		_hover_picture.visible = false
		if not powerups.pointer_down:
			powerups.pointer_pos = get_global_mouse_position()
			powerups._refresh_overlay()
		return
	var cell := grid.cell_at(get_global_mouse_position())
	var show := grid.contains(cell) and phase == Phase.PLAYING and not paused
	grid.hover = cell if show and (shovel or not selected_actor.is_empty()) else Vector2i(-1, -1)
	grid.hover_valid = plants.has(cell) if shovel else selected_group == "zombies" or bool(check_placement(selected_actor, cell).ok)
	grid.queue_redraw()
	_hover_picture.visible = show and not shovel and not selected_actor.is_empty()
	if _hover_picture.visible:
		var definitions: Dictionary = plant_data if selected_group == "plants" else zombie_data
		_hover_picture.texture = _icon(definitions[selected_actor])
		if _hover_picture.texture == null:
			_hover_picture.hide()
			return
		_hover_picture.position = grid.foot(cell) - Vector2(0, 44)
		var texture_size := _hover_picture.texture.get_size()
		_hover_picture.scale = Vector2.ONE * minf(78.0 / texture_size.x, 90.0 / texture_size.y)
		_hover_picture.modulate = Color(1, 1, 1, 0.48) if grid.hover_valid else Color(1, 0.4, 0.3, 0.48)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var at: Vector2 = get_canvas_transform().affine_inverse() * event.position
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			hud.close_mint_picker()
			cancel_selection()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				hud.close_mint_picker()
				if powerups != null and not powerups.selected.is_empty():
					begin_powerup_stroke(at)
				elif not collect_sun_at(at):
					place_selected(grid.cell_at(at))
			else:
				end_powerup_stroke()
	elif event is InputEventMouseMotion:
		if powerups != null and not powerups.selected.is_empty():
			var at: Vector2 = get_canvas_transform().affine_inverse() * event.position
			update_powerup_stroke(at)
	elif event is InputEventKey and event.pressed and not event.echo:
		if is_instance_valid(search) and search.has_focus():
			return
		match event.keycode:
			KEY_S:
				hud.close_mint_picker()
				set_shovel(not shovel)
				_refresh_cards()
			KEY_Q:
				hud.close_mint_picker()
				select_powerup("zap")
			KEY_W:
				hud.close_mint_picker()
				select_powerup("toss")
			KEY_E:
				hud.close_mint_picker()
				select_powerup("flame")
			KEY_R:
				hud.close_mint_picker()
				select_powerup("snow")
			KEY_T:
				hud.close_mint_picker()
				select_powerup(powerups.equipped_mint if powerups != null else "mint")
			KEY_Y:
				hud.toggle_mint_picker()
			KEY_H: toggle_show_health()
			KEY_SPACE, KEY_ESCAPE: toggle_pause()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				var index: int = page_index * PAGE_SIZE + int(event.keycode) - KEY_1
				if index < filtered_ids.size():
					select_actor(active_group, filtered_ids[index])

func place_selected(cell: Vector2i) -> bool:
	if phase != Phase.PLAYING or paused or not grid.contains(cell):
		return false
	if shovel:
		return try_plant(cell)
	if selected_actor.is_empty():
		return false
	if selected_group == "zombies":
		return spawn_test_zombie_at(selected_actor, cell) != null
	return try_plant(cell)

func try_plant(cell: Vector2i) -> bool:
	if unlimited_sun:
		sun = 999999
	if no_cooldown and not selected.is_empty():
		cooldowns[selected] = 0.0
	var planted := super.try_plant(cell)
	if no_cooldown and not selected.is_empty():
		cooldowns[selected] = 0.0
	return planted

func spawn_test_zombie(kind: String, row: int) -> bool:
	return spawn_zombie(kind, row) != null

func spawn_test_zombie_at(kind: String, cell: Vector2i) -> LawnZombie:
	if not grid.contains(cell):
		return null
	var zombie := spawn_zombie(kind, cell.y)
	if zombie != null:
		zombie.position = grid.foot(cell)
		zombie.entering_lawn = zombie.position.x > zombie.lawn_enter_x
	return zombie

func reset_level() -> void:
	super.reset_level()
	start_level()
	selected_group = "plants"
	selected_actor = selected
	if is_instance_valid(sun_input):
		sun_input.value = sun
	if is_instance_valid(selected_label):
		search.text = ""
		set_filter("", "plants")
		select_actor(selected_group, selected_actor)

func _on_map_level_phase_changed(_value: Phase) -> void:
	pass

func _load_preview(definition: Dictionary) -> void:
	if is_instance_valid(preview_player):
		preview_player.free()
	preview_player = ActorAnimationFactory.create(definition)
	_preview_definition = definition
	clip_picker.clear()
	selected_portrait.visible = preview_player == null
	if preview_player == null:
		return
	preview_host.add_child(preview_player)
	preview_player.set_process(false)
	for clip: String in preview_player.clips:
		clip_picker.add_item(clip)
		clip_picker.set_item_metadata(clip_picker.item_count - 1, clip)
		if clip == preview_player.current_clip:
			clip_picker.select(clip_picker.item_count - 1)
	_layout_preview()

func _layout_preview() -> void:
	if not is_instance_valid(preview_player):
		return
	var height := maxf(40.0, float(_preview_definition.get("height", 100)))
	var base_scale := maxf(0.0001, float(_preview_definition.get("display_scale", 1.0)))
	var zoom := base_scale * minf(1.8, (preview_host.size.y - 20.0) / height)
	var offset: Array = _preview_definition.get("visual_offset", [0.0, 0.0])
	var factor := zoom / base_scale
	preview_player.scale = Vector2.ONE * zoom
	preview_player.position = Vector2(preview_host.size.x * 0.5, preview_host.size.y * 0.90) - preview_player.animation_asset.origin * zoom + Vector2(float(offset[0]), float(offset[1])) * factor

func _on_clip_selected(index: int) -> void:
	if is_instance_valid(preview_player):
		preview_player.play_clip(str(clip_picker.get_item_metadata(index)), true)

func _column(rect: Rect2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.theme = UI_STYLE.palette_theme(hud.font)
	panel.add_theme_stylebox_override("panel", UI_STYLE.paper())
	hud.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18 if side == "bottom" else 10)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	return column

func _label(parent: Node, value: String, font_size := 16) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", hud.font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", UI_STYLE.INK)
	parent.add_child(label)
	return label

func _button(parent: Node, value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 30
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", hud.font)
	button.add_theme_font_size_override("font_size", 14)
	UI_STYLE.button(button)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _toggle(parent: Node, value: String, initial: bool, action: Callable) -> CheckBox:
	var toggle := CheckBox.new()
	toggle.text = value
	toggle.button_pressed = initial
	toggle.add_theme_font_override("font", hud.font)
	toggle.toggled.connect(action)
	parent.add_child(toggle)
	return toggle
