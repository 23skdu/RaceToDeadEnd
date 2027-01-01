extends Area2D

const RoadmapFx = preload("res://scripts/utils/RoadmapFx.gd")

var speed: float = Constants.BULLET_SPEED
var direction: Vector2 = Vector2.UP
var damage: int = 1
var homing_strength: float = 0.0
var is_player_bullet: bool = true
var _cached_enemies: Array = []
var _cache_timer: float = 0.0
var _homing_target: Node = null
var _visual: Polygon2D = null
var _prev_global_pos: Vector2 = Vector2.ZERO
var _target_global_pos: Vector2 = Vector2.ZERO
var _interpolation_ready: bool = false

signal hit_target(target: Node)

func _ready() -> void:
	z_index = 2
	_visual = get_node_or_null("Visual") as Polygon2D
	add_to_group("bullet")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	$VisibleOnScreenNotifier2D.screen_exited.connect(_on_visible_on_screen_notifier_screen_exited)
	monitoring = true
	monitorable = true

func init(pos: Vector2, dir: Vector2, player_owned: bool = true, override_speed: float = -1.0) -> void:
	global_position = pos
	direction = dir.normalized()
	is_player_bullet = player_owned
	if not is_player_bullet:
		direction = Vector2.DOWN
		collision_mask = 1
		speed = Constants.BULLET_SPEED
	else:
		collision_mask = 2
		speed = GameManager.current_speed + Constants.BULLET_SPEED_OFFSET if override_speed < 0.0 else override_speed
	_prev_global_pos = global_position
	_target_global_pos = global_position
	_interpolation_ready = true
	if is_instance_valid(_visual):
		_visual.position = Vector2.ZERO

func _capture_interpolated_position() -> void:
	_prev_global_pos = _target_global_pos if _interpolation_ready else global_position
	_target_global_pos = global_position
	_interpolation_ready = true

func get_interpolated_global_position() -> Vector2:
	if not _interpolation_ready or not RoadmapFx.motion_interpolation_enabled():
		return global_position
	var alpha: float = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	return _prev_global_pos.lerp(_target_global_pos, alpha)

func _apply_visual_interpolation() -> void:
	if not is_instance_valid(_visual):
		return
	_visual.position = get_interpolated_global_position() - global_position

func _process(_delta: float) -> void:
	_apply_visual_interpolation()

const MAX_HOMING_RANGE: float = 400.0
const EARLY_OUT_DIST_SQ: float = 4000.0

func _physics_process(delta: float) -> void:
	if homing_strength > 0.0:
		_cache_timer += delta
		var should_refresh = _cache_timer >= Constants.ENEMY_CACHE_INTERVAL
		if should_refresh:
			_cache_timer = 0.0
			_cached_enemies = GameManager.enemy_list
		if not is_instance_valid(_homing_target) or should_refresh:
			_homing_target = _find_nearest(_cached_enemies)
		if is_instance_valid(_homing_target):
			var target_dir = (_homing_target.global_position - global_position).normalized()
			direction = direction.lerp(target_dir, homing_strength * delta).normalized()
	position += direction * speed * delta
	_capture_interpolated_position()

func _find_nearest(enemies: Array) -> Node:
	var nearest: Node = null
	var min_dist: float = INF
	var any_in_range: bool = false
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var d = global_position.distance_squared_to(e.global_position)
		if d < min_dist:
			min_dist = d
			nearest = e
		if d < MAX_HOMING_RANGE * MAX_HOMING_RANGE:
			any_in_range = true
		if d < EARLY_OUT_DIST_SQ:
			return e
	if not any_in_range:
		return null
	return nearest

func _on_body_entered(body: Node) -> void:
	if get_meta("_in_pool", false):
		return
	hit_target.emit(body)
	if body.has_method("take_damage"):
		body.take_damage(damage)
	_die()

func _on_area_entered(area: Area2D) -> void:
	if get_meta("_in_pool", false):
		return
	hit_target.emit(area)
	if area.has_method("take_damage"):
		area.take_damage(damage)
	_die()

func _die() -> void:
	ObjectPool.release(self)

func _reset_interpolation() -> void:
	_interpolation_ready = false
	_prev_global_pos = Vector2.ZERO
	_target_global_pos = Vector2.ZERO
	if is_instance_valid(_visual):
		_visual.position = Vector2.ZERO

func on_pool_acquire() -> void:
	homing_strength = 0.0
	damage = 1
	scale = Vector2.ONE
	modulate = Color.WHITE
	_cached_enemies.clear()
	_cache_timer = 0.0
	_homing_target = null
	_reset_interpolation()

func on_pool_release() -> void:
	homing_strength = 0.0
	damage = 1
	scale = Vector2.ONE
	modulate = Color.WHITE
	_cached_enemies.clear()
	_cache_timer = 0.0
	_homing_target = null
	_reset_interpolation()
	for conn in hit_target.get_connections():
		hit_target.disconnect(conn.callable)

func _on_visible_on_screen_notifier_screen_exited() -> void:
	ObjectPool.release(self)
