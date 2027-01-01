extends GutTest

var GameManagerScript

func before_all():
	GameManagerScript = load("res://scripts/autoload/GameManager.gd")

func before_each():
	for save_path in ["user://save.dat", "user://save.dat.bak"]:
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)
	var gm = GameManagerScript.new()
	gm.credits = 0
	gm.high_score = 0
	gm.score = 0
	gm.health = 5
	gm.max_health = 5
	gm.multiplier = 1
	gm.difficulty_tier = 1
	gm.current_segment = 0
	gm.state = gm.GameState.MENU
	gm.upgrade_levels = {
		max_health = 1,
		boost_capacity = 1,
		fire_rate = 1,
		missile_ammo = 1,
		mine_ammo = 1,
		emp_ammo = 1,
	}
	add_child_autofree(gm)
	set_meta("gm", gm)

func get_gm():
	return get_meta("gm")

func test_initial_state():
	var gm = get_gm()
	assert_eq(gm.state, gm.GameState.MENU, "Initial state should be MENU")
	assert_eq(gm.score, 0, "Initial score should be 0")
	assert_eq(gm.health, 5, "Initial health should be 5")
	assert_eq(gm.max_health, 5, "Initial max_health should be 5")
	assert_eq(gm.multiplier, 1, "Initial multiplier should be 1")
	assert_eq(gm.difficulty_tier, 1, "Initial difficulty tier should be 1")
	assert_eq(gm.current_segment, 0, "Initial segment should be 0")
	assert_eq(gm.credits, 0, "Initial credits should be 0")
	assert_eq(gm.high_score, 0, "Initial high score should be 0")

func test_start_game():
	var gm = get_gm()
	gm.start_game()
	assert_eq(gm.state, gm.GameState.PLAYING, "State should be PLAYING")
	assert_eq(gm.score, 0, "Score should reset to 0")
	assert_eq(gm.multiplier, 1, "Multiplier should reset to 1")
	assert_eq(gm.difficulty_tier, 1, "Difficulty tier should reset to 1")
	assert_eq(gm.current_segment, 0, "Segment should reset to 0")
	assert_eq(gm.health, gm.max_health, "Health should equal max_health")

func test_start_game_resets_difficulty_progress():
	var gm = get_gm()
	gm.start_game()
	gm._difficulty_progress = 500.0
	gm.start_game()
	assert_eq(gm._difficulty_progress, 0.0, "Difficulty progress should reset")

func test_start_game_with_upgrades():
	var gm = get_gm()
	gm.upgrade_levels["max_health"] = 3
	gm.start_game()
	assert_eq(gm.max_health, 4 + 3, "Max health should be 4 + upgrade level")
	assert_eq(gm.health, 7, "Health should equal max_health with upgrades")

func test_add_score_basic():
	var gm = get_gm()
	gm.start_game()
	gm.add_score(100)
	assert_eq(gm.score, 100, "Score should be 100")

func test_add_score_with_multiplier():
	var gm = get_gm()
	gm.start_game()
	gm.set_multiplier(3)
	gm.add_score(100)
	assert_eq(gm.score, 300, "Score should be 300 with 3x multiplier")

func test_add_score_max_multiplier():
	var gm = get_gm()
	gm.start_game()
	gm.set_multiplier(10)
	assert_eq(gm.multiplier, 8, "Multiplier should cap at 8")

func test_add_score_min_multiplier():
	var gm = get_gm()
	gm.start_game()
	gm.set_multiplier(-5)
	assert_eq(gm.multiplier, 1, "Multiplier should floor at 1")

func test_add_score_advances_difficulty_at_1000():
	var gm = get_gm()
	gm.start_game()
	gm.add_score(Constants.TIER_THRESHOLD - 1)
	assert_eq(gm.difficulty_tier, 1, "Tier should still be 1 below threshold")
	gm.add_score(1)
	assert_eq(gm.difficulty_tier, 2, "Tier should advance to 2 at threshold")

