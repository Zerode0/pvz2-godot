class_name LevelHUD
extends Control

signal plant_selected(kind: String)
signal shovel_selected
signal powerup_selected(kind: String)
signal start_requested
signal pause_requested
signal speed_requested
signal restart_requested
signal map_requested

var order: Array[String] = []
const INK := Color("f1f3dc")
const MUTED := Color("b8c6a3")
var font: SystemFont
var cards: Dictionary = {}
var covers: Dictionary = {}
var sun_value: Label
var wave_text: Label
var kills_text: Label
var progress: ProgressBar
var pause_button: Button
var speed_button: Button
var shovel_button: Button
var ready_panel: Panel
var notice_text: Label
var modal: Control
var modal_title: Label
var modal_subtitle: Label
var modal_action: Button
var map_button: Button
var modal_map_button: Button
var clock_text: Label
var powerup_buttons: Dictionary = {}
var powerup_icons: Dictionary = {}
var powerup_covers: Dictionary = {}
var powerup_defs: Dictionary = {}
var powerup_panel: Panel
var powerup_timer_bg: ColorRect
var powerup_timer_fill: ColorRect
var powerup_status_text: Label
var mint_order: Array[String] = []
var mint_buttons: Dictionary = {}
var mint_icons: Dictionary = {}
var mint_covers: Dictionary = {}
var mint_labels: Dictionary = {}
var mint_toggle_button: Button
var mint_picker_panel: Panel
var mint_picker_close_button: Button
var mint_picker_title: Label
var _equipped_mint: String = "mint"

func build(definitions: Dictionary, title: String, deck: Array[String]) -> void:
	order.assign(deck)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Segoe UI"])
	_panel(Rect2(0, 0, 1440, 58), Color("142b1e"))
	_text(title, Rect2(28, 9, 480, 39), 25)
	_text("DAY 01  /  测试敌人：雪豌豆僵尸", Rect2(600, 17, 460, 28), 14, MUTED)
	speed_button = _button("1×", Rect2(1170, 11, 90, 35), func(): speed_requested.emit())
	pause_button = _button("暂停", Rect2(1274, 11, 138, 35), func(): pause_requested.emit())
	_panel(Rect2(24, 77, 112, 126), Color("243b22"))
	_image("res://assets/Sun.png", Rect2(57, 83, 48, 48))
	sun_value = _text("250", Rect2(26, 130, 108, 42), 32, Color("ffe883"))
	sun_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text("阳光", Rect2(62, 174, 70, 23), 14, MUTED)
	for index in order.size():
		var kind: String = order[index]
		var data: Dictionary = definitions[kind]
		var rect := Rect2(151 + index * 130, 77, 117, 126)
		var card := _button("", rect, func(): plant_selected.emit(kind))
		_image(str(data.icon), Rect2(19, 3, 80, 76), card)
		var name_label := _text(str(data.title), Rect2(0, 77, 117, 24), 14, INK, card)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text(str(index + 1), Rect2(10, 101, 24, 22), 12, MUTED, card)
		_text(str(int(data.cost)), Rect2(50, 100, 62, 24), 17, INK, card)
		var cover := ColorRect.new()
		cover.color = Color(0.02, 0.06, 0.02, 0.66)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cover)
		cards[kind] = card
		covers[kind] = cover
	shovel_button = _button("", Rect2(555, 77, 110, 126), func(): shovel_selected.emit())
	_image("res://assets/level/Shovel.png", Rect2(10, 23, 90, 56), shovel_button)
	_text("[S] 铲除", Rect2(20, 94, 90, 28), 14, INK, shovel_button)
	_panel(Rect2(1080, 77, 334, 126), Color("1b3423"))
	wave_text = _text("第 1 / 3 波", Rect2(1100, 90, 300, 31), 20)
	kills_text = _text("击退 00 / 18", Rect2(1100, 127, 290, 27), 15, MUTED)
	progress = ProgressBar.new()
	progress.position = Vector2(1100, 168)
	progress.size = Vector2(292, 11)
	progress.show_percentage = false
	progress.max_value = 18
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("badc59")
	progress.add_theme_stylebox_override("fill", fill)
	add_child(progress)
	ready_panel = _panel(Rect2(690, 77, 366, 126), Color("233e26"))
	_text("测试布阵已就位", Rect2(18, 7, 330, 31), 20, INK, ready_panel)
	_text("预置植物 · 拾取阳光继续种植", Rect2(18, 40, 340, 23), 13, MUTED, ready_panel)
	_button("开始防守  [SPACE]", Rect2(18, 77, 330, 36), func(): start_requested.emit(), ready_panel)
	notice_text = _text("", Rect2(690, 94, 360, 90), 18, Color("eff5b6"))
	notice_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel(Rect2(0, 850, 1440, 50), Color("142b1e"))
	_text("1 / 2 / 3 选植物    左键种植 / 拾取阳光    S 铲子    Q-T 金手指    Y 换薄荷    H 显示血量    右键取消    空格暂停", Rect2(28, 861, 995, 27), 13, MUTED)
	map_button = _button("返回地图", Rect2(1040, 859, 130, 33), func(): map_requested.emit())
	clock_text = _text("准备就绪", Rect2(1195, 861, 220, 27), 14, MUTED)
	_build_modal()

