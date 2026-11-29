extends Control

var move_vector := Vector2.ZERO
var look_delta := Vector2.ZERO
var fire_pressed := false
var jump_pressed := false
var reload_pressed := false
var sprint_pressed := false

var health := 100
var ammo := 30
var reserve_ammo := 120
var kills := 0
var room_code := ""
var touch_roles: Dictionary = {}
var joystick_origin := Vector2.ZERO
var joystick_current := Vector2.ZERO

func _ready() -> void:
    add_to_group("mobile_hud")
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    queue_redraw()

func consume_look_delta() -> Vector2:
    var result := look_delta
    look_delta = Vector2.ZERO
    return result

func set_status(new_health: int, new_ammo: int, new_reserve: int, new_kills: int) -> void:
    if health == new_health and ammo == new_ammo and reserve_ammo == new_reserve and kills == new_kills:
        return
    health = new_health
    ammo = new_ammo
    reserve_ammo = new_reserve
    kills = new_kills
    queue_redraw()

func _input(event: InputEvent) -> void:
    var screen_size := get_viewport_rect().size
    if event is InputEventScreenTouch:
        if event.pressed:
            var role := _classify_touch(event.position, screen_size)
            touch_roles[event.index] = role
            if role == "move":
                joystick_origin = event.position
                joystick_current = event.position
        else:
            touch_roles.erase(event.index)
            _refresh_buttons()
            if touch_roles.values().find("move") == -1:
                move_vector = Vector2.ZERO
    elif event is InputEventScreenDrag:
        var role: String = touch_roles.get(event.index, "")
        if role == "move":
            joystick_current = event.position
            var delta := joystick_current - joystick_origin
            move_vector = Vector2(clampf(delta.x / 72.0, -1.0, 1.0), clampf(delta.y / 72.0, -1.0, 1.0))
            move_vector = move_vector.limit_length(1.0)
        elif role == "look":
            look_delta += event.relative
    _refresh_buttons()
    queue_redraw()

func _classify_touch(pos: Vector2, size: Vector2) -> String:
    if pos.x < size.x * 0.42 and pos.y > size.y * 0.48:
        return "move"
    if pos.x > size.x - 112.0 and pos.y > size.y - 160.0:
        return "fire"
    if pos.x > size.x - 260.0 and pos.x < size.x - 105.0 and pos.y > size.y - 118.0:
        return "jump"
    if pos.x > size.x - 112.0 and pos.y > size.y - 285.0 and pos.y < size.y - 165.0:
        return "reload"
    if pos.x > 190.0 and pos.x < 320.0 and pos.y > size.y - 145.0:
        return "sprint"
    return "look"

func _refresh_buttons() -> void:
    var values := touch_roles.values()
    fire_pressed = values.has("fire")
    jump_pressed = values.has("jump")
    reload_pressed = values.has("reload")
    sprint_pressed = values.has("sprint")

func _draw() -> void:
    var s := get_viewport_rect().size
    draw_string(ThemeDB.fallback_font, Vector2(24, 42), "HP %d" % health, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(0.55, 1.0, 0.62))
    draw_string(ThemeDB.fallback_font, Vector2(24, 75), "KILLS %d" % kills, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(s.x - 205, 42), "%02d / %03d" % [ammo, reserve_ammo], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(s.x * 0.5 - 45, 42), "GUNWAR  |  ROOM %s" % room_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1.0, 0.78, 0.45))

    var left_center := Vector2(112, s.y - 116)
    draw_circle(left_center, 62.0, Color(0.08, 0.10, 0.12, 0.35))
    draw_arc(left_center, 62.0, 0.0, TAU, 48, Color(0.85, 0.9, 1.0, 0.6), 2.0)
    var knob := left_center + move_vector * 42.0
    draw_circle(knob, 25.0, Color(0.8, 0.86, 0.92, 0.45))
    _draw_button(Vector2(s.x - 74, s.y - 92), 52.0, "FIRE", fire_pressed, Color(0.8, 0.18, 0.12))
    _draw_button(Vector2(s.x - 205, s.y - 70), 37.0, "JUMP", jump_pressed, Color(0.2, 0.55, 0.8))
    _draw_button(Vector2(s.x - 74, s.y - 220), 34.0, "R", reload_pressed, Color(0.5, 0.5, 0.55))
    _draw_button(Vector2(245, s.y - 100), 32.0, "RUN", sprint_pressed, Color(0.3, 0.55, 0.35))

func _draw_button(center: Vector2, radius: float, label: String, pressed: bool, color: Color) -> void:
    var fill := color if pressed else Color(color.r, color.g, color.b, 0.42)
    draw_circle(center, radius, fill)
    draw_arc(center, radius, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, 0.7), 2.0)
    draw_string(ThemeDB.fallback_font, center + Vector2(-radius * 0.55, 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 1.1, 14, Color.WHITE)
