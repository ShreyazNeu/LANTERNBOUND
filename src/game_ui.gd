class_name GameUI
extends Control
## Screen UI for Lanternbound. Fixed authored coordinates in the 960x640 logical viewport.

signal command(action: String, data: Variant)

const INK := Color("#071720")
const PANEL := Color("#102932")
const PANEL_DEEP := Color("#0a1d29")
const BORDER := Color("#31505a")
const TEXT := Color("#eee5d2")
const MUTE := Color("#9ebbb9")
const GOLD := Color("#eac27a")
const TEAL := Color("#5bd9ca")
const RED := Color("#dc776b")
const TITLE_FONT = preload("res://assets/ui/title.ttf")
const MONO_FONT = preload("res://assets/ui/mono.ttf")
const BODY_FONT = preload("res://assets/ui/body.ttf")
const TITLE_ART = preload("res://assets/ui/title_scene.png")

var _screen: String = "title"
var _payload: Dictionary = {}
var _submenu: String = ""
var _settings: Dictionary = {"volume": 0.7, "music_enabled": true, "reduced_motion": false, "assist": false}
var _hud: Dictionary = {}
var _toast_message: String = ""
var _toast_time: float = 0.0
var _float_time: float = 0.0
var _initial_focus: Button
var _allow_assist: bool = true
var _campaign: String = "story"
var _stage_count: int = 6
var _shard_total: int = 36
var _journal_page: int = 0
var _revisit_index: int = -1
var _screen_tween: Tween
var _touch_active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)


func _process(delta: float) -> void:
	_float_time += delta
	if _toast_time > 0.0:
		_toast_time = maxf(0.0, _toast_time - delta)
		if _toast_time <= 0.0:
			_toast_message = ""
			queue_redraw()
	if (_screen == "title" and _submenu == "" and not bool(_settings.get("reduced_motion", false))):
		queue_redraw()


## Called by root when the game enters a screen state.
## New game data may include settings, continue data, stage metadata and stats.
func mode(screen: String, data: Dictionary = {}) -> void:
	var previous: String = _screen
	_screen = screen
	_payload = data.duplicate(true)
	if data.has("campaign"):
		_campaign = str(data["campaign"])
	elif screen == "title":
		_campaign = "story"
	if data.has("revisit_index"):
		_revisit_index = int(data["revisit_index"])
	elif screen == "title":
		_revisit_index = -1
	if data.has("count"):
		_stage_count = clampi(int(data["count"]), 1, 9)
	elif screen == "title":
		_stage_count = 6
	if data.has("shard_total"):
		_shard_total = maxi(1, int(data["shard_total"]))
	elif _campaign != "revisit":
		_shard_total = 19 if _campaign == "trials" else 36
	_submenu = ""
	if data.has("settings") and data["settings"] is Dictionary:
		for key in data["settings"]:
			_settings[key] = data["settings"][key]
	if data.has("allow_assist"):
		_allow_assist = bool(data["allow_assist"])
	if data.has("touch_active"):
		_touch_active = bool(data["touch_active"])
	_rebuild()
	_fade_mode(previous)


## The touch layer is controlled by root and reports only actual visibility.
func set_touch_active(shown: bool) -> void:
	_touch_active = shown
	queue_redraw()


## Purely visual, immediate screen transition. Hit targets never wait for it.
func _cancel_screen_fade() -> void:
	if is_instance_valid(_screen_tween):
		_screen_tween.kill()
	_screen_tween = null
	modulate.a = 1.0


func _fade_mode(previous: String) -> void:
	_cancel_screen_fade()
	if previous == _screen or _screen == "playing" or not is_inside_tree() or bool(_settings.get("reduced_motion", false)):
		return
	modulate.a = 0.72
	_screen_tween = create_tween()
	_screen_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_screen_tween.tween_property(self, "modulate:a", 1.0, 0.16)


func _exit_tree() -> void:
	_cancel_screen_fade()


## Returns true if a nested settings or guide panel absorbed Back/Escape.
func back() -> bool:
	if _submenu == "":
		return false
	_submenu = "guide" if _submenu == "journal" else ""
	_rebuild()
	return true


func toast(message: String) -> void:
	if message.strip_edges().is_empty():
		return
	_toast_message = message
	_toast_time = 3.4
	queue_redraw()


func update_hud(model) -> void:
	if model == null:
		return
	var p: Dictionary = model.player
	var lit_count: int = 0
	for beacon in model.beacons:
		if beacon.get("lit", false):
			lit_count += 1
	_hud = {
		"title": str(model.level.get("title", "Unknown waters")),
		"level": int(model.level_index),
		"hp": maxf(0.0, float(p.get("hp", 0.0))),
		"max_hp": maxf(1.0, float(p.get("max_hp", 5.0))),
		"energy": clampf(float(p.get("energy", 0.0)), 0.0, 100.0),
		"lit": lit_count,
		"beacons": int(model.beacons.size()),
		"shards": int(model.shards),
		"kills": int(model.kills),
		"objective": str(model.objective_text()) if model.has_method("objective_text") else "Light every beacon, then reach the gate.",
		"exit": bool(model.exit_unlocked()) if model.has_method("exit_unlocked") else false,
		"time": float(model.time)
	}
	if _screen == "playing":
		queue_redraw()


func _clear_controls() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_initial_focus = null


func _focus_first() -> void:
	if is_instance_valid(_initial_focus) and _initial_focus.visible and not _initial_focus.disabled:
		_initial_focus.grab_focus()


