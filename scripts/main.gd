extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")

func _ready() -> void:
    _make_environment()
    _make_test_arena()
    var player := PLAYER_SCENE.instantiate()
    player.name = "Player"
    player.position = Vector3(0, 0.15, 5)
    add_child(player)

func _make_environment() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.62, 0.72)
    env.ambient_light_energy = 0.65
    world.environment = env
    add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.2
    add_child(sun)

func _make_test_arena() -> void:
    _add_box("Ground", Vector3(0, -0.25, 0), Vector3(32, 0.5, 32), Color(0.24, 0.29, 0.25))
    _add_box("NorthWall", Vector3(0, 2, -16), Vector3(32, 4, 0.5), Color(0.35, 0.38, 0.4))
    _add_box("SouthWall", Vector3(0, 2, 16), Vector3(32, 4, 0.5), Color(0.35, 0.38, 0.4))
    _add_box("WestWall", Vector3(-16, 2, 0), Vector3(0.5, 4, 32), Color(0.35, 0.38, 0.4))
    _add_box("EastWall", Vector3(16, 2, 0), Vector3(0.5, 4, 32), Color(0.35, 0.38, 0.4))
    _add_box("LowStep", Vector3(-4, 0.35, 0), Vector3(2.2, 0.7, 2.2), Color(0.55, 0.48, 0.34))
    _add_box("MediumBlock", Vector3(0, 0.65, -2), Vector3(2.4, 1.3, 2.4), Color(0.42, 0.46, 0.5))
    _add_box("HighCrate", Vector3(4, 1.0, 0), Vector3(2.2, 2.0, 2.2), Color(0.48, 0.35, 0.24))
    _add_ramp(Vector3(7, 0.55, -5), Vector3(3.0, 1.1, 5.0), -12.0)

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
    body.add_child(mesh_instance)
    add_child(body)

func _add_ramp(pos: Vector3, size: Vector3, angle: float) -> void:
    var body := StaticBody3D.new()
    body.name = "Ramp"
    body.position = pos
    body.rotation_degrees.x = angle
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
    material.albedo_color = Color(0.32, 0.38, 0.34)
    mesh_instance.material_override = material
    body.add_child(mesh_instance)
    add_child(body)
