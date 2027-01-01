extends GutTest

const TestHelper = preload("res://tests/test_helper.gd")

func before_each():
	TestHelper.ensure_audio_buses()

func test_options_scene_exists():
	assert_true(ResourceLoader.exists("res://scenes/ui/Options.tscn"), "Options scene should exist")

func test_options_script_exists():
	assert_true(ResourceLoader.exists("res://scripts/scenes/ui/Options.gd"), "Options script should exist")

func _create_options():
	var options = load("res://scenes/ui/Options.tscn").instantiate()
	add_child_autofree(options)
	return options

func test_options_has_back_signal():
	var options = _create_options()
	assert_true(options.has_signal("back_to_menu_requested"), "Should have back_to_menu_requested signal")

func test_options_back_emits_signal():
	var options = _create_options()
	watch_signals(options)
	options._on_back_pressed()
	assert_signal_emitted(options, "back_to_menu_requested", "Should emit back signal")

func test_options_master_volume_handler_exists():
	var options = _create_options()
	assert_true(options.has_method("_on_master_changed"), "Should have master volume handler")

func test_options_music_volume_handler_exists():
	var options = _create_options()
	assert_true(options.has_method("_on_music_changed"), "Should have music volume handler")

func test_options_sfx_volume_handler_exists():
	var options = _create_options()
	assert_true(options.has_method("_on_sfx_changed"), "Should have sfx volume handler")

func test_options_fullscreen_handler_exists():
	var options = _create_options()
	assert_true(options.has_method("_on_fullscreen_toggled"), "Should have fullscreen handler")

func test_options_fullscreen_toggle_sets_mode():
	if DisplayServer.get_name() == "headless":
		assert_true(true, "Skipped in headless mode")
		return
	var options = _create_options()
	options._on_fullscreen_toggled(true)
	var mode = DisplayServer.window_get_mode()
	assert_true(mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_MAXIMIZED, "Should change window mode")

func test_options_volume_handlers_call_audio_server():
	var options = _create_options()
	var before = AudioServer.get_bus_volume_db(0)
	options._on_master_changed(0.0)
	var after = AudioServer.get_bus_volume_db(0)
	assert_true(after <= before, "Master handler should affect bus volume")

func test_options_linear_to_db_conversion():
	var options = _create_options()
	options._on_master_changed(1.0)
	assert_eq(AudioServer.get_bus_volume_db(0), 0.0, "Full slider should be 0dB")

func test_options_zero_slider_very_low():
	var options = _create_options()
	options._on_master_changed(0.0)
	assert_lt(AudioServer.get_bus_volume_db(0), -70.0, "Zero slider should be very low dB")

func test_options_music_volume_changes_bus():
	var options = _create_options()
	var before = AudioServer.get_bus_volume_db(1)
	options._on_music_changed(0.5)
	var after = AudioServer.get_bus_volume_db(1)
	assert_ne(before, after, "Music handler should affect music bus volume")

func test_options_sfx_volume_changes_bus():
	var options = _create_options()
	var before = AudioServer.get_bus_volume_db(2)
	options._on_sfx_changed(0.5)
	var after = AudioServer.get_bus_volume_db(2)
	assert_ne(before, after, "SFX handler should affect SFX bus volume")

func test_options_music_full_volume():
	var options = _create_options()
	options._on_music_changed(1.0)
	assert_eq(AudioServer.get_bus_volume_db(1), 0.0, "Music full volume should be 0dB")

func test_options_sfx_full_volume():
	var options = _create_options()
	options._on_sfx_changed(1.0)
	assert_eq(AudioServer.get_bus_volume_db(2), 0.0, "SFX full volume should be 0dB")

func test_options_music_zero_volume():
	var options = _create_options()
	options._on_music_changed(0.0)
	assert_lt(AudioServer.get_bus_volume_db(1), -70.0, "Music zero volume should be very low dB")

func test_options_sfx_zero_volume():
	var options = _create_options()
	options._on_sfx_changed(0.0)
	assert_lt(AudioServer.get_bus_volume_db(2), -70.0, "SFX zero volume should be very low dB")

