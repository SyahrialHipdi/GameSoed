extends CharacterBody2D

signal hit_landed(target: Node2D, damage: int)
signal hp_changed(current_hp: int, max_hp: int)
signal died

@export_group("Movement")
@export var speed: float = 150.0
@export var jump_velocity: float = -300.0

@export var max_hp: int = 4
@export var death_menu_delay: float = 0.5
@export var game_over_menu_scene: PackedScene
@export var health_hud_scene: PackedScene

@export_group("Combat")
@export var attack_damage: int = 25
@export var use_active_frames: bool = false
@export var hitbox_start_frame: int = 1
@export var hitbox_end_frame: int = 3

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite_container: Node2D = $SpriteContainer

@onready var walking: AnimatedSprite2D = $SpriteContainer/Walking
@onready var idle: AnimatedSprite2D = $SpriteContainer/Idle
@onready var attack_sprite: AnimatedSprite2D = $SpriteContainer/Attack
@onready var jump_sprite: AnimatedSprite2D = $SpriteContainer/Jump
@onready var running: AnimatedSprite2D = $SpriteContainer/Running
@onready var attack_effect: AnimatedSprite2D = $SpriteContainer/AttackEffect

# Sesuaikan path ini jika Hitbox tidak ada di dalam SpriteContainer
@onready var hitbox: Area2D = $SpriteContainer/Hitbox
@onready var hitbox_shape: CollisionShape2D = $SpriteContainer/Hitbox/CollisionShape2D

var already_hit: Array[Node] = []
var is_attacking: bool = false
var is_dead: bool = false
var current_sprite: AnimatedSprite2D = null
var _game_over_instance: Node = null
var _health_hud_instance: Node = null

var current_hp: int = 4


func _ready() -> void:
	current_hp = max_hp
	add_to_group("player")
	_setup_health_hud()

	attack_effect.visible = false
	attack_effect.stop()

	for sprite in get_all_sprites():
		sprite.visible = false
		sprite.stop()

	# Matikan hitbox & shape sejak awal
	hitbox_shape.disabled = true
	hitbox.monitoring = false
	hitbox.monitorable = false

	# Pastikan semua signal tersambung otomatis
	if not attack_sprite.animation_finished.is_connected(_on_attack_animation_finished):
		attack_sprite.animation_finished.connect(_on_attack_animation_finished)
	if not attack_sprite.frame_changed.is_connected(_on_attack_frame_changed):
		attack_sprite.frame_changed.connect(_on_attack_frame_changed)
	if not attack_effect.animation_finished.is_connected(_on_attack_effect_animation_finished):
		attack_effect.animation_finished.connect(_on_attack_effect_animation_finished)
	if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox.body_entered.connect(_on_hitbox_body_entered)
	if not hitbox.area_entered.is_connected(_on_hitbox_area_entered):
		hitbox.area_entered.connect(_on_hitbox_area_entered)

	play_sprite(idle)


func _setup_health_hud() -> void:
	if health_hud_scene == null:
		return
	_health_hud_instance = health_hud_scene.instantiate()
	get_tree().current_scene.call_deferred("add_child", _health_hud_instance)
	if _health_hud_instance.has_method("setup_hearts"):
		_health_hud_instance.call_deferred("setup_hearts", max_hp, current_hp)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if not is_on_floor():
		velocity += get_gravity() * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var direction := Input.get_axis("move_left", "move_right")

	if direction != 0 and not is_attacking:
		var facing := -1 if direction < 0 else 1
		sprite_container.scale.x = abs(sprite_container.scale.x) * facing

	if Input.is_action_just_pressed("attack") and not is_attacking:
		attack()

	if not is_attacking:
		if not is_on_floor():
			play_sprite(jump_sprite)
		elif direction == 0:
			play_sprite(idle)
		else:
			play_sprite(running)

	if is_attacking:
		velocity.x = move_toward(velocity.x, 0, speed)
	elif direction != 0:
		velocity.x = direction * speed
	else:
		velocity.x = move_toward(velocity.x, 0, speed)

	move_and_slide()