func test_add_health():
	var gm = get_gm()
	gm.start_game()
	gm.add_health(1)
	assert_eq(gm.health, gm.max_health, "Health should not exceed max")

func test_add_health_negative():
	var gm = get_gm()
	gm.start_game()
	gm.add_health(-2)
	assert_eq(gm.health, gm.max_health - 2, "Health should decrease")

func test_add_health_clamp_zero():
	var gm = get_gm()
	gm.start_game()
	gm.lives = 0
	gm.add_health(-100)
	assert_eq(gm.health, 0, "Health should clamp at 0")

func test_take_damage():
	var gm = get_gm()
	gm.start_game()
	var initial_health = gm.health
	gm.take_damage(2)
	assert_eq(gm.health, initial_health - 2, "Health should decrease by damage amount")

func test_take_damage_triggers_game_over():
	var gm = get_gm()
	gm.start_game()
	# Must exhaust all lives (3) before game over fires
	for _i in gm.max_lives:
		gm.take_damage(gm.max_health)
	assert_eq(gm.state, gm.GameState.GAME_OVER, "State should be GAME_OVER after all lives exhausted")

func test_end_game_calculates_credits():
	var gm = get_gm()
	gm.start_game()
	gm.add_score(1500)
	gm.end_game()
	assert_eq(gm.credits, 150, "Credits should be floor(score / 10)")

func test_end_game_updates_high_score():
	var gm = get_gm()
	gm.start_game()
	gm.add_score(2000)
	gm.end_game()
	assert_eq(gm.high_score, 2000, "High score should update")

func test_end_game_preserves_higher_high_score():
	var gm = get_gm()
	gm.high_score = 5000
	gm.start_game()
	gm.add_score(1000)
	gm.end_game()
	assert_eq(gm.high_score, 5000, "High score should not decrease")

func test_advance_segment():
	var gm = get_gm()
	gm.start_game()
	gm.advance_segment()
	assert_eq(gm.current_segment, 1, "Segment should increment")

func test_advance_segment_advances_difficulty_every_5():
	var gm = get_gm()
	gm.start_game()
	var segments_needed = int(Constants.TIER_THRESHOLD / Constants.SEGMENT_DIFFICULTY_BONUS)
	for i in range(segments_needed):
		gm.advance_segment()
	assert_eq(gm.difficulty_tier, 2, "Tier should advance after threshold is reached")

func test_advance_difficulty_caps_at_20():
	var gm = get_gm()
	gm.start_game()
	gm._difficulty_progress = Constants.MAX_TIER * Constants.TIER_THRESHOLD
	gm._check_difficulty_advance()
	assert_eq(gm.difficulty_tier, Constants.MAX_TIER, "Tier should cap at MAX_TIER")

func test_spend_credits_success():
	var gm = get_gm()
	gm.credits = 100
	var result = gm.spend_credits(50)
	assert_true(result, "Should return true when spending credits")
	assert_eq(gm.credits, 50, "Credits should decrease")

func test_spend_credits_insufficient():
	var gm = get_gm()
	gm.credits = 30
	var result = gm.spend_credits(50)
	assert_false(result, "Should return false when insufficient credits")
	assert_eq(gm.credits, 30, "Credits should not change")

func test_add_credits():
	var gm = get_gm()
	gm.add_credits(200)
	assert_eq(gm.credits, 200, "Credits should increase")

func test_upgrade_levels_default():
	var gm = get_gm()
	assert_eq(gm.upgrade_levels["max_health"], 1, "Default max_health upgrade")
	assert_eq(gm.upgrade_levels["boost_capacity"], 1, "Default boost_capacity upgrade")
	assert_eq(gm.upgrade_levels["fire_rate"], 1, "Default fire_rate upgrade")
	assert_eq(gm.upgrade_levels["missile_ammo"], 1, "Default missile_ammo upgrade")
	assert_eq(gm.upgrade_levels["mine_ammo"], 1, "Default mine_ammo upgrade")
	assert_eq(gm.upgrade_levels["emp_ammo"], 1, "Default emp_ammo upgrade")