func _rebuild() -> void:
	_clear_controls()
	if _submenu == "settings":
		_build_settings()
	elif _submenu == "guide":
		_build_guide()
	elif _submenu == "credits":
		_build_credits()
	elif _submenu == "journal":
		_build_journal()
	elif _submenu == "confirm_start":
		_build_confirm_start()
	else:
		match _screen:
			"title":
				_build_title()
			"playing":
				pass
			"paused":
				_build_pause()
			"intro":
				_build_intro()
			"cleared":
				_build_cleared()
			"dead":
				_build_dead()
			"victory":
				_build_victory()
			_:
				_build_title()
	queue_redraw()
	if _initial_focus != null:
		_focus_first.call_deferred()


func _wrap_words(value: String, font: Font, px: int, width: float) -> String:
	# Fixed logical screen panels: native auto-wrap can initialize at 1px width,
	# expand the minimum height, and retain the enormous height after resizing.
	# Resolve line breaks against the bundled font metrics before adding the Label.
	var lines := PackedStringArray()
	for paragraph in value.split("\n"):
		var line: String = ""
		for word in paragraph.split(" ", false):
			var candidate: String = word if line.is_empty() else line + " " + word
			if not line.is_empty() and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
				lines.append(line)
				line = word
			else:
				line = candidate
		lines.append(line)
	return "\n".join(lines)


func _label(text_value: String, x: float, y: float, w: float, h: float,
		font: Font = BODY_FONT, font_size: int = 18, color: Color = TEXT,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		wrap: bool = false) -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", font)
	var actual_px: int = font_size
	var actual_text: String = text_value
	if wrap:
		while true:
			actual_text = _wrap_words(text_value, font, actual_px, w - 6.0)
			var line_count: int = actual_text.split("\n").size()
			var needed: float = font.get_height(actual_px) * line_count + 4.0 * maxf(0.0, float(line_count - 1))
			if needed <= h + 0.5 or actual_px <= 13:
				break
			actual_px -= 1
	lbl.add_theme_font_size_override("font_size", actual_px)
	lbl.add_theme_color_override("font_color", color)
	lbl.text = actual_text
	add_child(lbl)
	lbl.position = Vector2(x, y)
	lbl.size = Vector2(w, h)
	return lbl


