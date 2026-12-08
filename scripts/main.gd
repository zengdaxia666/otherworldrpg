extends Node2D

const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const EXIT_DOOR_SCENE := preload("res://scenes/exit_door.tscn")
const MAX_FLOORS := 3
const WAVES_PER_FLOOR := 2
const EXPERIENCE_PER_LEVEL := 100
const HEART_TEXTURE := preload("res://assets/side_scroller/ui/icons_32/ss_ui_heart_32_v01.png")

@onready var player: CharacterBody2D = $Player
@onready var enemies: Node2D = $Enemies
@onready var exits: Node2D = $ExitDoors
@onready var hearts_container: HBoxContainer = $UI/HeartsContainer
@onready var level_label: Label = $UI/LevelLabel
@onready var experience_bar: ProgressBar = $UI/ExperienceBar
@onready var experience_label: Label = $UI/ExperienceLabel
@onready var floor_label: Label = $UI/FloorLabel
@onready var wave_label: Label = $UI/WaveLabel
@onready var material_label: Label = $UI/MaterialLabel
@onready var coin_label: Label = $UI/CoinLabel
@onready var help_panel: PanelContainer = $UI/HelpPanel
@onready var message_label: Label = $UI/MessagePanel/Message
@onready var message_panel: PanelContainer = $UI/MessagePanel
@onready var restart_button: Button = $UI/RestartButton
@onready var dungeon_background: TextureRect = $DungeonBackground

var floor_number := 1
var wave_number := 0
var level := 1
var experience := 0
var total_experience := 0
var coins := 0
var elite_materials := 0
var enemies_alive := 0
var battle_running := false
var awaiting_exit := false
var exit_at_top := true
var current_exit: Area2D

var spawn_points := [
	Vector2(145, 140), Vector2(480, 125), Vector2(815, 140),
	Vector2(145, 400), Vector2(480, 415), Vector2(815, 400)
]


func _ready() -> void:
	experience_bar.max_value = EXPERIENCE_PER_LEVEL
	experience_bar.min_value = 0
	player.health_changed.connect(_on_player_health_changed)
	player.defeated.connect(_on_player_defeated)
	restart_button.pressed.connect(_start_new_run)
	_show_tutorial_once()
	_start_new_run()


func _start_new_run() -> void:
	_clear_enemies()
	_clear_exit()
	floor_number = 1
	wave_number = 0
	level = 1
	experience = 0
	total_experience = 0
	coins = 0
	elite_materials = 0
	battle_running = true
	awaiting_exit = false
	dungeon_background.modulate = Color.WHITE
	restart_button.visible = false
	player.visible = true
	player.set_physics_process(true)
	player.reset_for_floor(Vector2(480, 300), true)
	_update_ui()
	_show_message("迷宫试炼开始\n清理房间里的所有魔物", 1.4)
	await get_tree().create_timer(1.5).timeout
	_start_next_wave()


func _start_next_wave() -> void:
	if not battle_running or awaiting_exit:
		return

	wave_number += 1
	if wave_number > WAVES_PER_FLOOR:
		_complete_floor()
		return

	var enemy_count := 2 + floor_number + wave_number
	var has_elite := wave_number == WAVES_PER_FLOOR
	_show_message("第 %d 层 · 第 %d 波%s" % [floor_number, wave_number, "\n精英怪出现！" if has_elite else ""], 1.0)

	for index in enemy_count:
		var enemy := ENEMY_SCENE.instantiate()
		enemies.add_child(enemy)
		enemy.global_position = spawn_points[index % spawn_points.size()]
		enemy.configure(player, has_elite and index == enemy_count - 1, floor_number)
		enemy.defeated.connect(_on_enemy_defeated)
		enemies_alive += 1
	_update_ui()


func _on_enemy_defeated(exp_reward: int, coin_reward: int, was_elite: bool) -> void:
	total_experience += exp_reward
	experience += exp_reward
	var leveled_up := false
	while experience >= EXPERIENCE_PER_LEVEL:
		experience -= EXPERIENCE_PER_LEVEL
		level += 1
		leveled_up = true
	coins += coin_reward
	if was_elite:
		elite_materials += 1
	enemies_alive -= 1
	_update_ui()
	if leveled_up:
		_show_message("升级！\n勇者等级提升至 Lv.%d" % level, 1.1)
	if enemies_alive == 0 and battle_running:
		_show_message("波次完成！", 0.7)
		await get_tree().create_timer(0.9).timeout
		_start_next_wave()