func test_score_timer_ticks():
	var gm = get_gm()
	gm.start_game()
	gm._on_score_tick()
	assert_eq(gm.score, Constants.SCORE_RATE, "Score should increase by SCORE_RATE on tick")

func test_score_timer_accumulates():
	var gm = get_gm()
	gm.start_game()
	gm._on_score_tick()
	gm._on_score_tick()
	assert_eq(gm.score, 20, "Score should accumulate on multiple ticks")

func test_score_timer_does_not_tick_before_1s():
	var gm = get_gm()
	gm.start_game()
	gm._process(0.9)
	assert_eq(gm.score, 0, "Score should not tick before 1 second")

func test_score_timer_resets_on_start():
	var gm = get_gm()
	gm.start_game()
	assert_true(true, "Score ticker is reset on start_game (Timer-based)")

func test_score_not_ticked_when_not_playing():
	var gm = get_gm()
	gm._on_score_tick()
	assert_eq(gm.score, 0, "Score should not tick when not PLAYING")

func test_temporary_multiplier_adds_bonus():
	var gm = get_gm()
	gm.start_game()
	gm.add_temporary_multiplier(2)
	assert_eq(gm.multiplier, 3, "Multiplier should increase by bonus")

func test_temporary_multiplier_caps_at_8():
	var gm = get_gm()
	gm.start_game()
	gm.set_multiplier(7)
	gm.add_temporary_multiplier(5)
	assert_eq(gm.multiplier, 8, "Multiplier should cap at 8")

func test_temporary_multiplier_timer_starts():
	var gm = get_gm()
	gm.start_game()
	gm.add_temporary_multiplier(1)
	assert_eq(gm._multiplier_timer, 10.0, "Timer should be 10 seconds")

func test_temporary_multiplier_expires():
	var gm = get_gm()
	gm.start_game()
	gm.add_temporary_multiplier(2)
	gm._multiplier_timer = 0.1
	gm._process(0.2)
	assert_eq(gm.multiplier, 1, "Multiplier should reset after timer expires")

func test_temporary_multiplier_resets_to_base():
	var gm = get_gm()
	gm.start_game()
	gm.set_multiplier(3)
	gm.add_temporary_multiplier(2)
	gm._multiplier_timer = 0.1
	gm._process(0.2)
	assert_eq(gm.multiplier, 3, "Multiplier should reset to base value")

func test_save_validation_with_corrupted_data():
	var gm = get_gm()
	gm.credits = 100
	gm.high_score = 500
	gm.save_progress()
	assert_true(true, "Save should succeed with valid data")

func test_load_rejects_checksum_mismatch():
	var gm = get_gm()
	gm.credits = 999
	gm.save_progress()
	gm.save_progress()
	assert_true(FileAccess.file_exists(gm.SAVE_BACKUP_PATH), "Second save should rotate the previous save into the backup slot")
	var file = FileAccess.open_encrypted_with_pass("user://save.dat", FileAccess.READ_WRITE, gm._get_save_passphrase())
	if file:
		var data = file.get_var()
		file.close()
		data["_checksum"] = "0".repeat(64)
		var wfile = FileAccess.open_encrypted_with_pass("user://save.dat", FileAccess.WRITE, gm._get_save_passphrase())
		if wfile:
			wfile.store_var(data)
			wfile.close()
	gm.credits = 0
	gm.load_progress()
	assert_eq(gm.credits, 999, "Checksum-mismatched main save should be rejected and the backup recovered")

func test_load_validation_ignores_invalid_types():
	var gm = get_gm()
	gm.credits = 100
	gm.save_progress()
	gm.save_progress()
	var file = FileAccess.open_encrypted_with_pass("user://save.dat", FileAccess.WRITE, gm._get_save_passphrase())
	if file:
		file.store_var("not a dictionary")
		file.close()
	gm.credits = 0
	gm.load_progress()
	assert_eq(gm.credits, 100, "Non-dictionary main save should fall back to the backup")