func build_powerups(definitions: Dictionary, powerup_order: Array[String], rect: Rect2 = Rect2(1080, 742, 334, 96), mints: Array[String] = []) -> void:
	if is_instance_valid(powerup_panel):
		powerup_panel.queue_free()
	if is_instance_valid(mint_picker_panel):
		mint_picker_panel.queue_free()
	powerup_buttons.clear()
	powerup_icons.clear()
	powerup_covers.clear()
	mint_buttons.clear()
	mint_icons.clear()
	mint_covers.clear()
	mint_labels.clear()
	mint_order.clear()
	mint_toggle_button = null
	mint_picker_panel = null
	mint_picker_close_button = null
	mint_picker_title = null
	powerup_defs = definitions
	if powerup_order.is_empty():
		return
	if not mints.is_empty():
		for mint_id: String in mints:
			if definitions.has(mint_id):
				mint_order.append(mint_id)
	else:
		for def_key: String in definitions:
			if bool(definitions[def_key].get("is_mint", false)):
				mint_order.append(def_key)
	_equipped_mint = mint_order[0] if not mint_order.is_empty() else "mint"
	powerup_panel = _panel(rect, Color("1b3423"))
	var tall := rect.size.y >= 115.0
	var top_pad := 10.0 if tall else 5.0
	_text("金手指", Rect2(12, top_pad + 1.0, 52, 18), 11, MUTED, powerup_panel)
	if not mint_order.is_empty():
		mint_toggle_button = _button("换薄荷", Rect2(rect.size.x - 74.0, top_pad, 62.0, 20.0), toggle_mint_picker, powerup_panel)
		mint_toggle_button.add_theme_font_size_override("font_size", 11)
		mint_toggle_button.tooltip_text = "切换薄荷 [Y]"
		powerup_status_text = _text("", Rect2(56, top_pad + 1.0, rect.size.x - 134.0, 18), 11, Color("ffe883"), powerup_panel)
	else:
		powerup_status_text = _text("", Rect2(64, top_pad + 1.0, rect.size.x - 76.0, 18), 11, Color("ffe883"), powerup_panel)
	powerup_status_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	powerup_status_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var count := powerup_order.size()
	var gap := 8.0
	var pad := 12.0
	var avail_w := rect.size.x - pad * 2.0 - gap * float(maxi(0, count - 1))
	var btn_y := top_pad + (28.0 if tall else 22.0)
	var btn_size := minf(rect.size.y - btn_y - (20.0 if tall else 13.0), avail_w / float(maxi(1, count)))
	var start_x := (rect.size.x - (btn_size * float(count) + gap * float(maxi(0, count - 1)))) * 0.5
	for index in count:
		var kind := powerup_order[index]
		var data: Dictionary = definitions[kind]
		var btn_rect := Rect2(start_x + float(index) * (btn_size + gap), btn_y, btn_size, btn_size)
		var btn := _button("", btn_rect, func():
			close_mint_picker()
			var emit_kind := _equipped_mint if kind == "mint" and powerup_defs.has(_equipped_mint) else kind
			powerup_selected.emit(emit_kind)
		, powerup_panel)
		btn.tooltip_text = "%s [%s]" % [data.get("title", kind), data.get("hotkey", "")]
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var init_icon := str(data.get("icon", ""))
		icon.texture = load(init_icon)
		icon.set_meta("icon_path", init_icon)
		btn.add_child(icon)
		icon.position = Vector2(4, 4)
		icon.size = Vector2(btn_size - 8.0, btn_size - 8.0)
		var key_lbl := _text(str(data.get("hotkey", "")), Rect2(3, 1, 20, 16), 11, Color("ffe883"), btn)
		key_lbl.add_theme_constant_override("outline_size", 3)
		key_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.10, 0.06, 0.95))
		var cover := ColorRect.new()
		cover.color = Color(0.02, 0.06, 0.02, 0.66)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.size = Vector2(btn_size, 0.0)
		btn.add_child(cover)
		powerup_buttons[kind] = btn
		powerup_icons[kind] = icon
		powerup_covers[kind] = cover
	var timer_y := rect.size.y - (26.0 if tall else 9.0)
	powerup_timer_bg = ColorRect.new()
	powerup_timer_bg.position = Vector2(12, timer_y)
	powerup_timer_bg.size = Vector2(rect.size.x - 24, 5)
	powerup_timer_bg.color = Color(0.05, 0.08, 0.05, 0.85)
	powerup_timer_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	powerup_timer_bg.visible = false
	powerup_panel.add_child(powerup_timer_bg)
	powerup_timer_fill = ColorRect.new()
	powerup_timer_fill.position = Vector2.ZERO
	powerup_timer_fill.size = powerup_timer_bg.size
	powerup_timer_fill.color = Color("ffe883")
	powerup_timer_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	powerup_timer_bg.add_child(powerup_timer_fill)
	if not mint_order.is_empty():
		_build_mint_picker(rect)
	move_child(modal, -1)