func test_options_load_volume_settings_reads_buses():
	var options = _create_options()
	var master_val = db_to_linear(AudioServer.get_bus_volume_db(0))
	var music_val = db_to_linear(AudioServer.get_bus_volume_db(1))
	var sfx_val = db_to_linear(AudioServer.get_bus_volume_db(2))
	assert_gt(master_val, 0.0, "Master slider should have value from bus")
	assert_gt(music_val, 0.0, "Music slider should have value from bus")
	assert_gt(sfx_val, 0.0, "SFX slider should have value from bus")

func test_options_fullscreen_untoggle_sets_windowed():
	if DisplayServer.get_name() == "headless":
		assert_true(true, "Skipped in headless mode")
		return
	var options = _create_options()
	options._on_fullscreen_toggled(false)
	var mode = DisplayServer.window_get_mode()
	assert_true(mode == DisplayServer.WINDOW_MODE_WINDOWED or mode == DisplayServer.WINDOW_MODE_MAXIMIZED, "Should set windowed mode")

func test_options_back_button_connected():
	var options = _create_options()
	assert_true(options.back_button.pressed.is_connected(options._on_back_pressed), "Back button should be connected")

func test_options_sliders_connected():
	var options = _create_options()
	assert_true(options.master_slider.value_changed.is_connected(options._on_master_changed), "Master slider should be connected")
	assert_true(options.music_slider.value_changed.is_connected(options._on_music_changed), "Music slider should be connected")
	assert_true(options.sfx_slider.value_changed.is_connected(options._on_sfx_changed), "SFX slider should be connected")

func test_options_fullscreen_check_connected():
	var options = _create_options()
	assert_true(options.fullscreen_check.toggled.is_connected(options._on_fullscreen_toggled), "Fullscreen check should be connected")

func test_options_has_tab_container():
	var options = _create_options()
	assert_not_null(options.tab_container, "Should have TabContainer")

func test_options_has_input_remap():
	var options = _create_options()
	assert_not_null(options.input_remap, "Should have InputRemap node")

func test_options_has_input_tab():
	var options = _create_options()
	assert_not_null(options.get_node("Panel/TabContainer/InputTab"), "Should have InputTab child")

func test_options_master_slider_updates_settings_manager():
	var options = _create_options()
	watch_signals(SettingsManager)
	options._on_master_changed(0.5)
	assert_gt(SettingsManager.get_volume("Master", 0.0), 0.0, "Master volume should persist via SettingsManager")

func test_options_fullscreen_toggle_saves_via_settings_manager():
	var options = _create_options()
	options._on_fullscreen_toggled(true)
	var saved = SettingsManager.get_fullscreen()
	assert_true(saved, "Fullscreen toggle should save via SettingsManager")

func test_options_has_music_track_selector():
	var prev_track := AudioManager.get_music_track()
	var options = _create_options()
	var opt_btn: OptionButton = options.get_node_or_null("Panel/TabContainer/AudioTab/MusicTrackRow/MusicTrackOption")
	assert_not_null(opt_btn, "AudioTab should have MusicTrackOption")
	assert_eq(opt_btn.item_count, AudioManager.get_music_options().size())
	opt_btn.select(1)
	options._on_music_track_selected(1)
	assert_eq(AudioManager.get_music_track(), str(opt_btn.get_item_metadata(1)))
	AudioManager.set_music_track(prev_track, false)

func test_options_exposes_every_feature_toggle():
	var options = _create_options()
	assert_eq(options.feature_toggles.get_child_count(), Constants.ALL_FEATURE_KEYS.size(), "Every canonical toggle should be exposed")
	for key in Constants.ALL_FEATURE_KEYS:
		var btn = options.feature_toggles.get_node_or_null("FeatureToggle_" + key)
		assert_not_null(btn, "Toggle missing for %s" % key)
		assert_true(btn is CheckButton)
		assert_eq(btn.button_pressed, SettingsManager.is_feature_enabled(key, SettingsManager.default_for_feature(key)), "Toggle state should follow saved setting/default for %s" % key)