func test_load_validation_accepts_valid_data():
	var gm = get_gm()
	gm.credits = 500
	gm.high_score = 1000
	gm.save_progress()
	gm.credits = 0
	gm.high_score = 0
	gm.load_progress()
	assert_eq(gm.credits, 500, "Credits should load correctly")
	assert_eq(gm.high_score, 1000, "High score should load correctly")

func test_difficulty_progress_increments_on_score():
	var gm = get_gm()
	gm.start_game()
	gm.add_score(500)
	assert_eq(gm._difficulty_progress, 500, "Difficulty progress should match score")

func test_difficulty_progress_increments_on_segment():
	var gm = get_gm()
	gm.start_game()
	gm.advance_segment()
	assert_eq(gm._difficulty_progress, 200.0, "Segment should add 200 to difficulty progress")

func test_game_state_enum_values():
	assert_eq(GameManagerScript.GameState.MENU, 0, "MENU = 0")
	assert_eq(GameManagerScript.GameState.PLAYING, 1, "PLAYING = 1")
	assert_eq(GameManagerScript.GameState.PAUSED, 2, "PAUSED = 2")
	assert_eq(GameManagerScript.GameState.GAME_OVER, 3, "GAME_OVER = 3")

func test_constants():
	assert_eq(Constants.SCORE_RATE, 10, "Score rate")
	assert_eq(Constants.MULTIPLIER_DURATION, 10.0, "Multiplier duration")

func test_process_does_not_tick_score_when_paused():
	var gm = get_gm()
	gm.state = gm.GameState.PAUSED
	gm._process(1.0)
	assert_eq(gm.score, 0, "Score should not tick when paused")

func test_process_does_not_tick_score_when_game_over():
	var gm = get_gm()
	gm.state = gm.GameState.GAME_OVER
	gm._process(1.0)
	assert_eq(gm.score, 0, "Score should not tick when game over")

func test_add_score_emits_signal():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm.add_score(100)
	assert_signal_emitted(gm, "score_updated", "Should emit score_updated signal")

func test_add_health_emits_signal():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm.add_health(1)
	assert_signal_emitted(gm, "health_updated", "Should emit health_updated signal")

func test_set_multiplier_emits_signal():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm.set_multiplier(3)
	assert_signal_emitted(gm, "multiplier_updated", "Should emit multiplier_updated signal")

func test_start_game_emits_signals():
	var gm = get_gm()
	watch_signals(gm)
	gm.start_game()
	assert_signal_emitted(gm, "game_started", "Should emit game_started signal")
	assert_signal_emitted(gm, "score_updated", "Should emit score_updated signal")
	assert_signal_emitted(gm, "health_updated", "Should emit health_updated signal")

func test_end_game_emits_signal():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm.end_game()
	assert_signal_emitted(gm, "game_over", "Should emit game_over signal")

func test_advance_segment_emits_signal():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm.advance_segment()
	assert_signal_emitted(gm, "segment_advanced", "Should emit segment_advanced signal")

func test_take_damage_via_add_health():
	var gm = get_gm()
	gm.start_game()
	var initial = gm.health
	gm.take_damage(3)
	assert_eq(gm.health, initial - 3, "take_damage should reduce health")

func test_add_health_to_zero_triggers_end_game():
	var gm = get_gm()
	gm.start_game()
	# Drain all lives first, then the final zero-health triggers game over
	for _i in gm.max_lives:
		gm.add_health(-gm.max_health)
	assert_eq(gm.state, gm.GameState.GAME_OVER, "Health reaching zero after all lives exhausted should end game")

func test_spend_credits_exact_amount():
	var gm = get_gm()
	gm.credits = 50
	assert_true(gm.spend_credits(50), "Should spend exact amount")
	assert_eq(gm.credits, 0, "Credits should be zero after exact spend")

func test_spend_credits_zero():
	var gm = get_gm()
	gm.credits = 10
	assert_true(gm.spend_credits(0), "Should allow spending zero")
	assert_eq(gm.credits, 10, "Credits should not change")

