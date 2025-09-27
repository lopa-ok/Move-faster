extends CanvasLayer

@onready var boxes_label: Label = %BoxesLabel
@onready var time_label: Label = %TimeLabel

func _ready() -> void:
	# Find controller by group and connect UI updates
	var controllers := get_tree().get_nodes_in_group("PickupController")
	if controllers.size() > 0:
		var ctrl = controllers[0]
		if ctrl.has_signal("pickups_updated"):
			ctrl.connect("pickups_updated", _on_pickups_updated)
		if ctrl.has_signal("timer_updated"):
			ctrl.connect("timer_updated", _on_timer_updated)
		if ctrl.has_signal("timer_started"):
			ctrl.connect("timer_started", _on_timer_started)
		if ctrl.has_signal("timer_finished"):
			ctrl.connect("timer_finished", _on_timer_finished)
	# Init labels
	_on_pickups_updated(0, 0)
	_on_timer_updated(0.0)

func _on_pickups_updated(collected: int, total: int) -> void:
	boxes_label.text = "Boxes: %d/%d" % [collected, total]

func _on_timer_updated(time_left: float) -> void:
	time_label.text = "Time: %d" % int(ceil(time_left))

func _on_timer_started(total_time: float) -> void:
	_on_timer_updated(total_time)

func _on_timer_finished(success: bool) -> void:
	# Optional: style feedback
	pass
