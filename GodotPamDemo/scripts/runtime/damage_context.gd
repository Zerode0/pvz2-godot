class_name DamageContext
extends RefCounted
## Per-hit meaning; damage rules and presentation selection remain separate.

const NORMAL: StringName = &"normal"
const FIRE: StringName = &"fire"
const EXPLOSION: StringName = &"explosion"
const ELECTRIC: StringName = &"electric"
const ICE: StringName = &"ice"
const CRUSH: StringName = &"crush"
const SWALLOW: StringName = &"swallow"

var damage_type: StringName = NORMAL
var source_id: StringName = &""
## Optional presentation override, e.g. ash. Empty selects by damage_type.
var death_style: StringName = &""

static func create(type: StringName = NORMAL, source: StringName = &"", style: StringName = &"") -> DamageContext:
	var context := DamageContext.new()
	context.damage_type = type if not type.is_empty() else NORMAL
	context.source_id = source
	context.death_style = style
	return context

static func from_data(data: Dictionary, source: StringName = &"") -> DamageContext:
	return create(StringName(str(data.get("damage_type", NORMAL))), source,
		StringName(str(data.get("death_style", ""))))

func snapshot() -> DamageContext:
	return create(damage_type, source_id, death_style)