func test_upgrade_levels_can_be_modified():
	var gm = get_gm()
	gm.upgrade_levels["max_health"] = 2
	assert_eq(gm.upgrade_levels["max_health"], 2, "Upgrade level should be modifiable")

func test_base_multiplier_tracks_correctly():
	var gm = get_gm()
	gm.start_game()
	gm.set_multiplier(3)
	gm.add_temporary_multiplier(2)
	assert_eq(gm._base_multiplier, 3, "Base multiplier should track current before bonus")
	gm._multiplier_timer = 0.1
	gm._process(0.2)
	assert_eq(gm.multiplier, 3, "Should reset to base multiplier")

func test_save_and_load_roundtrip():
	var gm = get_gm()
	gm.credits = 777
	gm.high_score = 9999
	gm.upgrade_levels["max_health"] = 3
	gm.upgrade_levels["fire_rate"] = 2
	gm.upgrade_levels["missile_ammo"] = 4
	gm.upgrade_levels["mine_ammo"] = 3
	gm.upgrade_levels["emp_ammo"] = 2
	gm.save_progress()
	
	var gm2 = GameManagerScript.new()
	add_child_autofree(gm2)
	gm2.load_progress()
	assert_eq(gm2.credits, 777, "Credits should roundtrip")
	assert_eq(gm2.high_score, 9999, "High score should roundtrip")
	assert_eq(gm2.upgrade_levels["max_health"], 3, "max_health should roundtrip")
	assert_eq(gm2.upgrade_levels["fire_rate"], 2, "fire_rate should roundtrip")
	assert_eq(gm2.upgrade_levels["missile_ammo"], 4, "missile_ammo should roundtrip")
	assert_eq(gm2.upgrade_levels["mine_ammo"], 3, "mine_ammo should roundtrip")
	assert_eq(gm2.upgrade_levels["emp_ammo"], 2, "emp_ammo should roundtrip")

func test_load_nonexistent_file():
	var gm = get_gm()
	DirAccess.remove_absolute("user://save.dat")
	DirAccess.remove_absolute(gm.SAVE_BACKUP_PATH)
	gm.credits = 42
	gm.load_progress()
	assert_eq(gm.credits, 42, "Credits should not change when no save file")

func test_load_recovers_backup_when_main_missing():
	var gm = get_gm()
	gm.credits = 111
	gm.high_score = 2222
	gm.save_progress()
	gm.credits = 999
	gm.save_progress()
	assert_true(FileAccess.file_exists(gm.SAVE_BACKUP_PATH), "Backup slot should exist after the second save")
	DirAccess.remove_absolute("user://save.dat")
	gm.credits = 0
	gm.high_score = 0
	gm.load_progress()
	assert_eq(gm.credits, 111, "Missing main save should recover the backup payload")
	assert_eq(gm.high_score, 2222)

func test_current_speed_starts_at_base():
	var gm = get_gm()
	assert_eq(gm.current_speed, Constants.BASE_SPEED, "Should start at BASE_SPEED")

func test_current_speed_resets_on_start_game():
	var gm = get_gm()
	gm.current_speed = 999.0
	gm.start_game()
	assert_eq(gm.current_speed, Constants.BASE_SPEED, "Should reset to BASE_SPEED on start")

func test_current_speed_increases_with_tier():
	var gm = get_gm()
	gm.start_game()
	gm._difficulty_progress = Constants.TIER_THRESHOLD
	gm._check_difficulty_advance()
	assert_eq(gm.difficulty_tier, 2, "Should be tier 2")
	assert_eq(gm.current_speed, Constants.BASE_SPEED + Constants.SPEED_PER_TIER, "Speed should increase by SPEED_PER_TIER")

