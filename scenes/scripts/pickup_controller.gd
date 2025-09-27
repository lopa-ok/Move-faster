extends Node

signal pickups_updated(collected: int, total: int)
signal timer_started(total_time: float)
signal timer_updated(time_left: float)
signal timer_finished(success: bool)

@export var time_limit: float = 60.0
@export var auto_start_timer: bool = false
@export var autoload_pickups_on_ready: bool = true

var total_pickups: int = 0
var collected_pickups: int = 0
var time_left: float = 0.0
var timer_running: bool = false

func _ready() -> void:
	add_to_group("PickupController")
	if autoload_pickups_on_ready:
		refresh_pickups()
	if auto_start_timer and time_limit > 0.0:
		start_timer()

func refresh_pickups() -> void:
	# Find all pickups in the scene by group
	var pickups: Array = get_tree().get_nodes_in_group("Pickup")
	total_pickups = pickups.size()
	collected_pickups = 0
	for p in pickups:
		# Count already picked items if any
		if p.has_variable("picked_up") and p.picked_up:
			collected_pickups += 1
		elif p.has_signal("collected"):
			p.collected.connect(_on_pickup_collected, CONNECT_DEFERRED)
	emit_signal("pickups_updated", collected_pickups, total_pickups)

func _on_pickup_collected(_by: Node) -> void:
	collected_pickups += 1
	emit_signal("pickups_updated", collected_pickups, total_pickups)
	if collected_pickups >= total_pickups and timer_running:
		_finish_timer(true)

func start_timer() -> void:
	time_left = max(0.0, time_limit)
	timer_running = time_left > 0.0
	if timer_running:
		emit_signal("timer_started", time_left)
		set_process(true)

func stop_timer() -> void:
	if timer_running:
		_finish_timer(collected_pickups >= total_pickups)

func reset_timer() -> void:
	timer_running = false
	time_left = time_limit
	set_process(false)

func _finish_timer(success: bool) -> void:
	timer_running = false
	set_process(false)
	emit_signal("timer_finished", success)

func _process(delta: float) -> void:
	if not timer_running:
		return
	time_left -= delta
	emit_signal("timer_updated", max(time_left, 0.0))
	if time_left <= 0.0:
		_finish_timer(collected_pickups >= total_pickups)