func _build_mint_picker(anchor_rect: Rect2) -> void:
	var cols := 7
	var rows := maxi(1, ceili(float(mint_order.size()) / float(cols)))
	var cell_w := 62.0
	var cell_h := 70.0
	var h_gap := 6.0
	var v_gap := 6.0
	var pad_x := 14.0
	var header_h := 34.0
	var pad_bottom := 14.0
	var picker_w := pad_x * 2.0 + float(cols) * cell_w + float(cols - 1) * h_gap
	var picker_h := header_h + float(rows) * cell_h + float(maxi(0, rows - 1)) * v_gap + pad_bottom
	var px: float
	var py: float
	if anchor_rect.position.y > 400.0:
		px = clampf(anchor_rect.end.x - picker_w, 16.0, 1424.0 - picker_w)
		py = anchor_rect.position.y - picker_h - 6.0
	else:
		px = clampf(anchor_rect.position.x + (anchor_rect.size.x - picker_w) * 0.5, 16.0, 1424.0 - picker_w)
		py = anchor_rect.end.y + 6.0
	mint_picker_panel = _panel(Rect2(px, py, picker_w, picker_h), Color("193121"))
	mint_picker_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	mint_picker_panel.visible = false
	mint_picker_title = _text("选择薄荷 (%d)  [Y 开关 · T 施放]" % mint_order.size(), Rect2(14, 9, picker_w - 60.0, 20), 13, INK, mint_picker_panel)
	mint_picker_close_button = _button("×", Rect2(picker_w - 38.0, 7, 24, 22), close_mint_picker, mint_picker_panel)
	mint_picker_close_button.add_theme_font_size_override("font_size", 13)
	for index in mint_order.size():
		var mint_id := mint_order[index]
		var data: Dictionary = powerup_defs[mint_id]
		var col := index % cols
		var row := index / cols
		var cell_rect := Rect2(
			pad_x + float(col) * (cell_w + h_gap),
			header_h + float(row) * (cell_h + v_gap),
			cell_w,
			cell_h
		)
		var btn := _button("", cell_rect, func():
			_equipped_mint = mint_id
			close_mint_picker()
			powerup_selected.emit(mint_id)
		, mint_picker_panel)
		var full_title := str(data.get("title", mint_id))
		var desc := str(data.get("description", ""))
		btn.tooltip_text = ("%s [T]\n%s" % [full_title, desc]) if not desc.is_empty() else ("%s [T]" % full_title)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var init_icon := str(data.get("icon", ""))
		icon.texture = load(init_icon)
		icon.set_meta("icon_path", init_icon)
		btn.add_child(icon)
		icon.position = Vector2(9, 4)
		icon.size = Vector2(44, 44)
		var short_name := full_title.replace("薄荷", "")
		var lbl := _text(short_name, Rect2(2, 49, cell_w - 4.0, 17), 11, INK, btn)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cover := ColorRect.new()
		cover.color = Color(0.02, 0.06, 0.02, 0.66)
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.size = Vector2(cell_w, 0.0)
		btn.add_child(cover)
		mint_buttons[mint_id] = btn
		mint_icons[mint_id] = icon
		mint_covers[mint_id] = cover
		mint_labels[mint_id] = lbl