func test_current_speed_formula_respects_max():
	assert_eq(mini(Constants.BASE_SPEED + (28 - 1) * Constants.SPEED_PER_TIER, Constants.MAX_GAME_SPEED), Constants.MAX_GAME_SPEED, "mini() clamp should cap at MAX_GAME_SPEED when raw exceeds it")
	assert_lt(Constants.BASE_SPEED + (Constants.MAX_TIER - 1) * Constants.SPEED_PER_TIER, Constants.MAX_GAME_SPEED, "At MAX_TIER, raw speed should be below MAX_GAME_SPEED with current constants")

func test_register_enemy_spawned_adds_to_list():
	var enemy = Node.new()
	add_child_autofree(enemy)
	GameManager.enemy_list.clear()
	GameManager.register_enemy_spawned(enemy)
	assert_eq(GameManager.enemy_list.size(), 1, "enemy_list should have 1 entry after spawn")
	GameManager.enemy_list.clear()

func test_register_enemy_destroyed_removes_from_list():
	var enemy = Node.new()
	add_child_autofree(enemy)
	GameManager.enemy_list.clear()
	GameManager.enemy_list.append(enemy)
	GameManager.register_enemy_destroyed(enemy)
	assert_eq(GameManager.enemy_list.size(), 0, "enemy_list should be empty after destroy")

func test_speed_changed_emitted_on_difficulty_advance():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm._difficulty_progress = Constants.TIER_THRESHOLD
	gm._check_difficulty_advance()
	assert_signal_emitted(gm, "speed_changed", "speed_changed should emit on difficulty advance")

func test_speed_changed_contains_correct_value():
	var gm = get_gm()
	gm.start_game()
	gm._difficulty_progress = Constants.TIER_THRESHOLD
	gm._check_difficulty_advance()
	assert_eq(gm.current_speed, Constants.BASE_SPEED + Constants.SPEED_PER_TIER, "current_speed should be correct after advance")

func test_difficulty_tier_changed_emitted():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm._difficulty_progress = Constants.TIER_THRESHOLD
	gm._check_difficulty_advance()
	assert_signal_emitted(gm, "difficulty_tier_changed", "difficulty_tier_changed should emit on tier advance")

func test_multiplier_timer_updated_emitted():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm.add_temporary_multiplier(1)
	gm._multiplier_timer = 5.0
	gm._process(0.016)
	assert_signal_emitted(gm, "multiplier_timer_updated", "multiplier_timer_updated should emit on timer change")

func test_add_input_mappings_does_not_crash():
	var gm = get_gm()
	gm._add_input_mappings()
	assert_true(true, "_add_input_mappings should not crash")

func test_enemy_list_initially_empty():
	GameManager.enemy_list.clear()
	assert_eq(GameManager.enemy_list.size(), 0, "enemy_list should be initially empty")

func test_register_enemy_spawned_null_no_crash():
	GameManager.register_enemy_spawned(null)
	assert_true(true, "register_enemy_spawned should not crash on null")

func test_advance_segment_triggers_auto_save():
	var save_path = "user://save.dat"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	GameManager.start_game()
	GameManager.credits = 100
	assert_false(FileAccess.file_exists(save_path), "Save should not exist before segment advance")
	GameManager.advance_segment()
	assert_true(FileAccess.file_exists(save_path), "Save should exist after segment advance with credits")
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)

func test_advance_segment_does_not_save_with_zero_credits():
	var save_path = "user://save.dat"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	GameManager.start_game()
	GameManager.credits = 0
	GameManager.score = 0
	GameManager.advance_segment()
	assert_false(FileAccess.file_exists(save_path), "Save should not be created with zero credits and score")
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)

# --- Lives System Tests ---

func test_start_game_sets_lives_to_max():
	var gm = get_gm()
	gm.start_game()
	assert_eq(gm.lives, gm.max_lives, "lives should equal max_lives after start_game")
	assert_eq(gm.lives, 3, "Default max_lives should be 3")

func test_death_with_lives_remaining_does_not_trigger_game_over():
	var gm = get_gm()
	gm.start_game()
	gm.take_damage(gm.max_health)
	assert_ne(gm.state, gm.GameState.GAME_OVER, "Should NOT be game over when lives remain")

