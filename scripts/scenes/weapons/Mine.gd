extends Area2D

var damage: int = Constants.MINE_DAMAGE
var explosion_radius: float = Constants.MINE_EXPLOSION_RADIUS
var armed: bool = false
var arm_time: float = Constants.MINE_ARM_TIME
var _blast_col: CollisionShape2D
var _arm_tween: Tween
var _flash: Polygon2D = null
var _flash_tween: Tween = null

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	add_to_group("mine")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_blast_col = CollisionShape2D.new()
	_blast_col.shape = CircleShape2D.new()
	add_child(_blast_col)
	_blast_col.disabled = true
	# The flash Polygon2D is created lazily on first explosion and immediately
	# parented to the world, so pooled mines never hold unparented orphans.
	_start_arm_tween()

func _ensure_flash() -> Polygon2D:
	if is_instance_valid(_flash):
		return _flash
	_flash = Polygon2D.new()
	_flash.name = "ExplosionFlash"
	var pts = []
	var segments = 12
	for i in segments:
		var angle = i * TAU / segments
		pts.append(Vector2(cos(angle) * explosion_radius, sin(angle) * explosion_radius))
	_flash.polygon = PackedVector2Array(pts)
	_flash.color = Color(1.0, 0.6, 0.1, 0.8)
	_flash.visible = false
	return _flash

func _show_pooled_flash() -> void:
	var flash := _ensure_flash()
	var host := get_parent()
	if host == null:
		return
	if flash.get_parent() != host:
		if flash.get_parent():
			flash.get_parent().remove_child(flash)
		host.add_child(flash)
	flash.global_position = global_position
	flash.modulate = Color.WHITE
	flash.visible = true
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flash_tween.tween_property(flash, "modulate:a", 0.0, 0.25)
	_flash_tween.tween_callback(func():
		if is_instance_valid(flash):
			flash.visible = false
	)

func _start_arm_tween() -> void:
	if _arm_tween:
		_arm_tween.kill()
	_arm_tween = create_tween()
	_arm_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_arm_tween.tween_interval(arm_time)
	_arm_tween.tween_callback(func():
		armed = true
		_blast_col.disabled = false
	)
	_blast_col.disabled = true

func on_pool_acquire() -> void:
	armed = false
	if is_instance_valid(_flash):
		_flash.visible = false
	_start_arm_tween()
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)

func on_pool_release() -> void:
	if _arm_tween and _arm_tween.is_valid():
		_arm_tween.kill()
	_arm_tween = null
	armed = false
	if is_instance_valid(_blast_col):
		_blast_col.disabled = true

func init(pos: Vector2) -> void:
	global_position = pos
	_blast_col.shape.radius = explosion_radius
	_blast_col.disabled = true

func _on_body_entered(body: Node) -> void:
	if not armed:
		return
	if body.has_method("take_damage"):
		body.take_damage(damage)
	_explode()

func _on_area_entered(area: Area2D) -> void:
	if not armed:
		return
	if area.has_method("take_damage"):
		area.take_damage(damage)
	_explode()

func _explode() -> void:
	CameraShake.shake(0.6, 0.3, 8.0)
	CameraShake.rumble(0.8, 0.4)
	_blast_col.disabled = false
	var hit = false
	for body in get_overlapping_bodies():
		if body.has_method("take_damage"):
			body.take_damage(damage)
			hit = true
	for area in get_overlapping_areas():
		if area.has_method("take_damage"):
			area.take_damage(damage)
			hit = true
	if not hit:
		var radius_sq = explosion_radius * explosion_radius
		for enemy in GameManager.enemy_list:
			if not is_instance_valid(enemy):
				continue
			if global_position.distance_squared_to(enemy.global_position) <= radius_sq and enemy.has_method("take_damage"):
				enemy.take_damage(damage)
	
	_show_pooled_flash()
	
	AudioManager.play_synth_explosion(global_position)
	ObjectPool.release(self)
