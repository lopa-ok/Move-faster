extends VehicleBody3D

const MAX_STEER := 0.6
const ENGINE_POWER := 400
const MAX_SPEED := 35.0

# Engine sound settings
const BASE_PITCH := 0.8
const MAX_PITCH := 2.2
const THROTTLE_VOLUME := -8.0
const ROLLING_VOLUME := -15.0
const MIN_SPEED_FOR_SOUND := 1.0
const MIN_SPINDOWN_TIME := 1.0
const MAX_SPINDOWN_TIME := 6.0
const THROTTLE_TIME_FOR_MAX_SPINDOWN := 3.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera_3d: Camera3D = $CameraPivot/Camera3D
@onready var ray: RayCast3D = $CameraPivot/RayCast3D
# EngineSound is optional; script is safe if not present
@onready var engine_sound: AudioStreamPlayer = get_node_or_null("EngineSound")

# Steering QoL
@export var instant_center_on_release: bool = true

# Original camera offset & angle (your values)
var camera_offset := Vector3(0, 3.331, -5.679)
var camera_rotation := Vector3(-3.1, 180, 0)

# Audio state variables
var current_audio_state: String = ""
var target_pitch: float = BASE_PITCH
var target_volume: float = ROLLING_VOLUME
var engine_smoothing: float = 3.0
var should_play_audio: bool = false
var engine_momentum: float = 0.0  # Simulates engine spinning down
var throttle_start_time: float = 0.0
var throttle_duration: float = 0.0
var is_throttling: bool = false

func _ready() -> void:
	camera_3d.rotation_degrees = camera_rotation
	# Add to group so pickups can filter to the car only
	add_to_group("Player")
	if engine_sound:
		engine_sound.pitch_scale = BASE_PITCH
		engine_sound.volume_db = ROLLING_VOLUME

func _physics_process(delta: float) -> void:
	update_controls(delta)
	update_camera(delta)
	update_engine_audio(delta)

func update_controls(delta: float) -> void:
	var speed: float = linear_velocity.length()

	# Speed-sensitive steering
	var speed_ratio: float = clamp(speed / MAX_SPEED, 0.0, 1.0)
	var speed_factor: float = clamp(1.0 - speed_ratio, 0.2, 1.0)
	var dynamic_max_steer: float = MAX_STEER * speed_factor
	var steering_response: float = lerp(6.0, 2.0, speed_ratio)

	# Instant centering when both turn keys released
	if instant_center_on_release:
		var left_pressed: bool = Input.is_action_pressed("ui_left")
		var right_pressed: bool = Input.is_action_pressed("ui_right")
		if (Input.is_action_just_released("ui_left") or Input.is_action_just_released("ui_right")) and not left_pressed and not right_pressed:
			steering = 0.0

	steering = move_toward(
		steering,
		Input.get_axis("ui_right", "ui_left") * dynamic_max_steer,
		delta * steering_response
	)

	# Engine force with top speed cap (allow reverse/brake)
	var throttle_input: float = Input.get_axis("ui_down", "ui_up")
	if speed < MAX_SPEED or throttle_input < 0.0:
		engine_force = throttle_input * ENGINE_POWER
	else:
		engine_force = 0.0

func update_camera(delta: float) -> void:
	# Camera pivot follows car
	camera_pivot.global_position = camera_pivot.global_position.lerp(global_position, delta * 20.0)
	camera_pivot.transform = camera_pivot.transform.interpolate_with(transform, delta * 5.0)

	# Camera collision check
	ray.target_position = camera_offset
	var desired_pos: Vector3 = camera_offset
	if ray.is_colliding():
		var hit_pos: Vector3 = ray.get_collision_point()
		var pivot_pos: Vector3 = camera_pivot.global_position
		var dir: Vector3 = camera_offset.normalized()
		var dist: float = pivot_pos.distance_to(hit_pos) - 0.3
		desired_pos = dir * max(1.0, dist) # never closer than 1m

	# Smooth camera movement
	camera_3d.position = camera_3d.position.lerp(desired_pos, delta * 10.0)

func update_engine_audio(delta: float) -> void:
	if engine_sound == null:
		return
	var throttle_input: float = Input.get_axis("ui_down", "ui_up")
	var speed: float = linear_velocity.length()
	var abs_throttle: float = abs(throttle_input)
	var now: float = float(Time.get_ticks_msec()) / 1000.0

	if abs_throttle > 0.05:
		if not is_throttling:
			throttle_start_time = now
			is_throttling = true
		throttle_duration = now - throttle_start_time
		engine_momentum = 1.0
	else:
		if is_throttling:
			is_throttling = false
		if engine_momentum > 0.0:
			var spindown_time: float = MIN_SPINDOWN_TIME + min(throttle_duration / THROTTLE_TIME_FOR_MAX_SPINDOWN, 1.0) * (MAX_SPINDOWN_TIME - MIN_SPINDOWN_TIME)
			engine_momentum = max(0.0, engine_momentum - (delta / spindown_time))

	var new_audio_state := ""
	should_play_audio = false

	var speed_ratio: float = clamp(speed / MAX_SPEED, 0.0, 1.0)
	if abs_throttle > 0.05:
		new_audio_state = "throttle"
		should_play_audio = true
		var throttle_factor: float = abs_throttle * 0.7
		var speed_factor: float = speed_ratio * 0.3
		target_pitch = BASE_PITCH + (throttle_factor + speed_factor) * (MAX_PITCH - BASE_PITCH)
		target_volume = THROTTLE_VOLUME
		engine_smoothing = 8.0
	elif engine_momentum > 0.0 and (speed > MIN_SPEED_FOR_SOUND or throttle_duration > 0.0):
		new_audio_state = "spindown"
		should_play_audio = true
		var momentum_factor: float = engine_momentum * 0.6
		var speed_factor2: float = speed_ratio * 0.2
		target_pitch = BASE_PITCH + (momentum_factor + speed_factor2) * (MAX_PITCH - BASE_PITCH)
		var min_volume: float = -30.0
		target_volume = lerp(THROTTLE_VOLUME, min_volume, 1.0 - engine_momentum)
		engine_smoothing = 2.0
	else:
		new_audio_state = "silent"
		should_play_audio = false
		engine_smoothing = 3.0

	if should_play_audio:
		if not engine_sound.playing:
			engine_sound.play()
		engine_sound.pitch_scale = lerp(engine_sound.pitch_scale, target_pitch, clamp(delta * engine_smoothing, 0.0, 1.0))
		engine_sound.volume_db = lerp(engine_sound.volume_db, target_volume, clamp(delta * engine_smoothing, 0.0, 1.0))
	else:
		if engine_sound.playing:
			engine_sound.volume_db = lerp(engine_sound.volume_db, -50.0, clamp(delta * 1.0, 0.0, 1.0))
			if engine_sound.volume_db < -45.0:
				engine_sound.stop()

	current_audio_state = new_audio_state
