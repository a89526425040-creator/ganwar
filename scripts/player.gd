extends CharacterBody3D

@export var walk_speed: float = 5.2
@export var sprint_speed: float = 7.4
@export var jump_velocity: float = 5.0
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0025
@export var max_health: int = 100
@export var magazine_size: int = 30
@export var respawn_protection_seconds: float = 2.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var replicator: FusionSharedReplicator = $FusionSharedReplicator

var mobile_controls: Node
var look_pitch := 0.0
var health := 100
var ammo := 30
var reserve_ammo := 120
var kills := 0
var fire_cooldown := 0.0
var reload_time := 0.0
var is_reloading := false
var muzzle_time := 0.0
var spawn_protection := 0.0
var weapon_root: Node3D
var remote_weapon_root: Node3D
var muzzle_light: OmniLight3D
var last_hud_state := ""
var is_local_player := false
var remote_visual: Node3D
var remote_animation_player: AnimationPlayer
var remote_idle_animation := ""
var remote_walk_animation := ""
var remote_run_animation := ""
var remote_last_position := Vector3.ZERO
var remote_animation_state := ""

func _ready() -> void:
    add_to_group("network_players")
    is_local_player = replicator.has_authority()
    collision_layer = 2
    collision_mask = 1 if is_local_player else 0
    if is_local_player:
        health = max_health
        ammo = magazine_size
        spawn_protection = respawn_protection_seconds
        camera.current = true
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
        _create_weapon()
        _update_hud()
    else:
        camera.current = false
        _create_remote_character()

func _process(delta: float) -> void:
    if is_local_player or remote_visual == null or remote_animation_player == null:
        return
    if delta <= 0.0:
        return
    var frame_delta := global_position - remote_last_position
    remote_last_position = global_position
    var horizontal_speed := Vector2(frame_delta.x, frame_delta.z).length() / delta
    var next_state := "idle"
    if horizontal_speed > 0.35:
        next_state = "run" if horizontal_speed >= 5.9 else "walk"
    _play_remote_animation(next_state)

func set_mobile_controls(controls: Node) -> void:
    mobile_controls = controls

func _create_remote_character() -> void:
    var packed := load("res://assets/characters/counter-terrorist.glb") as PackedScene
    if packed == null:
        push_warning("GunWar: counter-terrorist.glb could not be loaded.")
        return
    remote_visual = packed.instantiate() as Node3D
    if remote_visual == null:
        push_warning("GunWar: character scene root is not Node3D.")
        return
    remote_visual.name = "RemoteSoldierVisual"
    remote_visual.scale = Vector3.ONE
    remote_visual.rotation_degrees.y = 180.0
    add_child(remote_visual)
    _attach_remote_weapon()
    remote_last_position = global_position
    remote_animation_player = _find_animation_player(remote_visual)
    if remote_animation_player == null:
        push_warning("GunWar: no AnimationPlayer found in the character GLB.")
        return
    remote_idle_animation = _find_animation_name(["idle", "stand"])
    remote_walk_animation = _find_animation_name(["walk", "walking"])
    remote_run_animation = _find_animation_name(["run", "running", "sprint"])
    if remote_idle_animation.is_empty():
        push_warning("GunWar: Idle animation was not found. Available: %s" % [remote_animation_player.get_animation_list()])
    _play_remote_animation("idle")

func _find_animation_player(node: Node) -> AnimationPlayer:
    if node is AnimationPlayer:
        return node as AnimationPlayer
    for child in node.get_children():
        var found := _find_animation_player(child)
        if found != null:
            return found
    return null

func _find_animation_name(keywords: Array[String]) -> String:
    if remote_animation_player == null:
        return ""
    for animation_name in remote_animation_player.get_animation_list():
        var normalized := animation_name.to_lower()
        for keyword in keywords:
            if normalized.contains(keyword):
                return animation_name
    return ""

func _play_remote_animation(state: String) -> void:
    if remote_animation_player == null or state == remote_animation_state:
        return
    var animation_name := remote_idle_animation
    if state == "walk" and not remote_walk_animation.is_empty():
        animation_name = remote_walk_animation
    elif state == "run" and not remote_run_animation.is_empty():
        animation_name = remote_run_animation
    if animation_name.is_empty():
        return
    remote_animation_state = state
    if remote_animation_player.current_animation != animation_name or not remote_animation_player.is_playing():
        remote_animation_player.play(animation_name, 0.18)

