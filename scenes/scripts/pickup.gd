# filepath: /Users/lopa/test copy 2/scenes/scripts/pickup.gd
extends Area3D

signal picked_up(picker: Node)

@export var auto_pickup: bool = true
@export var hide_on_pickup: bool = true
@export var queue_free_after_pickup: bool = true
@export var mesh_to_hide: NodePath
@export var pickup_name: String = "Box"
@export var sfx_player_path: NodePath  # Optional AudioStreamPlayer for pickup SFX

var _mesh: Node3D
var _picked: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if mesh_to_hide != NodePath():
		_mesh = get_node_or_null(mesh_to_hide)
	if _mesh == null:
		_mesh = _find_first_mesh(self)

func _on_body_entered(body: Node) -> void:
	if _picked:
		return
	# Treat anything in group "Car" (your VehicleBody3D) as a valid picker
	if body.is_in_group("Car"):
		_pickup(body)

func _pickup(picker: Node) -> void:
	_picked = true
	# Play SFX if available
	var sfx: AudioStreamPlayer = sfx_player_path != NodePath() ? get_node_or_null(sfx_player_path) : null
	if sfx:
		sfx.play()
	# Hide visuals
	if hide_on_pickup:
		if _mesh:
			_mesh.hide()
		else:
			hide()
	# Disable collisions/monitoring
	monitoring = false
	monitorable = false
	collision_layer = 0
	collision_mask = 0
	emit_signal("picked_up", picker)
	if queue_free_after_pickup:
		# Give SFX one frame to start, then free
		await get_tree().process_frame
		queue_free()

func _find_first_mesh(node: Node) -> Node3D:
	for child in node.get_children():
		if child is MeshInstance3D:
			return child
		var deeper := _find_first_mesh(child)
		if deeper:
			return deeper
	return null
