class_name SandboxUIStyle
extends RefCounted
## Original UI textures shared by the catalog palette and sandbox HUD.

const ROOT := "res://assets/ui/sandbox/"
const INK := Color("443a29")
const MUTED := Color("74664b")

static func texture_style(file: String, border := 16.0, tint := Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load(ROOT + file)
	style.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, border)
		style.set_content_margin(side, 0.0)
	return style

static func paper() -> StyleBoxTexture:
	return texture_style("paper_panel.png", 22.0)

static func button(button: Button, brown := false) -> void:
	var base := "button_brown" if brown else "button_green"
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var file := base + ("_down.png" if state == "pressed" else ".png")
		var tint := Color("e1dbca") if state == "disabled" else Color("fff8c4") if state == "hover" else Color.WHITE
		button.add_theme_stylebox_override(state, texture_style(file, 7.0, tint))
	button.add_theme_color_override("font_color", Color("fff7db"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color("b7b49e"))
	button.add_theme_color_override("font_outline_color", Color("324319"))
	button.add_theme_constant_override("outline_size", 2)

static func card(card_button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var tint := Color("fff1c5") if state in ["hover", "pressed"] else Color.WHITE
		card_button.add_theme_stylebox_override(state, texture_style("paper_card.png", 12.0, tint))

static func palette_theme(font: Font) -> Theme:
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 14
	for type in ["Label", "CheckBox", "LineEdit", "SpinBox"]:
		theme.set_color("font_color", type, INK)
	for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(state, "CheckBox", INK)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_color("font_uneditable_color", "LineEdit", MUTED)
	for state in ["normal", "focus", "read_only"]:
		theme.set_stylebox(state, "LineEdit", texture_style("paper_card.png", 10.0))
	return theme
