extends CharacterBody2D

signal health_changed(current: int, maximum: int)
signal defeated

@export var move_speed: float = 210.0
@export var max_health: int = 8
@export var attack_active_frames: int = 14
@export var walk_animation_fps: float = 12.0

const WALK_FRAME_SEQUENCE: Array[int] = [0, 0, 1, 1, 2, 2, 1, 1]
const WALK_BOB_SEQUENCE: Array[float] = [0.0, -1.0, -2.0, -1.0, 0.0, -1.0, -2.0, -1.0]
const HERO_BASE_SCALE := Vector2(0.2, 0.2)

@onready var hero_sprite: Sprite2D = $HeroSprite
@onready var sword_pivot: Node2D = $SwordPivot
@onready var sword_sprite: Sprite2D = $SwordPivot/Sword
@onready var attack_area: Area2D = $SwordPivot/AttackArea

var facing_direction := Vector2.DOWN
var attacking := false
var walk_time := 0.0
var health: int
var invulnerable := false


func _ready() -> void:
	_setup_input_actions()
	health = max_health
	sword_pivot.visible = false
	attack_area.monitoring = false
	health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	# Attacking no longer locks movement. This keeps combat responsive and lets
	# the player circle enemies while the sword swing is active.
	velocity = direction * move_speed
	if direction != Vector2.ZERO:
		facing_direction = direction.normalized()
		walk_time += delta
		var walk_step := int(walk_time * walk_animation_fps) % WALK_FRAME_SEQUENCE.size()
		_update_sprite(facing_direction, WALK_FRAME_SEQUENCE[walk_step])
		_update_walk_motion(walk_step)
	else:
		walk_time = 0.0
		_update_sprite(facing_direction, 1)
		_reset_walk_motion(delta)

	move_and_slide()

	if Input.is_action_just_pressed("attack") and not attacking:
		perform_attack()


func _update_sprite(direction: Vector2, frame: int) -> void:
	# The new sheet is a strict 3-column x 4-row grid. Columns are the
	# walking frames; rows are down, left, right and up.
	var direction_row := 0
	if abs(direction.x) > abs(direction.y):
		direction_row = 2 if direction.x > 0.0 else 1
	elif direction.y < 0.0:
		direction_row = 3

	hero_sprite.flip_h = false
	hero_sprite.frame_coords = Vector2i(clampi(frame, 0, 2), direction_row)


func _update_walk_motion(step: int) -> void:
	var phase: float = float(step) / float(WALK_FRAME_SEQUENCE.size()) * TAU
	hero_sprite.position.y = WALK_BOB_SEQUENCE[step]
	hero_sprite.rotation = sin(phase) * 0.025
	var squash: float = cos(phase * 2.0) * 0.004
	hero_sprite.scale = HERO_BASE_SCALE + Vector2(squash, -squash)


func _reset_walk_motion(delta: float) -> void:
	var blend: float = minf(delta * 16.0, 1.0)
	hero_sprite.position = hero_sprite.position.lerp(Vector2.ZERO, blend)
	hero_sprite.rotation = lerp_angle(hero_sprite.rotation, 0.0, blend)
	hero_sprite.scale = hero_sprite.scale.lerp(HERO_BASE_SCALE, blend)


func perform_attack() -> void:
	attacking = true

	var base_angle := facing_direction.angle()
	sword_pivot.rotation = base_angle - 1.0
	sword_pivot.visible = true
	attack_area.monitoring = true

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(sword_pivot, "rotation", base_angle + 1.0, 0.30)

	# Keep the hitbox active across several physics frames. A target can only be
	# damaged once per swing, even if player and enemy are both moving.
	var hit_targets: Array[Node] = []
	for _frame in attack_active_frames:
		await get_tree().physics_frame
		for body in attack_area.get_overlapping_bodies():
			if body.has_method("take_damage") and body not in hit_targets:
				hit_targets.append(body)
				body.take_damage(1)

	await tween.finished
	attack_area.monitoring = false
	sword_pivot.visible = false
	await get_tree().create_timer(0.08).timeout
	attacking = false


func take_damage(amount: int) -> void:
	if invulnerable or health <= 0:
		return

	health = max(health - amount, 0)
	health_changed.emit(health, max_health)
	invulnerable = true

	var tween := create_tween()
	tween.tween_property(hero_sprite, "modulate", Color(1.0, 0.3, 0.3), 0.08)
	tween.tween_property(hero_sprite, "modulate", Color.WHITE, 0.12)

	if health == 0:
		attacking = true
		velocity = Vector2.ZERO
		defeated.emit()
		return

	await get_tree().create_timer(0.65).timeout
	invulnerable = false


func reset_for_floor(spawn_position: Vector2, restore_health: bool = false) -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	attacking = false
	invulnerable = false
	hero_sprite.modulate = Color.WHITE
	hero_sprite.position = Vector2.ZERO
	hero_sprite.rotation = 0.0
	hero_sprite.scale = HERO_BASE_SCALE
	if restore_health:
		health = max_health
	health_changed.emit(health, max_health)


func _setup_input_actions() -> void:
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("move_up", [KEY_W, KEY_UP])
	_add_keys("move_down", [KEY_S, KEY_DOWN])
	_add_keys("attack", [KEY_J, KEY_SPACE])


func _add_keys(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)

	for key_code in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key_code
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
