class_name VFXHelper
extends RefCounted
## Lightweight visual feedback helpers: screen shake and pixel-square particle bursts.


static func shake_control(target: Control, intensity: float = 8.0, duration: float = 0.18) -> void:
	if target == null or not is_instance_valid(target):
		return
	var origin: Vector2 = target.position
	var tw: Tween = target.create_tween()
	var steps: int = 5
	var step_dur: float = duration / float(steps)
	for i in steps:
		var decay: float = 1.0 - (float(i) / float(steps))
		var offset := Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity)) * decay
		tw.tween_property(target, "position", origin + offset, step_dur)
	tw.tween_property(target, "position", origin, step_dur)


static func spawn_pixel_burst(parent: Node, pos: Vector2, color: Color, amount: int = 16) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = 0.48
	p.spread = 180.0
	p.gravity = Vector2(0, 180)
	p.initial_velocity_min = 65.0
	p.initial_velocity_max = 175.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 7.0
	p.color = color
	p.z_index = 75
	parent.add_child(p)
	p.emitting = true

	var timer: SceneTreeTimer = parent.get_tree().create_timer(0.75)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)
