extends CharacterBody2D

signal died

enum State { IDLE, CHASE, ATTACK }

@export_group("Stats")
@export var max_hp: int = 100
@export var move_speed: float = 80.0
@export var attack_damage: int = 1
@export var attack_range: float = 40.0
@export var attack_cooldown: float = 1.0

@export_group("Combat")
# Frame ke-4 secara visual = index 3 (0-based). Ubah ke 4 jika memang mau index 4.
@export var attack_hit_frame: int = 3
@export var attack_active_window: int = 1

@export_group("Visual Scale Fix")
@export var auto_match_idle_height: bool = true
@export var idle_scale_mult: Vector2 = Vector2.ONE
@export var walk_scale_mult: Vector2 = Vector2.ONE
@export var attack_scale_mult: Vector2 = Vector2.ONE

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $DetectionArea
@onready var attack_area: Area2D = $AttackArea
@onready var attack_shape: CollisionShape2D = $AttackArea/CollisionShape2D

var current_hp: int
var current_state: State = State.IDLE
var target_player: Node2D = null
var can_attack: bool = true
var is_attacking: bool = false
var facing: int = 1
var initial_attack_x: float

var _hit_player_this_attack: bool = false
var _base_sprite_scale: Vector2 = Vector2.ONE
var _idle_ref_height: float = 0.0

func _ready() -> void:
	current_hp = max_hp
	health_bar.max_value = max_hp
	health_bar.value = current_hp

	_base_sprite_scale = sprite.scale
	_idle_ref_height = _get_anim_height(&"idle")

	initial_attack_x = abs(attack_area.position.x)

	_set_attack_hitbox_active(false)

	if not detection_area.body_entered.is_connected(_on_detection_body_entered):
		detection_area.body_entered.connect(_on_detection_body_entered)
	if not detection_area.body_exited.is_connected(_on_detection_body_exited):
		detection_area.body_exited.connect(_on_detection_body_exited)
	if not attack_area.body_entered.is_connected(_on_attack_body_entered):
		attack_area.body_entered.connect(_on_attack_body_entered)
	if not sprite.frame_changed.is_connected(_on_sprite_frame_changed):
		sprite.frame_changed.connect(_on_sprite_frame_changed)
	if not sprite.animation_finished.is_connected(_on_sprite_animation_finished):
		sprite.animation_finished.connect(_on_sprite_animation_finished)

	_play_anim(&"idle")


func _physics_process(delta: float) -> void:
	# Gravity
	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_attacking:
		velocity.x = move_toward(velocity.x, 0, move_speed)
		move_and_slide()
		return

	if target_player and is_instance_valid(target_player):
		var distance := global_position.distance_to(target_player.global_position)
		var dir_x: float = sign(target_player.global_position.x - global_position.x)

		if dir_x != 0:
			facing = int(dir_x)
			sprite.flip_h = (facing < 0)
			attack_area.position.x = initial_attack_x * facing
			attack_area.scale.x = abs(attack_area.scale.x) * facing

		if distance <= attack_range:
			current_state = State.ATTACK
			velocity.x = move_toward(velocity.x, 0, move_speed)
			if can_attack:
				_start_attack()
			else:
				_play_anim(&"idle")
		else:
			current_state = State.CHASE
			velocity.x = dir_x * move_speed
			_play_anim(&"walk")
	else:
		current_state = State.IDLE
		velocity.x = move_toward(velocity.x, 0, move_speed)
		_play_anim(&"idle")

	move_and_slide()


func _start_attack() -> void:
	can_attack = false
	is_attacking = true
	_hit_player_this_attack = false
	_set_attack_hitbox_active(false)

	if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"attack"):
		_play_anim(&"attack")
	else:
		# Fallback jika belum ada animasi "attack"
		await get_tree().create_timer(0.3).timeout
		_finish_attack()


func _on_sprite_frame_changed() -> void:
	if not is_attacking or sprite.animation != &"attack":
		return

	var active_window: int = maxi(attack_active_window, 1)
	var end_frame: int = attack_hit_frame + active_window - 1
	var in_active_window: bool = sprite.frame >= attack_hit_frame and sprite.frame <= end_frame

	_set_attack_hitbox_active(in_active_window)

	if in_active_window:
		_check_overlapping_player()


func _finish_attack() -> void:
	is_attacking = false
	_set_attack_hitbox_active(false)

	await get_tree().create_timer(attack_cooldown).timeout
	can_attack = true


func _set_attack_hitbox_active(active: bool) -> void:
	attack_shape.set_deferred("disabled", not active)
	attack_area.set_deferred("monitoring", active)


func _check_overlapping_player() -> void:
	if _hit_player_this_attack:
		return
	await get_tree().physics_frame
	if not is_attacking or _hit_player_this_attack:
		return
	for body in attack_area.get_overlapping_bodies():
		_try_damage_player(body)


func _on_sprite_animation_finished() -> void:
	if is_attacking and sprite.animation == &"attack":
		_finish_attack()


func _on_detection_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		target_player = body


func _on_detection_body_exited(body: Node2D) -> void:
	if body == target_player:
		target_player = null


func _on_attack_body_entered(body: Node2D) -> void:
	if is_attacking:
		_try_damage_player(body)


func _try_damage_player(body: Node) -> void:
	if _hit_player_this_attack:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		_hit_player_this_attack = true
		print("Enemy HIT Player! Damage: ", attack_damage)
		body.take_damage(attack_damage)


func _get_anim_height(anim_name: StringName) -> float:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim_name):
		return 0.0
	if sprite.sprite_frames.get_frame_count(anim_name) == 0:
		return 0.0
	var tex := sprite.sprite_frames.get_frame_texture(anim_name, 0)
	if tex == null:
		return 0.0
	return float(tex.get_size().y)


func _apply_anim_scale(anim_name: StringName) -> void:
	var mult := Vector2.ONE
	match anim_name:
		&"walk":
			mult = walk_scale_mult
		&"attack":
			mult = attack_scale_mult
		_:
			mult = idle_scale_mult

	var ratio := 1.0
	if auto_match_idle_height and _idle_ref_height > 0.0:
		var anim_h := _get_anim_height(anim_name)
		if anim_h > 0.0:
			ratio = _idle_ref_height / anim_h

	sprite.scale = _base_sprite_scale * ratio * mult


func _play_anim(anim_name: StringName) -> void:
	if sprite.sprite_frames and sprite.sprite_frames.has_animation(anim_name):
		_apply_anim_scale(anim_name)
		if sprite.animation != anim_name:
			sprite.play(anim_name)


func take_damage(amount: int) -> void:
	current_hp = max(current_hp - amount, 0)
	health_bar.value = current_hp
	print(name, " terkena damage: ", amount, " | Sisa HP: ", current_hp)
	_flash_hit()

	if current_hp <= 0:
		die()


func _flash_hit() -> void:
	sprite.modulate = Color(1, 0.3, 0.3)
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(sprite):
		sprite.modulate = Color(1, 1, 1)


func die() -> void:
	died.emit()
	queue_free()
