extends CharacterBody2D

signal died

enum State { IDLE, CHASE, ATTACK }

@export_group("Stats")
@export var max_hp: int = 100
@export var move_speed: float = 80.0
@export var attack_damage: int = 15
@export var attack_range: float = 40.0
@export var attack_cooldown: float = 1.0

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


func _ready() -> void:
	current_hp = max_hp
	health_bar.max_value = max_hp
	health_bar.value = current_hp

	# Simpan posisi awal AttackArea agar bisa ikut berbalik arah tanpa membalik HealthBar
	initial_attack_x = abs(attack_area.position.x)

	attack_shape.disabled = true
	attack_area.monitoring = false

	# Sambungkan signal otomatis
	if not detection_area.body_entered.is_connected(_on_detection_body_entered):
		detection_area.body_entered.connect(_on_detection_body_entered)
	if not detection_area.body_exited.is_connected(_on_detection_body_exited):
		detection_area.body_exited.connect(_on_detection_body_exited)
	if not attack_area.body_entered.is_connected(_on_attack_body_entered):
		attack_area.body_entered.connect(_on_attack_body_entered)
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
	attack_shape.set_deferred("disabled", false)
	attack_area.set_deferred("monitoring", true)

	if sprite.sprite_frames and sprite.sprite_frames.has_animation(&"attack"):
		sprite.play(&"attack")
	else:
		# Fallback jika belum ada animasi "attack"
		await get_tree().create_timer(0.3).timeout
		_finish_attack()


func _finish_attack() -> void:
	is_attacking = false
	attack_shape.set_deferred("disabled", true)
	attack_area.set_deferred("monitoring", false)

	await get_tree().create_timer(attack_cooldown).timeout
	can_attack = true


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
	if body.is_in_group("player"):
		print("Enemy HIT Player! Damage: ", attack_damage)
		if body.has_method("take_damage"):
			body.take_damage(attack_damage)


func _play_anim(anim_name: StringName) -> void:
	if sprite.sprite_frames and sprite.sprite_frames.has_animation(anim_name):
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
