class_name FloatingText
extends Label
## Self-cleaning floating combat feedback number (damage, block, heal, status).


static func spawn(
	parent: Node,
	pos: Vector2,
	msg: String,
	color: Color = DesignTokens.TEXT_PARCHMENT,
	speed_scale: float = 1.0,
	font_size: int = 24
) -> void:
	if parent == null:
		return
	var lbl := FloatingText.new()
	lbl.text = msg
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.05, 0.95))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 80
	lbl.position = pos - Vector2(60, 16)
	lbl.custom_minimum_size = Vector2(120, 32)
	parent.add_child(lbl)

	var dur: float = 0.78 / maxf(1.0, speed_scale)
	var drift_x: float = randf_range(-18.0, 18.0)
	lbl.scale = Vector2(0.7, 0.7)

	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2(1.08, 1.08), dur * 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position", lbl.position + Vector2(drift_x, -56.0), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, dur * 0.45).set_delay(dur * 0.55)
	tw.chain().tween_callback(lbl.queue_free)