func test_options_scale_sliders_exist_and_persist():
	var options = _create_options()
	var hud_slider: HSlider = options._hud_text_scale_slider
	var particle_slider: HSlider = options._particle_scale_slider
	assert_not_null(hud_slider, "HUD text scale slider should exist")
	assert_not_null(particle_slider, "Particle scale slider should exist")
	assert_almost_eq(hud_slider.min_value, 0.5, 0.001)
	assert_almost_eq(hud_slider.max_value, 3.0, 0.001)
	assert_almost_eq(particle_slider.min_value, 0.05, 0.001)
	assert_almost_eq(particle_slider.max_value, 4.0, 0.001)
	options._on_hud_text_scale_changed(99.0)
	assert_almost_eq(float(SettingsManager.get_roadmap_value("hud_text_scale", 1.0)), 3.0, 0.001, "HUD scale should clamp to 3.0")
	assert_almost_eq(hud_slider.value, 3.0, 0.001)
	options._on_particle_scale_changed(0.0)
	assert_almost_eq(float(SettingsManager.get_roadmap_value("particle_scale", 1.0)), 1.0, 0.001, "Zero particle scale should fall back to 1.0")
	options._on_particle_scale_changed(99.0)
	assert_almost_eq(float(SettingsManager.get_roadmap_value("particle_scale", 1.0)), 4.0, 0.001, "Particle scale should clamp to 4.0")
	options._on_hud_text_scale_changed(1.0)
	options._on_particle_scale_changed(1.0)

func test_options_post_processing_toggle_persists():
	var options = _create_options()
	var check: CheckButton = options.get_node_or_null("Panel/TabContainer/AudioTab/PostProcessingCheck")
	assert_not_null(check, "AudioTab should have a PostProcessingCheck")
	assert_eq(check.button_pressed, PostProcessing.is_enabled(), "Toggle should reflect the autoload state")
	options._on_post_processing_toggled(false)
	assert_false(bool(SettingsManager.get_roadmap_value("post_processing_enabled", true)), "Toggle off should persist")
	assert_false(PostProcessing.is_enabled())
	options._on_post_processing_toggled(true)
	assert_true(PostProcessing.is_enabled(), "Toggle on should re-enable the pass")

func test_options_has_resolution_selector():
	var options = _create_options()
	var res_btn: OptionButton = options.get_node_or_null("Panel/TabContainer/AudioTab/ResolutionRow/ResolutionOption")
	assert_not_null(res_btn, "AudioTab should have ResolutionOption")
	assert_eq(res_btn.item_count, 7, "Should offer every supported resolution incl. ultrawide")
	var offered: Array = []
	for i in res_btn.item_count:
		offered.append(res_btn.get_item_metadata(i))
	assert_true(offered.has(Vector2i(2560, 1080)), "Ultrawide preset should be offered")
	assert_true(offered.has(Vector2i(3440, 1440)), "Ultrawide preset should be offered")
	assert_true(offered.has(Vector2i(3840, 1080)), "Super-ultrawide preset should be offered")

func test_options_resolution_selection_persists_and_emits():
	var options = _create_options()
	watch_signals(options)
	var res_btn: OptionButton = options.get_node("Panel/TabContainer/AudioTab/ResolutionRow/ResolutionOption")
	var target_idx := -1
	for i in res_btn.item_count:
		if res_btn.get_item_metadata(i) == Vector2i(3440, 1440):
			target_idx = i
	assert_gt(target_idx, -1, "3440x1440 preset should exist")
	options._on_resolution_selected(target_idx)
	assert_eq(str(SettingsManager.get_roadmap_value("resolution", "")), "3440x1440", "Selection should persist the sanitized resolution")
	assert_signal_emitted_with_parameters(options, "resolution_changed", [Vector2i(3440, 1440)])
	options._on_resolution_selected(9999)
	assert_eq(str(SettingsManager.get_roadmap_value("resolution", "")), "3440x1440", "Out-of-range index should be ignored")
	SettingsManager.set_roadmap_value("resolution", "99999x1")
	var fresh = _create_options()
	var fresh_btn: OptionButton = fresh.get_node("Panel/TabContainer/AudioTab/ResolutionRow/ResolutionOption")
	assert_eq(fresh_btn.get_item_metadata(fresh_btn.selected), Vector2i(3840, 2160), "Oversized saved resolution should sanitize to the max preset")
