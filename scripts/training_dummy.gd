extends StaticBody2D

@export var max_health := 3
@onready var health := max_health
@onready var label: Label = $Label


func _ready() -> void:
	_update_label()


func take_damage(amount: int) -> void:
	health = max(health - amount, 0)
	_update_label()

	var tween := create_tween()
	modulate = Color(1.0, 0.35, 0.35)
	tween.tween_property(self, "modulate", Color.WHITE, 0.18)

	if health == 0:
		label.text = "命中！木桩将在1秒后恢复"
		await get_tree().create_timer(1.0).timeout
		health = max_health
		_update_label()


func _update_label() -> void:
	label.text = "训练木桩  HP %d/%d" % [health, max_health]