func _unhandled_input(event: InputEvent) -> void:
    if not is_local_player:
        return
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _apply_look(event.relative)
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    elif event is InputEventKey and event.pressed:
        if event.keycode == KEY_ESCAPE:
            Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
        elif event.keycode == KEY_R:
            _start_reload()

func _physics_process(delta: float) -> void:
    if not is_local_player:
        return
    spawn_protection = maxf(0.0, spawn_protection - delta)
    fire_cooldown = maxf(0.0, fire_cooldown - delta)
    reload_time = maxf(0.0, reload_time - delta)
    muzzle_time = maxf(0.0, muzzle_time - delta)
    if muzzle_light:
        muzzle_light.visible = muzzle_time > 0.0

    var move_input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    if mobile_controls:
        move_input = (move_input + mobile_controls.move_vector).limit_length(1.0)
        var touch_look: Vector2 = mobile_controls.consume_look_delta()
        if touch_look.length_squared() > 0.0:
            _apply_look(touch_look)
        if mobile_controls.jump_pressed and is_on_floor():
            velocity.y = jump_velocity
        if mobile_controls.reload_pressed:
            _start_reload()

    var sprinting := Input.is_key_pressed(KEY_SHIFT)
    if mobile_controls:
        sprinting = sprinting or mobile_controls.sprint_pressed
    var speed := sprint_speed if sprinting else walk_speed
    var direction := (global_transform.basis * Vector3(move_input.x, 0.0, move_input.y)).normalized()

    if not is_on_floor():
        velocity.y -= gravity * delta
    elif Input.is_action_just_pressed("jump") or (mobile_controls and mobile_controls.jump_pressed):
        velocity.y = jump_velocity

    velocity.x = direction.x * speed
    velocity.z = direction.z * speed
    move_and_slide()

    var firing := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
    if mobile_controls:
        firing = firing or mobile_controls.fire_pressed
    if firing:
        _fire()
    _update_hud()

func _apply_look(delta_pixels: Vector2) -> void:
    rotate_y(-delta_pixels.x * mouse_sensitivity)
    look_pitch = clampf(look_pitch - delta_pixels.y * mouse_sensitivity, deg_to_rad(-84.0), deg_to_rad(84.0))
    head.rotation.x = look_pitch

func _create_weapon() -> void:
    weapon_root = Node3D.new()
    weapon_root.name = "FirstPersonWeapon"
    weapon_root.position = Vector3(0.22, -0.18, -0.48)
    weapon_root.rotation_degrees = Vector3(0.0, 180.0, 0.0)
    camera.add_child(weapon_root)

    var packed := load("res://assets/weapons/assault-rifle.glb") as PackedScene
    if packed:
        var rifle := packed.instantiate() as Node3D
        rifle.scale = Vector3.ONE * 0.25
        weapon_root.add_child(rifle)
    else:
        _create_fallback_rifle()

    muzzle_light = OmniLight3D.new()
    muzzle_light.light_color = Color(1.0, 0.72, 0.28)
    muzzle_light.light_energy = 2.0
    muzzle_light.omni_range = 2.0
    muzzle_light.position = Vector3(0.0, 0.0, -0.55)
    muzzle_light.visible = false
    weapon_root.add_child(muzzle_light)