func toggle_mint_picker() -> void:
	if not is_instance_valid(mint_picker_panel):
		return
	mint_picker_panel.visible = not mint_picker_panel.visible
	if mint_picker_panel.visible:
		move_child(mint_picker_panel, -1)
		if is_instance_valid(modal):
			move_child(modal, -1)
	_update_mint_toggle_label()

func close_mint_picker() -> void:
	if is_instance_valid(mint_picker_panel) and mint_picker_panel.visible:
		mint_picker_panel.visible = false
		_update_mint_toggle_label()

func _update_mint_toggle_label() -> void:
	if not is_instance_valid(mint_toggle_button):
		return
	var open := is_instance_valid(mint_picker_panel) and mint_picker_panel.visible
	mint_toggle_button.text = "收起" if open else "换薄荷"
	mint_toggle_button.modulate = Color("fff3a1") if open else Color.WHITE

func _set_icon_texture(icon: TextureRect, path: String) -> void:
	if path.is_empty() or str(icon.get_meta("icon_path", "")) == path:
		return
	icon.texture = load(path)
	icon.set_meta("icon_path", path)

func refresh_powerups(snapshot: Dictionary) -> void:
	if snapshot.is_empty() or powerup_buttons.is_empty():
		return
	var selected_kind := str(snapshot.get("selected", ""))
	var active_kind := str(snapshot.get("active", ""))
	var remaining := float(snapshot.get("active_remaining", 0.0))
	var total := maxf(0.1, float(snapshot.get("active_total", 1.0)))
	var cds: Dictionary = snapshot.get("cooldowns", {})
	var snap_mint := str(snapshot.get("equipped_mint", ""))
	if not snap_mint.is_empty() and powerup_defs.has(snap_mint):
		_equipped_mint = snap_mint
	for kind: String in powerup_buttons:
		var btn: Button = powerup_buttons[kind]
		var icon: TextureRect = powerup_icons[kind]
		var cover: ColorRect = powerup_covers[kind]
		var effective_kind := _equipped_mint if kind == "mint" and powerup_defs.has(_equipped_mint) else kind
		var data: Dictionary = powerup_defs.get(effective_kind, {})
		var is_active := effective_kind == active_kind or effective_kind == selected_kind
		var icon_path := str(data.get("icon_down" if is_active else "icon", ""))
		_set_icon_texture(icon, icon_path)
		var tip_desc := str(data.get("description", ""))
		btn.tooltip_text = ("%s [%s]\n%s" % [data.get("title", effective_kind), data.get("hotkey", ""), tip_desc]) if not tip_desc.is_empty() else ("%s [%s]" % [data.get("title", effective_kind), data.get("hotkey", "")])
		btn.modulate = Color("fff3a1") if is_active else Color.WHITE
		var cd := float(cds.get(effective_kind, 0.0))
		var max_cd := maxf(0.1, float(data.get("cooldown", 6.0)))
		cover.size = Vector2(btn.size.x, btn.size.y * clampf(cd / max_cd, 0.0, 1.0))
	for mint_id: String in mint_buttons:
		var m_btn: Button = mint_buttons[mint_id]
		var m_icon: TextureRect = mint_icons[mint_id]
		var m_cover: ColorRect = mint_covers[mint_id]
		var m_data: Dictionary = powerup_defs.get(mint_id, {})
		var m_active := mint_id == active_kind or mint_id == selected_kind
		var m_equipped := mint_id == _equipped_mint
		_set_icon_texture(m_icon, str(m_data.get("icon_down" if m_active else "icon", "")))
		m_btn.modulate = Color("fff3a1") if m_active else Color("d7f79f") if m_equipped else Color.WHITE
		var m_cd := float(cds.get(mint_id, 0.0))
		var m_max_cd := maxf(0.1, float(m_data.get("cooldown", 8.0)))
		m_cover.size = Vector2(m_btn.size.x, m_btn.size.y * clampf(m_cd / m_max_cd, 0.0, 1.0))
	_update_mint_toggle_label()
	if not active_kind.is_empty() and remaining > 0.0:
		powerup_timer_bg.visible = true
		var ratio := clampf(remaining / total, 0.0, 1.0)
		powerup_timer_fill.size = Vector2(powerup_timer_bg.size.x * ratio, powerup_timer_bg.size.y)
		if powerup_defs.has(active_kind):
			powerup_timer_fill.color = Color(str(powerup_defs[active_kind].get("timer_color", "#ffe883")))
		var active_title := str(powerup_defs.get(active_kind, {}).get("title", active_kind))
		var charges := int(snapshot.get("active_charges", 0))
		powerup_status_text.text = ("%s ×%d %.1fs" % [active_title, charges, remaining]) if charges > 0 else ("%s %.1fs" % [active_title, remaining])
	elif not selected_kind.is_empty():
		powerup_timer_bg.visible = false
		var sel_def: Dictionary = powerup_defs.get(selected_kind, {})
		var hint := str(sel_def.get("hint", ""))
		if not hint.is_empty():
			powerup_status_text.text = hint
		elif bool(sel_def.get("is_mint", false)):
			powerup_status_text.text = "%s · 点击草坪" % str(sel_def.get("title", selected_kind))
		else:
			powerup_status_text.text = "点击/拖动草坪施放"
	else:
		powerup_timer_bg.visible = false
		var eq_title := str(powerup_defs.get(_equipped_mint, {}).get("title", ""))
		powerup_status_text.text = eq_title if not eq_title.is_empty() else ""

