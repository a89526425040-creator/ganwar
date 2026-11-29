extends CharacterBody3D

@export var move_speed: float = 1.8
@export var attack_distance: float = 2.25
@export var attack_damage: int = 5

var health := 100
var attack_cooldown := 1.2
var player: Node3D
var dead := false
var decision_timer := 0.0
var move_direction := Vector3.ZERO

func _ready() -> void:
    player = get_tree().get_first_node_in_group("player") as Node3D
    _play_idle_animation()

func _physics_process(delta: float) -> void:
    if dead or not is_instance_valid(player):
        return

    attack_cooldown = maxf(0.0, attack_cooldown - delta)
    decision_timer -= delta

    var to_player := player.global_position - global_position
    to_player.y = 0.0
    var distance := to_player.length()

    if decision_timer <= 0.0:
        decision_timer = 0.12
        if distance > attack_distance + 0.25:
            move_direction = to_player.normalized()
        else:
            move_direction = Vector3.ZERO

    if distance > 0.1:
        look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z), Vector3.UP)

    velocity.x = move_direction.x * move_speed
    velocity.z = move_direction.z * move_speed
    if not is_on_floor():
        velocity.y -= 18.0 * delta
    else:
        velocity.y = 0.0
    move_and_slide()

    # Damage is possible only at close range and with a clear line of sight.
    if distance <= attack_distance and attack_cooldown <= 0.0 and _can_see_player():
        if player.has_method("take_damage"):
            player.call("take_damage", attack_damage)
        attack_cooldown = 1.2

func _can_see_player() -> bool:
    var origin := global_position + Vector3.UP * 1.25
    var target := player.global_position + Vector3.UP * 1.25
    var query := PhysicsRayQueryParameters3D.create(origin, target)
    query.exclude = [get_rid()]
    query.collision_mask = 1
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    return not hit.is_empty() and hit.get("collider") == player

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