func get_all_sprites() -> Array[AnimatedSprite2D]:
	return [walking, idle, attack_sprite, jump_sprite, running]


func play_sprite(selected_sprite: AnimatedSprite2D, anim_name: StringName = &"") -> void:
	if current_sprite == selected_sprite and anim_name == &"":
		return

	for sprite in get_all_sprites():
		sprite.visible = false
		if sprite != selected_sprite:
			sprite.stop()

	selected_sprite.visible = true
	if anim_name != &"":
		selected_sprite.play(anim_name)
	else:
		selected_sprite.play()

	current_sprite = selected_sprite


func take_damage(amount: int) -> void:
	if is_dead:
		return

	current_hp = max(current_hp - amount, 0)
	hp_changed.emit(current_hp, max_hp)
	if _health_hud_instance != null and _health_hud_instance.has_method("update_hearts"):
		_health_hud_instance.update_hearts(current_hp)

	print("Player HP tersisa: ", current_hp)
	if current_hp <= 0:
		_die()


func _die() -> void:
	if is_dead:
		return

	is_dead = true
	is_attacking = false
	velocity = Vector2.ZERO

	print("Player kalah!")
	died.emit()

	# Hilangkan collision utama & hitbox serangan
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	disable_hitbox()
	hitbox.set_deferred("monitorable", false)

	# Efek visual mati sederhana
	modulate = Color(1, 1, 1, 0.5)

	if death_menu_delay > 0.0:
		await get_tree().create_timer(death_menu_delay).timeout

	if is_inside_tree():
		_show_game_over_menu()


func _show_game_over_menu() -> void:
	if _game_over_instance != null and is_instance_valid(_game_over_instance):
		return

	if game_over_menu_scene == null:
		push_warning("game_over_menu_scene belum diisi di Inspector Player!")
		return

	_game_over_instance = game_over_menu_scene.instantiate()
	get_tree().current_scene.add_child(_game_over_instance)
	get_tree().paused = true


func attack() -> void:
	if is_dead:
		return

	is_attacking = true
	already_hit.clear()

	if not use_active_frames:
		enable_hitbox()

	play_sprite(attack_sprite, &"attack")

	attack_effect.visible = true
	attack_effect.play(&"attack_effect")


func enable_hitbox() -> void:
	hitbox_shape.set_deferred("disabled", false)
	hitbox.set_deferred("monitoring", true)


func disable_hitbox() -> void:
	hitbox_shape.set_deferred("disabled", true)
	hitbox.set_deferred("monitoring", false)
	already_hit.clear()


func _on_attack_frame_changed() -> void:
	if is_dead or not is_attacking or not use_active_frames:
		return

	if attack_sprite.frame >= hitbox_start_frame and attack_sprite.frame <= hitbox_end_frame:
		enable_hitbox()
	else:
		disable_hitbox()


func _on_attack_animation_finished() -> void:
	is_attacking = false
	disable_hitbox()

	current_sprite = null
	attack_sprite.stop()
	attack_sprite.visible = false

	attack_effect.stop()
	attack_effect.visible = false


func _on_attack_effect_animation_finished() -> void:
	attack_effect.stop()
	attack_effect.visible = false


func _on_hitbox_body_entered(body: Node2D) -> void:
	if is_dead:
		return
	_handle_hit(body)


func _on_hitbox_area_entered(area: Area2D) -> void:
	if is_dead:
		return
	_handle_hit(area)


func _handle_hit(target: Node) -> void:
	if target == self or target in already_hit:
		return

	already_hit.append(target)
	print("HIT: ", target.name, " | Kelas: ", target.get_class())

	if target.has_method("take_damage"):
		target.take_damage(attack_damage)
		hit_landed.emit(target, attack_damage)
	elif target.get_parent() and target.get_parent().has_method("take_damage"):
		target.get_parent().take_damage(attack_damage)
		hit_landed.emit(target.get_parent(), attack_damage)