func _style(fill: Color, accent: Color, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = accent
	style.border_width_top = width
	style.border_width_bottom = width
	style.border_width_left = width
	style.border_width_right = width
	style.content_margin_left = 16.0
	style.content_margin_right = 13.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 3.0
	style.anti_aliasing = false
	return style


func _button(text_value: String, x: float, y: float, w: float, h: float, action: String,
		primary: bool = false, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = Vector2(x, y)
	button.size = Vector2(w, h)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.disabled = disabled
	button.add_theme_font_override("font", TITLE_FONT)
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", INK if primary else TEXT)
	button.add_theme_color_override("font_hover_color", INK if primary else GOLD)
	button.add_theme_color_override("font_pressed_color", INK if primary else GOLD)
	button.add_theme_color_override("font_focus_color", INK if primary else GOLD)
	button.add_theme_color_override("font_disabled_color", Color("#68858b"))
	button.add_theme_stylebox_override("normal", _style(GOLD if primary else Color("#10232d"), GOLD if primary else BORDER, 2))
	button.add_theme_stylebox_override("hover", _style(Color("#ffdaa0") if primary else Color("#1a3a43"), GOLD, 2))
	button.add_theme_stylebox_override("pressed", _style(Color("#d0a660") if primary else Color("#23464a"), TEAL, 2))
	button.add_theme_stylebox_override("disabled", _style(Color("#0c212c"), Color("#223944"), 1))
	var focus_style := _style(Color.TRANSPARENT, TEAL, 3)
	focus_style.draw_center = false
	button.add_theme_stylebox_override("focus", focus_style)
	button.pressed.connect(_on_button.bind(action))
	add_child(button)
	if not disabled and _initial_focus == null:
		_initial_focus = button
	return button


func _on_button(action: String) -> void:
	if action.begins_with("revisit_"):
		var index: int = int(action.trim_prefix("revisit_"))
		var from_journal: bool = _submenu == "journal" and _screen == "title" and bool(_payload.get("revisit_unlocked", false)) and bool(_payload.get("revisit_allowed", true))
		var from_result: bool = _screen == "victory" and _campaign == "revisit" and index == _revisit_index
		if index >= 0 and index < 6 and (from_journal or from_result):
			command.emit("revisit", index)
		return
	match action:
		"start":
			if _screen == "title" and bool(_payload.get("can_continue", false)) and _submenu != "confirm_start":
				_submenu = "confirm_start"
				_rebuild()
			else:
				command.emit("start", null)
		"credits":
			_submenu = "credits"
			_rebuild()
		"journal":
			_journal_page = 0
			_submenu = "journal"
			_rebuild()
		"journal_prev":
			_journal_page = maxi(0, _journal_page - 1)
			_rebuild()
		"journal_next":
			_journal_page = mini(_journal_pages() - 1, _journal_page + 1)
			_rebuild()
		"settings":
			_submenu = "settings"
			_rebuild()
		"guide":
			_submenu = "guide"
			_rebuild()
		"back":
			back()
		"quit":
			command.emit(action, null)
		_:
			command.emit(action, null)


func _build_title() -> void:
	_label("A  LANTERN  IN  THE  DARK", 55, 49, 540, 25, MONO_FONT, 13, TEAL)
	_label("LANTERNBOUND", 51, 76, 630, 102, TITLE_FONT, 86, TEXT)
	_label("T H E  L A S T  L I G H T  B E L O W", 57, 172, 459, 27, MONO_FONT, 14, GOLD)
	_label("Six drowned districts. One final light.\nOne keeper brave enough to carry the dawn.", 58, 207, 362, 63, BODY_FONT, 17, MUTE, HORIZONTAL_ALIGNMENT_LEFT, true)
	_button("BEGIN VOYAGE", 57, 292, 290, 48, "start", true)
	_button("CONTINUE", 57, 349, 290, 44, "continue", false, not bool(_payload.get("can_continue", false)))
	_button("FIELD GUIDE", 57, 402, 290, 44, "guide")
	_button("SETTINGS", 57, 455, 290, 44, "settings")
	if not OS.has_feature("web"):
		_button("QUIT", 57, 508, 138, 40, "quit")
		_button("CREDITS", 203, 508, 144, 40, "credits")
	else:
		_button("CREDITS", 57, 508, 290, 40, "credits")
	if bool(_payload.get("trials_unlocked", false)):
		_label("AFTER  THE  DAWN", 369, 322, 224, 20, MONO_FONT, 12, TEAL)
		_button("CONTINUE ECHO" if bool(_payload.get("can_continue_trials", false)) else "ECHO TRIALS", 369, 349, 228, 44, "trials")
		_label("SEPARATE CHECKPOINT" if bool(_payload.get("can_continue_trials", false)) else "THREE ARENAS  /  ENDGAME", 369, 399, 230, 23, MONO_FONT, 11, MUTE)
		if float(_payload.get("best_trial_time", 0.0)) > 0.0:
			_label("BEST ECHO  %s" % _format_time(float(_payload.get("best_trial_time", 0.0))), 369, 425, 228, 24, MONO_FONT, 11, GOLD)
	else:
		_label("ECHO TRIALS  /  LOCKED", 369, 349, 230, 20, MONO_FONT, 11, MUTE)
		_label("Finish the story to unlock.", 369, 373, 230, 25, BODY_FONT, 14, MUTE)
	if int(_payload.get("completed_runs", 0)) > 0:
		_label("BEST DIVE  %s" % _format_time(float(_payload.get("best_time", 0.0))), 369, 511, 235, 33, MONO_FONT, 12, GOLD)
	_label("ORIGINAL  PIXEL  ADVENTURE  /  V1.0", 58, 587, 530, 22, MONO_FONT, 12, Color("#739591"))
	_label("KEYBOARD / PAD / TOUCH", 664, 587, 238, 22, MONO_FONT, 11, Color("#86a9a6"), HORIZONTAL_ALIGNMENT_RIGHT)


func _modal_header(kicker: String, headline: String, sub: String = "") -> void:
	_label(kicker, 211, 145, 538, 24, MONO_FONT, 13, TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_label(headline, 196, 176, 568, 67, TITLE_FONT, 50, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	if not sub.is_empty():
		_label(sub, 222, 244, 516, 44, BODY_FONT, 18, MUTE, HORIZONTAL_ALIGNMENT_CENTER, true)


func _build_intro() -> void:
	var index: int = int(_payload.get("stage_index", _payload.get("level_index", 0)))
	var count: int = int(_payload.get("count", _payload.get("stage_count", _stage_count)))
	var kicker: String = "DISTRICT  PRACTICE" if _campaign == "revisit" else "%s  %02d  /  %02d" % ["ECHO" if _campaign == "trials" else "DIVE", index + 1, count]
	_modal_header(kicker, str(_payload.get("title", "Into the deep")), str(_payload.get("subtitle", "")))
	_label(str(_payload.get("intro", "Carry the lantern through the dark. Light the lost beacons and find the gate.")),
		228, 290, 504, 95, BODY_FONT, 20, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_button("ENTER DISTRICT" if _campaign == "revisit" else ("ENTER THE ECHO" if _campaign == "trials" else "ENTER THE DEPTHS"), 315, 420, 330, 49, "next", true)


func _build_pause() -> void:
	var heading: String = "PRACTICE PAUSED" if _campaign == "revisit" else ("ECHO PAUSED" if _campaign == "trials" else "VOYAGE PAUSED")
	var message: String = "Resume here. Return to title ends this practice." if _campaign == "revisit" else ("Resume here. From title, Continue Echo restarts this arena." if _campaign == "trials" else "Resume here. From title, Continue restarts this district.")
	_modal_header("TAKE  A  BREATH", heading, message)
	_button("RESUME", 315, 302, 330, 47, "resume", true)
	_button("FIELD GUIDE", 315, 356, 330, 42, "guide")
	_button("SETTINGS", 315, 405, 330, 42, "settings")
	_button("RETURN TO TITLE", 315, 454, 330, 42, "menu")


func _build_cleared() -> void:
	var memory_name: String = str(_payload.get("new_memory", ""))
	var cleared_subtitle: String = "Memory recovered: " + memory_name if not memory_name.is_empty() else ("Arena survived. Another echo remains." if _campaign == "trials" else "A little more of the city remembers you.")
	_modal_header("%s  %02d  /  %02d  |  LIGHT RESTORED" % ["ECHO" if _campaign == "trials" else "DEPTH", int(_payload.get("stage_index", 0)) + 1, int(_payload.get("count", _stage_count))], str(_payload.get("title", "BEACON RELIT")), cleared_subtitle)
	_label(str(_payload.get("outro", "The gate opens. A new depth calls.")), 220, 280, 520, 90,
		BODY_FONT, 19, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_label("SHARDS  %02d     /     FOES  %02d" % [int(_payload.get("shards", _hud.get("shards", 0))), int(_payload.get("kills", _hud.get("kills", 0)))],
		220, 374, 520, 34, MONO_FONT, 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_button("NEXT ECHO" if _campaign == "trials" else "DESCEND", 315, 427, 330, 49, "next", true)


func _build_dead() -> void:
	_modal_header("THE  LIGHT  FALTERS", "A CHILL IN THE DEEP", "Even the brightest flame struggles beneath the tide.")
	_label(("Try this district again. Falls this practice: %d." if _campaign == "revisit" else ("Take on this echo again. Falls this trial: %d." if _campaign == "trials" else "The completed lights of earlier dives remain. You can try this dive again. Falls this voyage: %d.")) % int(_payload.get("deaths", 1)), 228, 285, 504, 84,
		BODY_FONT, 19, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_button("TRY DISTRICT AGAIN" if _campaign == "revisit" else ("TRY THIS ECHO AGAIN" if _campaign == "trials" else "TRY THIS DIVE AGAIN"), 315, 394, 330, 49, "retry", true)
	_button("RETURN TO TITLE", 315, 452, 330, 42, "menu")


func _build_victory() -> void:
	if _campaign == "revisit":
		_build_revisit_result()
		return
	_modal_header("THREE  ARENAS  CONQUERED" if _campaign == "trials" else "THE  LAST  LIGHT  IS  ALIVE", "THE ECHO MASTERED" if _campaign == "trials" else str(_payload.get("title", "A CITY REMEMBERS")).to_upper(), "Your light outlasted the city’s fiercest echoes." if _campaign == "trials" else "Dawn breaks across the drowned city.")
	var stats: Dictionary = _payload.get("stats", _payload)
	var shards: int = int(stats.get("shards", _hud.get("shards", 0)))
	var kills: int = int(stats.get("kills", _hud.get("kills", 0)))
	var deaths: int = int(stats.get("deaths", 0))
	var time_str: String = _format_time(float(stats.get("time", _hud.get("time", 0.0))))
	var best_key: String = "best_trial_time" if _campaign == "trials" else "best_time"
	var best_str: String = _format_time(float(stats.get(best_key, stats.get("best_time", stats.get("time", 0.0)))))
	_label(str(_payload.get("outro", "All the old gates shine. The last keeper can finally rest.")), 220, 278, 520, 58, BODY_FONT, 16, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_label("SHARDS\n%d/%d" % [shards, _shard_total], 220, 340, 115, 52, MONO_FONT, 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_label("FOES\n%03d" % kills, 345, 340, 115, 52, MONO_FONT, 15, TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_label("FALLS\n%03d" % deaths, 470, 340, 115, 52, MONO_FONT, 15, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label("TIME\n%s" % time_str, 595, 340, 145, 52, MONO_FONT, 15, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var best_shards: int = int(_payload.get("best_echo_shards" if _campaign == "trials" else "best_story_shards", shards))
	var flawless: bool = bool(_payload.get("flawless_echo" if _campaign == "trials" else "flawless_story", deaths == 0))
	var record_text: String = "BEST %s  |  PEAK SHARDS %d/%d" % [best_str, best_shards, _shard_total]
	if flawless:
		record_text += "  |  FLAWLESS RECORD"
	_label(record_text, 220, 399, 520, 25, MONO_FONT, 12, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	if _campaign == "trials":
		_button("REPLAY ECHO TRIALS", 211, 446, 263, 44, "trials", true)
		_button("RETURN TO TITLE", 486, 446, 263, 44, "menu")
	else:
		_button("PLAY ECHO TRIALS", 211, 446, 196, 44, "trials", true)
		_button("NEW VOYAGE", 417, 446, 150, 44, "start")
		_button("RETURN TO TITLE", 577, 446, 180, 44, "menu")


func _build_revisit_result() -> void:
	var memory_name: String = str(_payload.get("new_memory", ""))
	var recovered: bool = bool(_payload.get("memory_recovered", false)) or not memory_name.is_empty()
	var district_name: String = str(_payload.get("district_title", _hud.get("title", "The district’s light endures")))
	var subtitle: String = "Memory recovered: " + memory_name if not memory_name.is_empty() else district_name
	_modal_header("MEMORY  RECOVERED" if recovered else "PRACTICE  COMPLETE", "DISTRICT COMPLETE", subtitle)
	var stats: Dictionary = _payload.get("stats", _payload)
	_label(str(_payload.get("outro", "The district’s light endures.")), 220, 278, 520, 58, BODY_FONT, 16, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_label("SHARDS\n%d/%d" % [int(stats.get("shards", _hud.get("shards", 0))), _shard_total], 220, 340, 115, 52, MONO_FONT, 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_label("FOES\n%03d" % int(stats.get("kills", _hud.get("kills", 0))), 345, 340, 115, 52, MONO_FONT, 15, TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_label("FALLS\n%03d" % int(stats.get("deaths", 0)), 470, 340, 115, 52, MONO_FONT, 15, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label("TIME\n%s" % _format_time(float(stats.get("time", 0.0))), 595, 340, 145, 52, MONO_FONT, 15, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label("PRACTICE ONLY  /  STORY AND ECHO RECORDS UNCHANGED", 220, 399, 520, 25, MONO_FONT, 11, MUTE, HORIZONTAL_ALIGNMENT_CENTER)
	_button("REPLAY DISTRICT", 211, 446, 263, 44, "revisit_%d" % _revisit_index, true, _revisit_index < 0 or _revisit_index >= 6)
	_button("RETURN TO TITLE", 486, 446, 263, 44, "menu")


func _format_time(seconds_total: float) -> String:
	var minutes: int = floori(seconds_total / 60.0)
	var seconds: int = floori(fmod(seconds_total, 60.0))
	return "%02d:%02d" % [minutes, seconds]


func _build_settings() -> void:
	_label("YOUR  WAY  DOWN", 211, 139, 538, 22, MONO_FONT, 13, TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_label("SETTINGS", 196, 162, 568, 60, TITLE_FONT, 50, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label("These settings apply immediately.", 222, 224, 516, 32, BODY_FONT, 18, MUTE, HORIZONTAL_ALIGNMENT_CENTER)
	_label("Sound volume", 230, 267, 210, 35, TITLE_FONT, 25, TEXT)
	var slider := HSlider.new()
	slider.position = Vector2(452, 277)
	slider.size = Vector2(260, 26)
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(_settings.get("volume", 0.7))
	slider.tooltip_text = "Master volume for background music and sound effects."
	slider.add_theme_stylebox_override("slider", _style(Color("#142d37"), BORDER, 1))
	slider.add_theme_stylebox_override("grabber_area", _style(Color("#507e7f"), TEAL, 1))
	slider.add_theme_stylebox_override("grabber_area_highlight", _style(TEAL, TEAL, 1))
	slider.value_changed.connect(func(value: float) -> void: _change_setting("volume", value))
	add_child(slider)
	var background_music := CheckButton.new()
	background_music.text = "  Background music"
	background_music.position = Vector2(230, 309)
	background_music.size = Vector2(482, 36)
	background_music.add_theme_font_override("font", BODY_FONT)
	background_music.add_theme_font_size_override("font_size", 21)
	background_music.add_theme_color_override("font_color", TEXT)
	background_music.button_pressed = bool(_settings.get("music_enabled", true))
	background_music.tooltip_text = "Toggle only the background soundtrack; sound effects remain enabled."
	_style_toggle(background_music)
	background_music.toggled.connect(func(value: bool) -> void: _change_setting("music_enabled", value))
	add_child(background_music)
	var less_motion := CheckButton.new()
	less_motion.text = "  Reduced motion"
	less_motion.position = Vector2(230, 350)
	less_motion.size = Vector2(482, 36)
	less_motion.add_theme_font_override("font", BODY_FONT)
	less_motion.add_theme_font_size_override("font_size", 21)
	less_motion.add_theme_color_override("font_color", TEXT)
	less_motion.button_pressed = bool(_settings.get("reduced_motion", false))
	less_motion.tooltip_text = "Reduce ambient movement and intense visual effects."
	_style_toggle(less_motion)
	less_motion.toggled.connect(func(value: bool) -> void: _change_setting("reduced_motion", value))
	add_child(less_motion)
	if _allow_assist:
		var assist := CheckButton.new()
		assist.text = "  Gentle combat"
		assist.position = Vector2(230, 391)
		assist.size = Vector2(482, 36)
		assist.add_theme_font_override("font", BODY_FONT)
		assist.add_theme_font_size_override("font_size", 21)
		assist.add_theme_color_override("font_color", TEXT)
		assist.button_pressed = bool(_settings.get("assist", false))
		assist.tooltip_text = "Slower foes and a longer safety window after being hurt."
		_style_toggle(assist)
		assist.toggled.connect(func(value: bool) -> void: _change_setting("assist", value))
		add_child(assist)
	_button("BACK", 315, 450, 330, 44, "back", true)


func _toggle_icon(on: bool) -> ImageTexture:
	var img := Image.create(42, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var outline: Color = TEAL if on else Color("#638d90")
	img.fill_rect(Rect2i(2, 0, 38, 22), outline)
	img.fill_rect(Rect2i(0, 2, 42, 18), outline)
	img.fill_rect(Rect2i(2, 2, 38, 18), TEAL if on else Color("#173540"))
	var knob_x: int = 24 if on else 4
	img.fill_rect(Rect2i(knob_x, 4, 14, 14), Color("#08232d") if on else TEXT)
	# A clear, shape-distinct indicator remains readable in monochrome.
	if on:
		img.fill_rect(Rect2i(knob_x + 6, 7, 2, 8), TEAL)
	else:
		img.fill_rect(Rect2i(knob_x + 4, 10, 6, 2), Color("#537779"))
	return ImageTexture.create_from_image(img)


func _style_toggle(button: CheckButton) -> void:
	button.add_theme_icon_override("checked", _toggle_icon(true))
	button.add_theme_icon_override("unchecked", _toggle_icon(false))
	var focus_style := _style(Color.TRANSPARENT, TEAL, 2)
	focus_style.draw_center = false
	button.add_theme_stylebox_override("focus", focus_style)


func _change_setting(key: String, value: Variant) -> void:
	_settings[key] = value
	if key == "reduced_motion" and bool(value):
		_cancel_screen_fade()
	command.emit("setting", {"key": key, "value": value})
	queue_redraw()


func _build_guide() -> void:
	_modal_header("KEEPER'S  FIELD  NOTES", "CARRY THE LIGHT", "The deep is dark. Your lantern is not.")
	_label("MOVE        WASD / ARROWS / STICK", 232, 281, 470, 24, MONO_FONT, 15, TEXT)
	_label("PULSE       SPACE / J / PAD X", 232, 305, 470, 24, MONO_FONT, 15, TEAL)
	_label("DASH        SHIFT / K / PAD B", 232, 329, 470, 24, MONO_FONT, 15, GOLD)
	_label("INTERACT    E / L / PAD A", 232, 353, 470, 24, MONO_FONT, 15, TEXT)
	_label("PAUSE       ESC / P / PAD START", 232, 377, 470, 24, MONO_FONT, 15, MUTE)
	_label("TOUCH       ON-SCREEN / LANDSCAPE", 232, 401, 470, 24, MONO_FONT, 14, MUTE)
	_label("Light all beacons and enter the gate; defeat ward guards first. Four shards strengthen vitality.", 230, 428, 500, 42,
		BODY_FONT, 14, MUTE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_button("MEMORY JOURNAL  %d/%d" % [_journal_unlocked(), _journal_entries().size()], 211, 475, 263, 37, "journal", true)
	_button("BACK", 486, 475, 263, 37, "back")


func _journal_entries() -> Array:
	var entries: Array = _payload.get("journal", [])
	if not entries.is_empty():
		return entries
	var placeholders: Array = []
	for i in range(6):
		placeholders.append({"id": str(i), "unlocked": false})
	return placeholders


func _journal_unlocked() -> int:
	var count: int = 0
	for entry in _journal_entries():
		if entry is Dictionary and bool(entry.get("unlocked", false)):
			count += 1
	return count


func _journal_pages() -> int:
	return maxi(1, ceili(float(_journal_entries().size()) / 2.0))


func _build_journal() -> void:
	var entries: Array = _journal_entries()
	var total: int = entries.size()
	_journal_page = clampi(_journal_page, 0, _journal_pages() - 1)
	_label("SHARDS  REMEMBER", 211, 137, 538, 20, MONO_FONT, 12, TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_label("MEMORY JOURNAL", 196, 157, 568, 54, TITLE_FONT, 43, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label("%d/%d RECOVERED  ·  PAGE %d/%d" % [_journal_unlocked(), total, _journal_page + 1, _journal_pages()], 220, 215, 520, 23, MONO_FONT, 13, MUTE, HORIZONTAL_ALIGNMENT_CENTER)
	for col in range(2):
		var index: int = _journal_page * 2 + col
		if index >= total:
			break
		var entry: Dictionary = entries[index]
		var unlocked: bool = bool(entry.get("unlocked", false))
		var x: float = 207.0 if col == 0 else 506.0
		_label("MEMORY %02d  /  %s" % [index + 1, "FOUND" if unlocked else "LOCKED"], x, 252, 247, 22, MONO_FONT, 11, GOLD if unlocked else MUTE)
		_label(str(entry.get("title", "Untitled Memory")) if unlocked else "A SEALED MEMORY", x, 275, 247, 39, TITLE_FONT, 24, TEXT if unlocked else MUTE, HORIZONTAL_ALIGNMENT_LEFT, true)
		var body: String = str(entry.get("text", "")) if unlocked else "Find a memory shard, then restore this district’s lights to uncover the story."
		if not unlocked and bool(_payload.get("revisit_unlocked", false)) and not str(entry.get("district", "")).is_empty():
			body = "Return to %s. Recover a shard, then restore its lights to uncover this memory." % str(entry["district"])
		_label(body, x, 315, 247, 106, BODY_FONT, 16, TEXT if unlocked else MUTE, HORIZONTAL_ALIGNMENT_LEFT, true)
		var revisit_enabled: bool = _screen == "title" and bool(_payload.get("revisit_unlocked", false)) and bool(_payload.get("revisit_allowed", true))
		var revisit_text: String = "REVISIT DISTRICT" if revisit_enabled else ("REVISIT FROM TITLE" if bool(_payload.get("revisit_unlocked", false)) else "REVISIT LOCKED")
		var revisit_button: Button = _button(revisit_text, x, 428, 247, 35, "revisit_%d" % int(entry.get("index", index)), false, not revisit_enabled)
		if revisit_enabled and not str(entry.get("district", "")).is_empty():
			revisit_button.tooltip_text = "Practice %s with independent progression." % str(entry["district"])
	_button("PREVIOUS", 193, 477, 138, 37, "journal_prev", false, _journal_page == 0)
	_button("BACK TO GUIDE", 343, 477, 274, 37, "back", true)
	_button("NEXT", 629, 477, 138, 37, "journal_next", false, _journal_page >= _journal_pages() - 1)


func _build_confirm_start() -> void:
	_modal_header("A  NEW  DESCENT", "BEGIN AGAIN?", "A saved expedition still waits in the deep.")
	_label("Starting a new story voyage replaces the story checkpoint. Your Echo checkpoint, completed voyages and best time remain.", 225, 282, 510, 70, BODY_FONT, 18, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_button("KEEP SAVED VOYAGE", 211, 404, 263, 47, "back", true)
	_button("START A NEW VOYAGE", 487, 404, 263, 47, "start")


func _build_credits() -> void:
	_modal_header("MADE  BY  THE  LIGHT", "CREDITS", "LANTERNBOUND — The Last Light Below.")
	_label("Original design, game code, pixel art and synthesized sound", 224, 279, 512, 64, BODY_FONT, 18, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_label("Created with Godot  •  Fonts under SIL Open Font License
Barlow Condensed, DM Mono and DM Sans. Notices included.", 217, 354, 526, 65, BODY_FONT, 16, MUTE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_button("BACK", 315, 447, 330, 45, "back", true)


func _draw() -> void:
	if _screen == "playing":
		_draw_world_frame()
		_draw_hud()
		return
	if _screen == "title" and _submenu == "":
		_draw_title()
		return
	if _screen == "title":
		_draw_title()
	else:
		_draw_world_frame()
		_draw_hud()
		draw_rect(Rect2(0, 0, 960, 640), Color(0.015, 0.055, 0.08, 0.78), true)
	_draw_card()


func _draw_title() -> void:
	draw_texture_rect(TITLE_ART, Rect2(0, 0, 960, 640), false)
	draw_rect(Rect2(26, 26, 908, 588), Color("#284449"), false, 2.0)
	_corner(Vector2(26, 26), Vector2(1, 1), GOLD, 14)
	_corner(Vector2(934, 26), Vector2(-1, 1), GOLD, 14)
	_corner(Vector2(26, 614), Vector2(1, -1), GOLD, 14)
	_corner(Vector2(934, 614), Vector2(-1, -1), GOLD, 14)
	draw_rect(Rect2(58, 193, 270, 1), Color("#4e7772"))
	draw_rect(Rect2(58, 193, 47, 2), GOLD)
	draw_rect(Rect2(58, 568, 844, 1), Color("#48635b"))
	# A restrained backing protects tiny metadata from bright foreground kelp.
	draw_rect(Rect2(56, 581, 848, 30), Color(INK.r, INK.g, INK.b, 0.80))
	if _submenu == "" and not bool(_settings.get("reduced_motion", false)):
		var flicker: float = 0.3 + 0.15 * sin(_float_time * 2.0)
		draw_rect(Rect2(680, 187, 103, 54), Color(0.95, 0.71, 0.35, flicker * 0.18))
		for i in range(13):
			var x: float = 442.0 + float((i * 47 + 17) % 435)
			var y: float = fposmod(float(i * 83) - _float_time * (3.0 + float(i % 5)), 510.0) + 54.0
			draw_rect(Rect2(floorf(x / 2.0) * 2.0, floorf(y / 2.0) * 2.0, 2, 2), Color(0.55, 0.76, 0.66, 0.3))


func _corner(p: Vector2, direction: Vector2, color: Color, span: float) -> void:
	draw_line(p, p + Vector2(direction.x * span, 0), color, 2.0)
	draw_line(p, p + Vector2(0, direction.y * span), color, 2.0)


func _draw_card() -> void:
	draw_rect(Rect2(0, 0, 960, 640), Color(0.015, 0.06, 0.09, 0.66))
	draw_rect(Rect2(172, 126, 620, 410), Color(0, 0, 0, 0.40))
	draw_rect(Rect2(164, 115, 632, 410), PANEL_DEEP)
	draw_rect(Rect2(164, 115, 632, 410), BORDER, false, 2)
	draw_rect(Rect2(172, 123, 616, 394), Color("#162f3c"), false, 1)
	_corner(Vector2(164, 115), Vector2(1, 1), GOLD, 21)
	_corner(Vector2(796, 115), Vector2(-1, 1), GOLD, 21)
	_corner(Vector2(164, 525), Vector2(1, -1), GOLD, 21)
	_corner(Vector2(796, 525), Vector2(-1, -1), GOLD, 21)
	draw_rect(Rect2(400, 130, 160, 1), Color("#335360"))
	draw_rect(Rect2(400, 510, 160, 1), Color("#335360"))
	if _submenu == "journal":
		var entries: Array = _journal_entries()
		for col in range(2):
			var index: int = _journal_page * 2 + col
			if index >= entries.size():
				break
			var unlocked: bool = bool(entries[index].get("unlocked", false))
			var box := Rect2(193 if col == 0 else 492, 242, 275, 224)
			draw_rect(box, Color("#12333a") if unlocked else Color("#0b222d"))
			draw_rect(box, Color("#5c846e") if unlocked else BORDER, false, 1)
			draw_rect(Rect2(box.position.x, box.position.y, 4, box.size.y), GOLD if unlocked else BORDER)


func _draw_world_frame() -> void:
	# Four strips, never paint over the actual interactive map.
	draw_rect(Rect2(0, 0, 960, 78), INK)
	draw_rect(Rect2(0, 558, 960, 82), INK)
	draw_rect(Rect2(0, 78, 96, 480), INK)
	draw_rect(Rect2(864, 78, 96, 480), INK)
	draw_rect(Rect2(91, 73, 778, 490), BORDER, false, 1.0)
	_corner(Vector2(91, 73), Vector2(1, 1), GOLD, 15.0)
	_corner(Vector2(869, 73), Vector2(-1, 1), GOLD, 15.0)
	_corner(Vector2(91, 563), Vector2(1, -1), GOLD, 15.0)
	_corner(Vector2(869, 563), Vector2(-1, -1), GOLD, 15.0)
	if _touch_active:
		return # Gutter reserved for the visible joystick/actions.
	draw_rect(Rect2(20, 23, 2, 594), Color("#19343f"))
	draw_rect(Rect2(938, 23, 2, 594), Color("#19343f"))
	for i in range(_stage_count):
		var x: int = 48
		var y: int = 258 + (i - 3) * 19
		var c: Color = GOLD if i == int(_hud.get("level", 0)) else (TEAL if i < int(_hud.get("level", 0)) else BORDER)
		_diamond(Vector2(x, y), 4.0 if i == int(_hud.get("level", 0)) else 3.0, c)
	draw_rect(Rect2(47, 324, 2, 56), BORDER)
	_draw_text(MONO_FONT, "REVISIT" if _campaign == "revisit" else ("ECHO" if _campaign == "trials" else "DEPTH"), Vector2(28, 401), 10, MUTE)
	draw_rect(Rect2(904, 244, 2, 139), BORDER)
	for j in range(4):
		draw_rect(Rect2(899, 253 + j * 38, 12, 2), Color("#37575d"))


func _draw_text(font: Font, value: String, at: Vector2, font_size: int, color: Color, width: float = -1.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, at, value, align, width, font_size, color)


func _diamond(at: Vector2, size_px: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size_px), at + Vector2(size_px, 0), at + Vector2(0, size_px), at + Vector2(-size_px, 0)]), color)


func _hud_heading_size(text_value: String, max_width: float = 263.0) -> int:
	var px: int = 29
	while px > 18 and TITLE_FONT.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > max_width:
		px -= 1
	return px


func _draw_hud() -> void:
	if _hud.is_empty():
		return
	var campaign_label: String = "REVISIT" if _campaign == "revisit" else ("ECHO" if _campaign == "trials" else "DEPTH")
	_draw_text(MONO_FONT, "%s  %02d / %02d" % [campaign_label, int(_hud["level"]) + 1, _stage_count], Vector2(96, 19), 12, TEAL)
	var title_text: String = str(_hud["title"]).to_upper()
	_draw_text(TITLE_FONT, title_text, Vector2(96, 47), _hud_heading_size(title_text), TEXT, 263)
	_draw_text(MONO_FONT, "VITALITY", Vector2(369, 19), 11, MUTE)
	var hp: float = float(_hud["hp"])
	var max_hp: float = float(_hud["max_hp"])
	# Health is a continuous meter rather than assuming integer HP.
	draw_rect(Rect2(369, 31, 123, 13), Color("#244049"))
	draw_rect(Rect2(371, 33, 119 * clampf(hp / max_hp, 0.0, 1.0), 9), RED if hp <= max_hp * 0.35 else GOLD)
	draw_rect(Rect2(369, 31, 123, 13), BORDER, false, 1)
	_draw_text(MONO_FONT, "%d / %d" % [ceili(hp), ceili(max_hp)], Vector2(369, 58), 10, MUTE)
	_draw_text(MONO_FONT, "LANTERN CHARGE", Vector2(511, 19), 11, MUTE)
	draw_rect(Rect2(511, 31, 144, 13), Color("#244049"))
	draw_rect(Rect2(513, 33, 140 * float(_hud["energy"]) / 100.0, 9), TEAL)
	draw_rect(Rect2(511, 31, 144, 13), BORDER, false, 1)
	_draw_text(MONO_FONT, "%d%%" % roundi(float(_hud["energy"])), Vector2(511, 58), 10, MUTE)
	_draw_text(MONO_FONT, "SHARDS", Vector2(687, 19), 11, MUTE)
	_diamond(Vector2(693, 39), 6, TEAL)
	_draw_text(TITLE_FONT, "%d/%d" % [int(_hud["shards"]), _shard_total], Vector2(706, 47), 22, TEXT, 78)
	_draw_text(MONO_FONT, "LIGHTS", Vector2(788, 19), 11, MUTE)
	var count: int = int(_hud["beacons"])
	var lit: int = int(_hud["lit"])
	for i in range(mini(count, 7)):
		_diamond(Vector2(794 + i * 11, 39), 4, GOLD if i < lit else BORDER)
	_draw_text(MONO_FONT, "%d / %d" % [lit, count], Vector2(788, 58), 10, MUTE)
	_draw_text(MONO_FONT, "OBJECTIVE", Vector2(96, 586), 11, TEAL)
	_draw_text(BODY_FONT, str(_hud["objective"]), Vector2(196, 586), 15, TEXT, 492)
	_draw_text(MONO_FONT, "GATE OPEN" if _hud["exit"] else "GATE SEALED", Vector2(698, 586), 12, GOLD if _hud["exit"] else MUTE, 166, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(96, 594, 768, 1), Color("#28424b"))
	var pad: bool = not Input.get_connected_joypads().is_empty()
	if _touch_active:
		_draw_text(MONO_FONT, "TOUCH CONTROLS  |  MOVE STICK   PULSE   DASH   INTERACT", Vector2(96, 618), 12, TEAL)
		_draw_text(MONO_FONT, "LANDSCAPE RECOMMENDED", Vector2(654, 618), 12, MUTE, 210, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var control_text: String = "STICK  MOVE     X  PULSE     B  DASH     A  INTERACT" if pad else "WASD  MOVE     SPACE  PULSE     SHIFT  DASH     E  INTERACT"
		_draw_text(MONO_FONT, control_text, Vector2(96, 618), 12, MUTE)
		_draw_text(MONO_FONT, "START  PAUSE" if pad else "ESC  PAUSE", Vector2(742, 618), 12, MUTE, 122, HORIZONTAL_ALIGNMENT_RIGHT)
	if _toast_time > 0.0 and not _toast_message.is_empty():
		draw_rect(Rect2(96, 61, 768, 11), INK)
		_draw_text(MONO_FONT, _toast_message, Vector2(98, 70), 10, GOLD, 764, HORIZONTAL_ALIGNMENT_CENTER)
