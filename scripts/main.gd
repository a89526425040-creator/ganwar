extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const HUD_SCRIPT: Script = preload("res://scripts/mobile_controls.gd")

var spawner: FusionSpawner
var lobby_root: Control
var status_label: Label
var nickname_edit: LineEdit
var room_edit: LineEdit
var pending_room_code := ""
var pending_nickname := "Player"
var hud: Control
var local_player: CharacterBody3D
var connection_attempt := 0
var connection_stage := "lobby_ready"
var last_photon_status := 0

func _ready() -> void:
    _make_environment()
    _load_playable_map()
    _add_cover_props()
    _create_network_spawner()
    _create_lobby_ui()
    if not Fusion.room_joined.is_connected(_on_room_joined):
        Fusion.room_joined.connect(_on_room_joined)
    if not Fusion.connected_to_photon.is_connected(_on_connected_to_photon):
        Fusion.connected_to_photon.connect(_on_connected_to_photon)
    if not Fusion.connection_failed.is_connected(_on_connection_failed):
        Fusion.connection_failed.connect(_on_connection_failed)
    if not Fusion.connection_status_changed.is_connected(_on_connection_status_changed):
        Fusion.connection_status_changed.connect(_on_connection_status_changed)

func _create_network_spawner() -> void:
    spawner = FusionSpawner.new()
    spawner.name = "FusionSpawner"
    add_child(spawner)
    spawner.add_spawnable_scene(PLAYER_SCENE)

func _create_lobby_ui() -> void:
    lobby_root = Control.new()
    lobby_root.name = "NetworkLobby"
    lobby_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    lobby_root.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(lobby_root)

    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.025, 0.04, 0.06, 0.88)
    lobby_root.add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    lobby_root.add_child(center)

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(430, 0)
    center.add_child(panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 28)
    margin.add_theme_constant_override("margin_right", 28)
    margin.add_theme_constant_override("margin_top", 24)
    margin.add_theme_constant_override("margin_bottom", 24)
    panel.add_child(margin)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 12)
    margin.add_child(column)

    var title := Label.new()
    title.text = "GUNWAR"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 38)
    column.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "ONLINE FPS  •  PHOTON CLOUD"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 14)
    column.add_child(subtitle)

    var nick_label := Label.new()
    nick_label.text = "Имя игрока"
    column.add_child(nick_label)
    nickname_edit = LineEdit.new()
    nickname_edit.placeholder_text = "Введите имя"
    nickname_edit.text = "Player%d" % randi_range(100, 999)
    column.add_child(nickname_edit)

    var create_button := Button.new()
    create_button.text = "СОЗДАТЬ КОМНАТУ"
    create_button.custom_minimum_size.y = 54
    create_button.pressed.connect(_on_create_room_pressed)
    column.add_child(create_button)

    var separator := HSeparator.new()
    column.add_child(separator)

    var room_label := Label.new()
    room_label.text = "Код комнаты для подключения"
    column.add_child(room_label)
    room_edit = LineEdit.new()
    room_edit.placeholder_text = "Например: A7K92Q"
    room_edit.max_length = 8
    room_edit.text = ""
    column.add_child(room_edit)

    var join_button := Button.new()
    join_button.text = "ВОЙТИ ПО КОДУ"
    join_button.custom_minimum_size.y = 54
    join_button.pressed.connect(_on_join_room_pressed)
    column.add_child(join_button)

    status_label = Label.new()
    status_label.text = "Создай комнату или введи код друга."
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(status_label)

    var footer := Label.new()
    footer.text = "До 10 игроков • Регион EU"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_font_size_override("font_size", 13)
    column.add_child(footer)

func _on_create_room_pressed() -> void:
    var code := _generate_room_code()
    room_edit.text = code
    _begin_connection(code)

func _on_join_room_pressed() -> void:
    var code := room_edit.text.strip_edges().to_upper()
    if code.length() < 4:
        status_label.text = "Введи корректный код комнаты (от 4 символов)."
        return
    _begin_connection(code)

func _begin_connection(code: String) -> void:
    if Fusion.is_connected_to_photon():
        connection_stage = "joining_room"
        status_label.text = "Подключаемся к комнате %s..." % code
        print("GunWar Photon diagnostics: ", _photon_diagnostics("already_connected"))
        _join_room(code)
        return
    pending_room_code = code
    pending_nickname = nickname_edit.text.strip_edges()
    if pending_nickname.is_empty():
        pending_nickname = "Player"
    connection_attempt += 1
    var attempt_id := connection_attempt
    connection_stage = "connecting_to_photon_cloud"
    status_label.text = "Подключение к Photon Cloud (EU)..."
    _set_lobby_buttons_enabled(false)
    print("GunWar: connecting to Photon. User=", pending_nickname, " region=eu")
    print("GunWar Photon diagnostics: ", _photon_diagnostics("before_connect"))
    Fusion.connect_to_photon(pending_nickname)
    _watch_connection_timeout(attempt_id)

func _watch_connection_timeout(attempt_id: int) -> void:
    await get_tree().create_timer(25.0).timeout
    if attempt_id != connection_attempt:
        return
    if not is_inside_tree() or not lobby_root.visible:
        return
    if not Fusion.is_connected_to_photon():
        _show_lobby_error(_format_photon_error("Тайм-аут: Photon не подключился за 25 секунд."))