func refresh(world: LevelSession) -> void:
	var state := world.get_run_state()
	sun_value.text = str(state.sun)
	pause_button.text = "继续" if state.paused else "暂停"
	speed_button.text = "%d×" % state.speed
	ready_panel.visible = state.phase == LevelSession.Phase.READY
	notice_text.visible = not ready_panel.visible
	notice_text.text = state.notice
	wave_text.text = "第 %d / %d 波" % [maxi(1, state.wave), state.wave_count]
	kills_text.text = "击退 %02d / %02d" % [state.defeated, state.enemy_count]
	progress.max_value = state.enemy_count
	progress.value = state.defeated
	clock_text.text = "%02d:%02d" % [int(state.elapsed) / 60, int(state.elapsed) % 60]
	for kind: String in cards:
		var card: Dictionary = state.cards[kind]
		var selected: bool = state.selected == kind and not state.shovel
		cards[kind].modulate = Color("d7f79f") if selected else Color.WHITE
		if state.sun < int(card.cost):
			cards[kind].modulate *= Color(0.64, 0.64, 0.64)
		covers[kind].size = Vector2(117, 126 * float(card.cooldown) / float(card.recharge))
	shovel_button.modulate = Color("d7f79f") if state.shovel else Color.WHITE
	refresh_powerups(state.get("powerups", {}))
	var ended: bool = state.phase in [LevelSession.Phase.VICTORY, LevelSession.Phase.DEFEAT]
	modal.visible = ended or state.paused
	if modal.visible:
		modal_title.text = "草坪守住了！" if state.phase == LevelSession.Phase.VICTORY else "僵尸进屋了" if state.phase == LevelSession.Phase.DEFEAT else "休息一下"
		modal_subtitle.text = "测试关卡完成，所有僵尸已击退。" if state.phase == LevelSession.Phase.VICTORY else "试试增加射手，用坚果挡住来敌。" if state.phase == LevelSession.Phase.DEFEAT else "草坪与动画已暂停。"
		modal_action.text = "重新开始" if ended else "继续防守"

