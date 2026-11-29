extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const ENEMY_SCRIPT: Script = preload("res://scripts/enemy.gd")
const HUD_SCRIPT: Script = preload("res://scripts/mobile_controls.gd")

var player
var hud: Control

func _ready() -> void:
    _make_environment()
    _load_playable_map()
    _add_cover_props()
    _spawn_player()
    _spawn_enemies()
    _create_hud()

func _make_environment() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.32, 0.43, 0.55)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.62, 0.72)
    env.ambient_light_energy = 0.75
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    world.environment = env
    add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.0
    sun.shadow_enabled = false
    add_child(sun)

func _load_playable_map() -> void:
    var packed := load("res://assets/maps/tactical-hill-town.glb") as PackedScene
    if packed:
        var map_root := packed.instantiate()
        map_root.name = "ArcticStationFPS"
        # The source level is 33.25 x 22 m; enlarge it to a medium-sized combat area.
        map_root.scale = Vector3.ONE * 1.5
        add_child(map_root)
        _prepare_map_meshes(map_root)
        _create_map_collisions(map_root)
    else:
        _make_fallback_arena()

func _prepare_map_meshes(node: Node) -> void:
    if node is MeshInstance3D:
        var mesh_instance := node as MeshInstance3D
        mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for child in node.get_children():
        _prepare_map_meshes(child)

func _create_map_collisions(node: Node) -> void:
    if node is MeshInstance3D:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh and mesh_instance.mesh.get_surface_count() > 0:
            # Skip tiny decorative details; they do not need physics collision on mobile.
            var bounds := mesh_instance.mesh.get_aabb().size
            var largest_axis := maxf(bounds.x, maxf(bounds.y, bounds.z))
            if largest_axis >= 0.65:
                var shape := mesh_instance.mesh.create_trimesh_shape()
                if shape:
                    var body := StaticBody3D.new()
                    body.name = "MapCollision_" + mesh_instance.name
                    body.collision_layer = 1
                    body.collision_mask = 1
                    add_child(body)
                    body.global_transform = mesh_instance.global_transform
                    var collision := CollisionShape3D.new()
                    collision.shape = shape
                    body.add_child(collision)
    for child in node.get_children():
        _create_map_collisions(child)

func _make_fallback_arena() -> void:
    _add_box("FallbackGround", Vector3(0, -0.3, 0), Vector3(60, 0.6, 60), Color(0.24, 0.29, 0.25))
    _add_box("FallbackWallNorth", Vector3(0, 2, -30), Vector3(60, 4, 0.5), Color(0.35, 0.38, 0.4))
    _add_box("FallbackWallSouth", Vector3(0, 2, 30), Vector3(60, 4, 0.5), Color(0.35, 0.38, 0.4))

func _add_cover_props() -> void:
    _add_box("CombatCoverA", Vector3(-4, 0.7, 2), Vector3(2.4, 1.4, 1.2), Color(0.32, 0.36, 0.34))
    _add_box("CombatCoverB", Vector3(3.5, 0.8, -3), Vector3(2.0, 1.6, 1.4), Color(0.38, 0.31, 0.22))
    _add_box("CombatCoverC", Vector3(0, 0.5, -7), Vector3(3.2, 1.0, 1.1), Color(0.28, 0.32, 0.34))

func _add_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = label
    body.position = pos
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    mesh_instance.material_override = material
    mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    body.add_child(mesh_instance)
    add_child(body)

func _spawn_player() -> void:
    player = PLAYER_SCENE.instantiate() as CharacterBody3D
    player.name = "Player"
    player.add_to_group("player")
    player.position = Vector3(0.0, 2.0, 14.0)
    add_child(player)

func _spawn_enemies() -> void:
    # Three bots keep the first mobile prototype responsive.
    var enemy_positions := [
        Vector3(-16.0, 2.0, -10.0),
        Vector3(16.0, 2.0, -10.0),
        Vector3(0.0, 2.0, -14.0)
    ]
    for i in range(enemy_positions.size()):
        _create_enemy(enemy_positions[i], i % 2 == 0)

func _create_enemy(pos: Vector3, counter_terrorist: bool) -> void:
    var enemy := CharacterBody3D.new()
    enemy.name = "Enemy_%s" % str(get_child_count())
    enemy.set_script(ENEMY_SCRIPT)
    enemy.position = pos
    enemy.floor_max_angle = deg_to_rad(45.0)
    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.38
    capsule.height = 1.8
    collision.shape = capsule
    collision.position.y = 0.9
    enemy.add_child(collision)

    var model_path := "res://assets/characters/counter-terrorist.glb" if counter_terrorist else "res://assets/characters/terrorist.glb"
    var model_scene := load(model_path) as PackedScene
    if model_scene:
        var model := model_scene.instantiate() as Node3D
        model.scale = Vector3.ONE
        enemy.add_child(model)
        _prepare_map_meshes(model)
    else:
        var visual := MeshInstance3D.new()
        var capsule_mesh := CapsuleMesh.new()
        capsule_mesh.radius = 0.38
        capsule_mesh.height = 1.8
        visual.mesh = capsule_mesh
        enemy.add_child(visual)
    add_child(enemy)

func _create_hud() -> void:
    var layer := CanvasLayer.new()
    layer.name = "MobileHUDLayer"
    add_child(layer)
    hud = Control.new()
    hud.name = "MobileHUD"
    hud.set_script(HUD_SCRIPT)
    layer.add_child(hud)
    player.set_mobile_controls(hud)