func _on_connection_failed(error: String) -> void:
    print("GunWar: Photon connection failed: ", error)
    print("GunWar Photon diagnostics: ", _photon_diagnostics(error))
    connection_attempt += 1
    _show_lobby_error(_format_photon_error(error))

func _on_connection_status_changed(status: int) -> void:
    last_photon_status = status
    print("GunWar: Photon connection status = ", status)
    print("GunWar Photon diagnostics: ", _photon_diagnostics("status_changed"))
    if lobby_root and lobby_root.visible and status != 1:
        status_label.text = "Статус Photon: %d (%s)" % [status, _photon_status_name(status)]

func _on_connected_to_photon() -> void:
    connection_stage = "joining_room"
    connection_attempt += 1
    status_label.text = "Photon подключён. Входим в комнату %s..." % pending_room_code
    print("GunWar Photon diagnostics: ", _photon_diagnostics("connected_to_photon"))
    print("GunWar: connected to Photon, joining room ", pending_room_code)
    _join_room(pending_room_code)

func _join_room(code: String) -> void:
    connection_stage = "joining_room"
    pending_room_code = code
    var options := FusionRoomOptions.new()
    options.max_players = 10
    Fusion.join_or_create_room(code, options)

func _on_room_joined() -> void:
    connection_stage = "spawning_player"
    connection_attempt += 1
    lobby_root.visible = false
    var spawned := spawner.spawn() as CharacterBody3D
    if spawned == null:
        _show_lobby_error("Photon не смог создать сетевого игрока.")
        return
    local_player = spawned
    local_player.name = "Player_%s" % str(Fusion.get_local_player_id())
    local_player.add_to_group("network_players")
    local_player.position = Vector3(randf_range(-5.0, 5.0), 2.0, randf_range(9.0, 15.0))
    _create_hud()
    print("GunWar joined room: ", pending_room_code)

func _show_lobby_error(message: String) -> void:
    lobby_root.visible = true
    status_label.text = message
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _set_lobby_buttons_enabled(true)

func _format_photon_error(error: String) -> String:
    return "ОШИБКА PHOTON\nЭтап: %s\nКод статуса: %d (%s)\nПодключён: %s\nОтвет Photon: %s\nДиагностика: %s\n\nСделай скрин этого сообщения или перепиши его полностью." % [connection_stage, last_photon_status, _photon_status_name(last_photon_status), str(Fusion.is_connected_to_photon()), error, _photon_diagnostics("connection_failed")]
func _photon_diagnostics(reason: String) -> String:
    var app_id := str(ProjectSettings.get_setting("fusion/connection/app_id", ""))
    var masked_app_id := "<не задан>"
    if app_id.length() >= 9:
        masked_app_id = app_id.substr(0, 4) + "..." + app_id.substr(app_id.length() - 4, 4)
    elif not app_id.is_empty():
        masked_app_id = "<задан, длина %d>" % app_id.length()
    var app_version := str(ProjectSettings.get_setting("fusion/connection/app_version", ""))
    var region := str(ProjectSettings.get_setting("fusion/connection/default_region", ""))
    return "reason=%s stage=%s status=%d(%s) initialized=%s connected=%s app_id=%s app_version=%s configured_region=%s requested_region=eu room=%s" % [reason, connection_stage, last_photon_status, _photon_status_name(last_photon_status), str(Fusion.is_initialized()), str(Fusion.is_connected_to_photon()), masked_app_id, app_version, region, pending_room_code]

func _photon_status_name(status: int) -> String:
    match status:
        0: return "DISCONNECTED"
        1: return "CONNECTING_TO_PHOTON"
        2: return "CONNECTED_TO_PHOTON"
        3: return "JOINING_ROOM"
        4: return "IN_ROOM"
        5: return "ERROR"
        _: return "UNKNOWN"

func _set_lobby_buttons_enabled(enabled: bool) -> void:
    for child in lobby_root.find_children("*", "Button", true, false):
        child.disabled = not enabled

func _generate_room_code() -> String:
    const alphabet := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    var result := ""
    for i in range(6):
        result += alphabet.substr(randi_range(0, alphabet.length() - 1), 1)
    return result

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
        map_root.name = "TacticalShooterHillTown"
        map_root.scale = Vector3.ONE * 2.0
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
            var bounds := mesh_instance.mesh.get_aabb()
            var size := bounds.size
            var largest_axis := maxf(size.x, maxf(size.y, size.z))
            var is_thin_floor := size.y <= 1.2 and maxf(size.x, size.z) >= 8.0
            var is_regular_prop := largest_axis <= 12.0
            if (is_thin_floor or is_regular_prop) and size.x > 0.08 and size.z > 0.08:
                var box := BoxShape3D.new()
                box.size = Vector3(maxf(size.x, 0.12), maxf(size.y, 0.2), maxf(size.z, 0.12))
                var body := StaticBody3D.new()
                body.name = "MapBoxCollision_" + mesh_instance.name
                body.collision_layer = 1
                body.collision_mask = 1
                add_child(body)
                body.global_transform = mesh_instance.global_transform
                var collision := CollisionShape3D.new()
                collision.shape = box
                collision.position = bounds.position + size * 0.5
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

func _create_hud() -> void:
    var layer := CanvasLayer.new()
    layer.name = "MobileHUDLayer"
    add_child(layer)
    hud = Control.new()
    hud.name = "MobileHUD"
    hud.set_script(HUD_SCRIPT)
    hud.room_code = pending_room_code
    layer.add_child(hud)
    local_player.set_mobile_controls(hud)
