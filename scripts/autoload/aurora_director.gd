extends Node

signal alert_changed(level: float)
signal lockdown_changed(enabled: bool)
signal camera_status_changed(camera_id: String, online: bool)

var alert_level := 0.0
var lockdown := false
var alert_decay_per_second := 0.012

func _process(delta: float) -> void:
    if alert_level <= 0.0:
        return
    set_alert(alert_level - alert_decay_per_second * delta)

func report_player_seen(strength := 0.15) -> void:
    set_alert(alert_level + strength)
    if alert_level >= 0.65:
        set_lockdown(true)

func report_camera_destroyed(camera_id: String) -> void:
    var cameras: Array = SaveManager.get_value("destroyed_cameras", []).duplicate()
    if camera_id not in cameras:
        cameras.append(camera_id)
        SaveManager.set_value("destroyed_cameras", cameras, true)
    set_alert(alert_level - 0.08)
    camera_status_changed.emit(camera_id, false)

func is_camera_destroyed(camera_id: String) -> bool:
    var cameras: Array = SaveManager.get_value("destroyed_cameras", [])
    return camera_id in cameras

func set_alert(value: float) -> void:
    var next := clampf(value, 0.0, 1.0)
    if is_equal_approx(next, alert_level):
        return
    alert_level = next
    alert_changed.emit(alert_level)
    if alert_level < 0.35 and lockdown:
        set_lockdown(false)

func set_lockdown(value: bool) -> void:
    if lockdown == value:
        return
    lockdown = value
    lockdown_changed.emit(lockdown)