func _build_modal() -> void:
	modal = Control.new()
	modal.size = Vector2(1440, 900)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.03, 0.68)
	shade.size = modal.size
	modal.add_child(shade)
	var box := _panel(Rect2(440, 295, 560, 310), Color("1d3927"), modal)
	modal_title = _text("", Rect2(30, 25, 500, 55), 31, INK, box)
	modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_subtitle = _text("", Rect2(30, 90, 500, 36), 16, MUTED, box)
	modal_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_action = _button("", Rect2(130, 165, 300, 54), _activate_modal, box)
	modal_map_button = _button("返回地图", Rect2(130, 230, 300, 48), func(): map_requested.emit(), box)
	modal.visible = false

func _activate_modal() -> void:
	if modal_action.text == "重新开始":
		restart_requested.emit()
	else:
		pause_requested.emit()

func _panel(rect: Rect2, color: Color, parent: Node = self) -> Panel:
	var item := Panel.new()
	item.position = rect.position
	item.size = rect.size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color("6c8850")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	item.add_theme_stylebox_override("panel", style)
	parent.add_child(item)
	return item

func _text(value: String, rect: Rect2, size: int, color: Color = INK, parent: Node = self) -> Label:
	var item := Label.new()
	item.text = value
	item.position = rect.position
	item.size = rect.size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_override("font", font)
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	parent.add_child(item)
	return item

func _image(path: String, rect: Rect2, parent: Node = self) -> void:
	var item := TextureRect.new()
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.texture = load(path)
	parent.add_child(item)
	item.position = rect.position
	item.size = rect.size

func _button(value: String, rect: Rect2, action: Callable, parent: Node = self) -> Button:
	var item := Button.new()
	item.text = value
	item.position = rect.position
	item.size = rect.size
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.focus_mode = Control.FOCUS_NONE
	item.add_theme_font_override("font", font)
	item.add_theme_font_size_override("font_size", 16)
	item.add_theme_color_override("font_color", INK)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("34552b") if state != "normal" else Color("284126")
		style.border_color = Color("d5eb8c") if state != "normal" else Color("6c8850")
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		item.add_theme_stylebox_override(state, style)
	item.pressed.connect(action)
	parent.add_child(item)
	return item
