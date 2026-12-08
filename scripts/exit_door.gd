extends Area2D

signal entered

@onready var label: Label = $Label
@onready var arrow: Polygon2D = $Arrow

var active := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	scale = Vector2.ZERO
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.35)
	await tween.finished
	active = true


func configure(at_top: bool, final_exit: bool) -> void:
	label.text = "离开迷宫" if final_exit else "进入下一层"
	if at_top:
		arrow.rotation = 0.0
		label.position = Vector2(-58, 34)
	else:
		arrow.rotation = PI
		label.position = Vector2(-58, -58)


func _on_body_entered(body: Node) -> void:
	if active and body.name == "Player":
		active = false
		entered.emit()
