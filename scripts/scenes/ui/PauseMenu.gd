extends CanvasLayer

const LocalizationUtilScript = preload("res://scripts/utils/LocalizationUtil.gd")

signal resume_requested
signal options_requested
signal quit_requested

@onready var panel: Panel = $Panel
@onready var resume_btn: Button = $Panel/VBox/ResumeButton
@onready var options_btn: Button = $Panel/VBox/OptionsButton
@onready var quit_btn: Button = $Panel/VBox/QuitButton

func _apply_localized_texts() -> void:
	var title := get_node_or_null("Panel/Title") as Label
	if title:
		title.text = LocalizationUtilScript.t("R2DE_PAUSED")
	resume_btn.text = LocalizationUtilScript.t("R2DE_RESUME")
	options_btn.text = LocalizationUtilScript.t("R2DE_OPTIONS_TITLE")
	quit_btn.text = LocalizationUtilScript.t("R2DE_QUIT_TO_MENU")

func _ready() -> void:
	_apply_localized_texts()
	resume_btn.pressed.connect(_on_resume)
	options_btn.pressed.connect(_on_options)
	quit_btn.pressed.connect(_on_quit)

func _on_resume() -> void:
	resume_requested.emit()

func _on_options() -> void:
	options_requested.emit()

func _on_quit() -> void:
	quit_requested.emit()