func _complete_floor() -> void:
	awaiting_exit = true
	exit_at_top = floor_number % 2 == 1
	current_exit = EXIT_DOOR_SCENE.instantiate()
	exits.add_child(current_exit)
	current_exit.global_position = Vector2(480, 108) if exit_at_top else Vector2(480, 432)
	current_exit.configure(exit_at_top, floor_number >= MAX_FLOORS)
	current_exit.entered.connect(_on_exit_entered)
	_update_ui()
	var direction_text := "正上方" if exit_at_top else "正下方"
	var action_text := "离开迷宫" if floor_number >= MAX_FLOORS else "进入下一层"
	_show_message("第 %d 层已清理！\n前往%s的门%s" % [floor_number, direction_text, action_text], 2.0)


func _on_exit_entered() -> void:
	if not awaiting_exit or not battle_running:
		return
	awaiting_exit = false
	if is_instance_valid(current_exit):
		current_exit.queue_free()
	current_exit = null

	if floor_number >= MAX_FLOORS:
		_finish_dungeon()
		return

	floor_number += 1
	wave_number = 0
	dungeon_background.modulate = [Color.WHITE, Color(0.9, 0.88, 1.0), Color(1.0, 0.82, 0.76)][floor_number - 1]
	var next_spawn := Vector2(480, 405) if exit_at_top else Vector2(480, 135)
	player.reset_for_floor(next_spawn, false)
	_update_ui()
	_show_message("进入第 %d 层\n敌人变得更强了" % floor_number, 1.4)
	await get_tree().create_timer(1.5).timeout
	_start_next_wave()


func _finish_dungeon() -> void:
	battle_running = false
	player.set_physics_process(false)
	message_panel.visible = true
	message_label.text = "迷宫通关！\n等级 Lv.%d · 获得 %d 经验、%d 金币、%d 份精英素材" % [level, total_experience, coins, elite_materials]
	restart_button.text = "再次挑战"
	restart_button.visible = true


func _on_player_health_changed(current: int, maximum: int) -> void:
	_update_ui(current, maximum)


func _on_player_defeated() -> void:
	battle_running = false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	message_panel.visible = true
	message_label.text = "勇者倒下了……\n本次获得：%d 经验、%d 金币" % [total_experience, coins]
	restart_button.text = "重新挑战"
	restart_button.visible = true


func _update_ui(current_health: int = -1, maximum_health: int = -1) -> void:
	if not is_instance_valid(player):
		return
	if current_health < 0:
		current_health = player.health
		maximum_health = player.max_health
	_update_hearts(current_health, maximum_health)
	level_label.text = "Lv.%d" % level
	experience_bar.value = experience
	experience_label.text = "%d / %d" % [experience, EXPERIENCE_PER_LEVEL]
	floor_label.text = "迷宫  %d / %d 层" % [floor_number, MAX_FLOORS]
	if awaiting_exit:
		wave_label.text = "本层完成    前往出口"
	else:
		wave_label.text = "波次 %d / %d    剩余敌人 %d" % [wave_number, WAVES_PER_FLOOR, enemies_alive]
	material_label.text = "精英素材 %d" % elite_materials
	coin_label.text = "× %d" % coins


func _update_hearts(current_health: int, maximum_health: int) -> void:
	while hearts_container.get_child_count() > maximum_health:
		var extra_heart := hearts_container.get_child(hearts_container.get_child_count() - 1)
		hearts_container.remove_child(extra_heart)
		extra_heart.queue_free()
	while hearts_container.get_child_count() < maximum_health:
		var heart := TextureRect.new()
		heart.custom_minimum_size = Vector2(30, 30)
		heart.texture = HEART_TEXTURE
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hearts_container.add_child(heart)
	for index in maximum_health:
		var heart := hearts_container.get_child(index) as TextureRect
		heart.modulate = Color.WHITE if index < current_health else Color(0.28, 0.16, 0.18, 0.72)


func _show_tutorial_once() -> void:
	help_panel.visible = true
	await get_tree().create_timer(5.0).timeout
	help_panel.visible = false


func _show_message(text: String, seconds: float) -> void:
	message_panel.visible = true
	message_label.text = text
	var token := message_label.text
	await get_tree().create_timer(seconds).timeout
	if message_label.text == token and battle_running:
		message_panel.visible = false


func _clear_enemies() -> void:
	for child in enemies.get_children():
		child.queue_free()
	enemies_alive = 0


func _clear_exit() -> void:
	for child in exits.get_children():
		child.queue_free()
	current_exit = null
