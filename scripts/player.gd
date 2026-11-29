extends CharacterBody3D

@export var walk_speed: float = 5.5
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 5.2
@export var mouse_sensitivity: float = 0.0022
@export var step_height: float = 0.38
@export var gravity: float = 18.0

@onready var head: Node3D = $Head
var look_pitch: float = 0.0
var touch_move: Vector2 = Vector2.ZERO

func _ready() -> void:
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        rotate_y(-event.relative.x * mouse_sensitivity)
        look_pitch = clampf(look_pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-85), deg_to_rad(85))
        head.rotation.x = look_pitch
    if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
    var input_2d := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    input_2d = (input_2d + touch_move).limit_length(1.0)

    var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
    var direction := (global_transform.basis * Vector3(input_2d.x, 0, input_2d.y)).normalized()

    if not is_on_floor():
        velocity.y -= gravity * delta
    elif Input.is_action_just_pressed("jump"):
        velocity.y = jump_velocity

    velocity.x = direction.x * speed
    velocity.z = direction.z * speed

    _try_step_up(direction, speed)
    move_and_slide()

func _try_step_up(direction: Vector3, speed: float) -> void:
    if not is_on_floor() or direction.length_squared() < 0.01:
        return

    var horizontal := Vector3(direction.x, 0, direction.z) * speed * get_physics_process_delta_time()
    var up := Vector3.UP * step_height
    var raised_transform := global_transform

    # Only attempt a step if the normal movement is blocked by a low obstacle.
    if not test_move(global_transform, horizontal):
        return
    if test_move(raised_transform, up):
        return

    raised_transform.origin += up
    if test_move(raised_transform, horizontal):
        return

    raised_transform.origin += horizontal
    var down_result := KinematicCollision3D.new()
    if test_move(raised_transform, Vector3.DOWN * (step_height + 0.08), down_result):
        # Move down exactly to the top surface instead of leaving the player floating.
        global_position = raised_transform.origin + down_result.get_travel()
