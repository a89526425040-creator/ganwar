extends CharacterBody3D

@export var move_speed: float = 2.15
@export var attack_distance: float = 18.0
@export var attack_damage: int = 8

var health := 100
var attack_cooldown := 0.8
var player: Node3D
var dead := false

func _ready() -> void:
    player = get_tree().get_first_node_in_group("player") as Node3D
    _play_idle_animation()

func _physics_process(delta: float) -> void:
    if dead or not is_instance_valid(player):
        return
    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    var to_player := player.global_position - global_position
    to_player.y = 0.0
    var distance := to_player.length()
    if distance > 0.1:
        look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)
    if distance > 2.4:
        var direction := to_player.normalized()
        velocity.x = direction.x * move_speed
        velocity.z = direction.z * move_speed
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed)
        velocity.z = move_toward(velocity.z, 0.0, move_speed)
    if not is_on_floor():
        velocity.y -= 18.0 * delta
    move_and_slide()
    if distance <= attack_distance and attack_cooldown <= 0.0:
        if player.has_method("take_damage"):
            player.call("take_damage", attack_damage)
        attack_cooldown = 1.15

func take_damage(amount: int) -> void:
    if dead:
        return
    health -= amount
    if health <= 0:
        dead = true
        queue_free()

func is_dead() -> bool:
    return dead

func _play_idle_animation() -> void:
    var animation_player := _find_animation_player(self)
    if animation_player:
        var names := animation_player.get_animation_list()
        for candidate in ["Idle", "idle", "Armature|Idle", "mixamo.com"]:
            if names.has(candidate):
                animation_player.play(candidate)
                return

func _find_animation_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node as AnimationPlayer
    for child in node.get_children():
        var found := _find_animation_player(child)
        if found:
            return found
    return null