func _attach_remote_weapon() -> void:
    var packed := load("res://assets/weapons/assault-rifle.glb") as PackedScene
    if packed == null or remote_visual == null:
        push_warning("GunWar: remote rifle model could not be loaded.")
        return
    var rifle := packed.instantiate() as Node3D
    if rifle == null:
        push_warning("GunWar: remote rifle root is not Node3D.")
        return
    rifle.name = "RemoteAssaultRifle"
    rifle.scale = Vector3.ONE * 0.42

    var skeleton := _find_skeleton(remote_visual)
    if skeleton != null:
        var hand_bone := _find_right_hand_bone(skeleton)
        if hand_bone >= 0:
            var attachment := BoneAttachment3D.new()
            attachment.name = "RightHandWeaponAttachment"
            attachment.bone_name = skeleton.get_bone_name(hand_bone)
            skeleton.add_child(attachment)
            attachment.add_child(rifle)
            rifle.position = Vector3(0.02, 0.0, -0.04)
            rifle.rotation_degrees = Vector3(0.0, 180.0, 0.0)
            remote_weapon_root = attachment
            return

    # Fallback: keep the rifle visible in front of the soldier if the imported
    # skeleton does not expose a recognizable right-hand bone.
    remote_weapon_root = Node3D.new()
    remote_weapon_root.name = "RemoteWeaponFallback"
    remote_weapon_root.position = Vector3(0.28, 1.05, -0.18)
    remote_weapon_root.rotation_degrees = Vector3(0.0, 180.0, 0.0)
    remote_visual.add_child(remote_weapon_root)
    remote_weapon_root.add_child(rifle)

func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node as Skeleton3D
    for child in node.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found
    return null

func _find_right_hand_bone(skeleton: Skeleton3D) -> int:
    for bone_index in range(skeleton.get_bone_count()):
        var bone_name := skeleton.get_bone_name(bone_index).to_lower().replace("-", "_").replace(" ", "_")
        var is_right := bone_name.contains("right") or bone_name.contains("hand_r") or bone_name.contains("r_hand") or bone_name.ends_with("_r")
        var is_hand := bone_name.contains("hand") or bone_name.contains("wrist")
        if is_right and is_hand:
            return bone_index
    return -1

func _create_fallback_rifle() -> void:
    var body := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.10, 0.11, 0.58)
    body.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.12, 0.14, 0.13)
    body.material_override = material
    weapon_root.add_child(body)

func _fire() -> void:
    if fire_cooldown > 0.0 or is_reloading:
        return
    if ammo <= 0:
        _start_reload()
        return
    ammo -= 1
    fire_cooldown = 0.105
    muzzle_time = 0.045
    weapon_root.position.z = -0.37
    var tween := create_tween()
    tween.tween_property(weapon_root, "position:z", -0.42, 0.07)

    var origin := camera.global_position
    var end := origin + (-camera.global_transform.basis.z * 120.0)
    var query := PhysicsRayQueryParameters3D.create(origin, end)
    query.exclude = [get_rid()]
    query.collision_mask = 3
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        var target: Object = hit.get("collider")
        if target and target.has_method("request_network_damage"):
            target.call("request_network_damage", 34, Fusion.get_local_player_id())
    _update_hud()

func request_network_damage(amount: int, attacker_id: int) -> void:
    if amount <= 0:
        return
    Fusion.rpc(_apply_network_damage, amount, attacker_id)

@rpc("any_peer", "call_local")
func _apply_network_damage(amount: int, attacker_id: int) -> void:
    if health <= 0:
        return
    health = maxi(0, health - amount)
    if health == 0:
        if attacker_id == Fusion.get_local_player_id():
            for candidate in get_tree().get_nodes_in_group("network_players"):
                if candidate is CharacterBody3D and candidate.is_local_player:
                    candidate.kills += 1
                    candidate._update_hud()
        health = max_health
        global_position = Vector3(randf_range(-5.0, 5.0), 2.0, randf_range(9.0, 15.0))
        velocity = Vector3.ZERO
        spawn_protection = respawn_protection_seconds
    _update_hud()

func _start_reload() -> void:
    if is_reloading or ammo >= magazine_size or reserve_ammo <= 0:
        return
    is_reloading = true
    reload_time = 1.65
    await get_tree().create_timer(1.65).timeout
    if not is_inside_tree():
        return
    var needed := magazine_size - ammo
    var loaded := mini(needed, reserve_ammo)
    ammo += loaded
    reserve_ammo -= loaded
    reload_time = 0.0
    is_reloading = false
    _update_hud()

func _update_hud() -> void:
    if not is_local_player:
        return
    var state := "%d:%d:%d:%d" % [health, ammo, reserve_ammo, kills]
    if state == last_hud_state:
        return
    last_hud_state = state
    var active_hud := get_tree().get_first_node_in_group("mobile_hud")
    if active_hud:
        active_hud.call("set_status", health, ammo, reserve_ammo, kills)
