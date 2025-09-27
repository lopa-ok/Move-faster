extends Node3D

signal collected(by: Node)

@export var require_group: String = "" # If set, only bodies in this group can collect
@export var only_vehicle_bodies: bool = true # Restrict to VehicleBody3D collectors
@export var hide_visuals: bool = true # Hide visuals on pickup
@export var auto_free: bool = false # Remove node after pickup
# Billboard options
@export var face_camera: bool = true
@export var y_billboard_only: bool = true # Rotate only around Y to face camera
@export var camera_path: NodePath = NodePath("") # Optional explicit camera

@onready var area: Area3D = $Area3D
@onready var visuals: Node3D = $Visuals

var picked_up: bool = false
var _cached_camera: Camera3D

func _ready() -> void:
	add_to_group("Pickup")
	area.body_entered.connect(_on_body_entered)

func _process(_delta: float) -> void:
	if not face_camera:
		return
	if visuals == null or not visuals.visible:
		return
	var cam := _get_camera()
	if cam == null:
		return
	# Compute target look position
	var target: Vector3 = cam.global_transform.origin
	if y_billboard_only:
		target.y = visuals.global_transform.origin.y
	# Make visuals face the camera
	visuals.look_at(target, Vector3.UP)

func _get_camera() -> Camera3D:
	if is_instance_valid(_cached_camera):
		return _cached_camera
	var cam: Camera3D = null
	if camera_path != NodePath("") and has_node(camera_path):
		cam = get_node(camera_path) as Camera3D
	else:
		cam = get_viewport().get_camera_3d()
	_cached_camera = cam
	return cam

func _on_body_entered(body: Node) -> void:
	if picked_up:
		return
	if require_group != "" and not body.is_in_group(require_group):
		return
	if only_vehicle_bodies and not (body is VehicleBody3D):
		return

	picked_up = true
	if hide_visuals and visuals:
		visuals.hide()
	# Stop further triggers (must be deferred in signal)
	area.set_deferred("monitoring", false)
	# Notify listeners
	emit_signal("collected", body)
	# Optionally remove from scene (deferred)
	if auto_free:
		call_deferred("queue_free")