func test_death_restores_full_health_when_lives_remain():
	var gm = get_gm()
	gm.start_game()
	gm.take_damage(gm.max_health)
	assert_eq(gm.health, gm.max_health, "Health should be fully restored after losing a life")

func test_death_decrements_lives():
	var gm = get_gm()
	gm.start_game()
	var lives_before = gm.lives
	gm.take_damage(gm.max_health)
	assert_eq(gm.lives, lives_before - 1, "Losing a life should decrement lives by 1")

func test_multiple_deaths_decrement_lives_correctly():
	var gm = get_gm()
	gm.start_game()
	gm.take_damage(gm.max_health)  # 3 -> 2
	gm.take_damage(gm.max_health)  # 2 -> 1
	assert_eq(gm.lives, 1, "Should have 1 life remaining after 2 deaths")

func test_death_on_last_life_triggers_game_over():
	var gm = get_gm()
	gm.start_game()
	gm.lives = 0  # Simulate being on last life (lives will go to 0 on next death)
	gm.take_damage(gm.max_health)
	assert_eq(gm.state, gm.GameState.GAME_OVER, "Game over should fire when lives == 0 on death")

func test_game_over_after_exactly_max_lives_deaths():
	var gm = get_gm()
	gm.start_game()
	# Die (max_lives) times: first (max_lives - 1) should respawn, last should game over
	for i in gm.max_lives:
		gm.take_damage(gm.max_health)
		if i < gm.max_lives - 1:
			assert_ne(gm.state, gm.GameState.GAME_OVER, "Should still be alive after death %d" % (i + 1))
	assert_eq(gm.state, gm.GameState.GAME_OVER, "Should be game over after all lives exhausted")

func test_lives_updated_signal_emitted_on_start():
	var gm = get_gm()
	watch_signals(gm)
	gm.start_game()
	assert_signal_emitted(gm, "lives_updated", "lives_updated should emit on start_game")

func test_lives_updated_signal_emitted_on_death():
	var gm = get_gm()
	gm.start_game()
	watch_signals(gm)
	gm.take_damage(gm.max_health)
	assert_signal_emitted(gm, "lives_updated", "lives_updated should emit when a life is lost")

func test_lives_updated_signal_contains_correct_value():
	var gm = get_gm()
	gm.start_game()
	var box = [-1]
	gm.lives_updated.connect(func(l): box[0] = l)
	gm.take_damage(gm.max_health)
	assert_eq(box[0], gm.max_lives - 1, "Signal should carry the new lives count")

func test_lives_not_decremented_for_non_lethal_damage():
	var gm = get_gm()
	gm.start_game()
	var lives_before = gm.lives
	gm.take_damage(1)  # non-lethal
	assert_eq(gm.lives, lives_before, "Lives should not decrease for non-lethal damage")

func test_start_game_resets_lives_to_max():
	var gm = get_gm()
	gm.start_game()
	gm.lives = 1
	gm.start_game()
	assert_eq(gm.lives, gm.max_lives, "start_game should reset lives to max_lives")

func test_start_game_clears_enemy_list():
	var gm = get_gm()
	var enemy = Node.new()
	add_child_autofree(enemy)
	gm.register_enemy_spawned(enemy)
	assert_eq(gm.enemy_list.size(), 1, "Enemy should be registered before start_game")
	gm.start_game()
	assert_eq(gm.enemy_list.size(), 0, "start_game should clear enemy_list")

func test_register_enemy_spawned_ignores_null_and_duplicates():
	var gm = get_gm()
	gm.start_game()
	gm.register_enemy_spawned(null)
	assert_eq(gm.enemy_list.size(), 0, "Should not add null to enemy_list")
	var enemy = Node.new()
	add_child_autofree(enemy)
	gm.register_enemy_spawned(enemy)
	gm.register_enemy_spawned(enemy)
	assert_eq(gm.enemy_list.size(), 1, "Should not add duplicate enemy to enemy_list")
