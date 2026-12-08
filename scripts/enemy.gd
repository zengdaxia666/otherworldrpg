extends CharacterBody2D

signal defeated(experience: int, coins: int, is_elite: bool)

const SLIME_TEXTURE := preload("res://assets/enemy_slime_v1.png")
const GOBLIN_TEXTURE := preload("res://assets/enemy_goblin_elite_v1.png")

@export var move_speed: float = 72.0
@export var max_health: int = 3
@export var contact_damage: int = 1
@export var experience_reward: int = 5
@export var coin_reward: int = 3

@onready var monster_sprite: Sprite2D = $MonsterSprite
@onready var health_bar: ProgressBar = $HealthBar

var target: CharacterBody2D
var health: int
var elite := false
var attack_cooldown := 0.0
var active := true
var animation_time := 0.0


func _ready() -> void:
	monster_sprite.texture = SLIME_TEXTURE
	health = max_health
	health_bar.max_value = max_health
	health_bar.value = health
	add_to_group("enemies")


func configure(player: CharacterBody2D, make_elite: bool = false, difficulty: int = 1) -> void:
	target = player
	elite = make_elite
	move_speed += float(difficulty - 1) * 8.0
	max_health += difficulty - 1
	health = max_health
	health_bar.max_value = max_health
	health_bar.value = health
	if elite:
		max_health += 4
		health = max_health
		move_speed = 88.0
		contact_damage = 2
		experience_reward = 18
		coin_reward = 12
		scale = Vector2(1.18, 1.18)
		monster_sprite.texture = GOBLIN_TEXTURE
		monster_sprite.scale = Vector2(0.055, 0.055)
		health_bar.max_value = max_health
		health_bar.value = health


func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(target):
		velocity = Vector2.ZERO
		return

	animation_time += delta
	_update_visual_animation()
	attack_cooldown = max(attack_cooldown - delta, 0.0)
	var offset := target.global_position - global_position
	if offset.length() > 34.0:
		velocity = offset.normalized() * move_speed
		move_and_slide()
	else:
		velocity = Vector2.ZERO
		if attack_cooldown <= 0.0 and target.has_method("take_damage"):
			target.take_damage(contact_damage)
			attack_cooldown = 1.0


func _update_visual_animation() -> void:
	if elite:
		monster_sprite.position.y = sin(animation_time * 8.0) * 1.2
		monster_sprite.rotation = sin(animation_time * 6.0) * 0.025
		monster_sprite.flip_h = velocity.x < -2.0
	else:
		var bounce: float = absf(sin(animation_time * 6.5))
		monster_sprite.position.y = -bounce * 2.5
		monster_sprite.scale = Vector2(0.062 + bounce * 0.004, 0.062 - bounce * 0.004)


func take_damage(amount: int) -> void:
	if not active:
		return
	health = max(health - amount, 0)
	health_bar.value = health

	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(1.0, 0.35, 0.35), 0.06)
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)

	if health == 0:
		active = false
		collision_layer = 0
		collision_mask = 0
		defeated.emit(experience_reward, coin_reward, elite)
		var death_tween := create_tween()
		death_tween.tween_property(self, "scale", Vector2.ZERO, 0.16)
		await death_tween.finished
		queue_free()
