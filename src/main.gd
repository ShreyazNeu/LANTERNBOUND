extends Node2D
## Root scene: game lifecycle, input, accessibility settings, checkpoint persistence,
## and transitions. Models, level data, art and UI remain separate.

const SAVE_PATH := "user://lanternbound_save.cfg"
const SETTINGS_PATH := "user://lanternbound_settings.cfg"
const SAVE_VERSION := 1
const ART_ORIGIN := Vector2(96, 78)
const PHYSICAL_TAKEOVER_SQUARED := 0.025
const DEFAULT_SETTINGS := {"volume": 0.66, "music_enabled": true, "reduced_motion": false, "assist": false}
const MODEL_SCRIPT = preload("res://src/game_model.gd")
const LEVELS_SCRIPT = preload("res://src/levels.gd")
const ART_SCRIPT = preload("res://src/game_art.gd")
const UI_SCRIPT = preload("res://src/game_ui.gd")
const SFX_SCRIPT = preload("res://src/game_sfx.gd")
const TOUCH_SCRIPT = preload("res://src/game_touch.gd")

var model
var art
var ui
var sfx
var touch_controls
var levels: Array = []
var story_levels: Array = []
var trial_levels: Array = []
var campaign := "story"
var revisit_index := -1
var settings := DEFAULT_SETTINGS.duplicate(true)
var mode_name := "title"
var stage_index := 0
var stage_entry: Dictionary = {}
var checkpoint: Dictionary = {}
var trial_checkpoint: Dictionary = {}
var total_play_seconds := 0.0
var stage_start_total := 0.0
var deaths := 0
var completed_runs := 0
var best_time := 0.0
var completed_trials := 0
var best_trial_time := 0.0
var best_story_shards := 0
var best_echo_shards := 0
var flawless_story := false
var flawless_echo := false
var memory_ids: Array[String] = []
var memory_entries: Array = []
var music: AudioStreamPlayer
var music_secondary: AudioStreamPlayer
var current_music := ""
var music_tween: Tween
var hud_refresh := 0.0
var footstep_distance := 0.0
var focus_pause := false

func _ready() -> void:
	_configure_input()
	_load_settings()
	_load_checkpoint()
	story_levels = LEVELS_SCRIPT.all_levels()
	levels = story_levels
	if ResourceLoader.exists("res://src/trials.gd"):
		var trial_script = load("res://src/trials.gd")
		if trial_script != null:
			trial_levels = trial_script.all_levels()
	if ResourceLoader.exists("res://src/memories.gd"):
		var mem_script = load("res://src/memories.gd")
		if mem_script != null:
			memory_entries = mem_script.entries()
			var valid_ids: Array[String] = []
			for entry in memory_entries:
				valid_ids.append(str(entry.get("id", "")))
			var filtered: Array[String] = []
			for id in memory_ids:
				if id in valid_ids and id not in filtered:
					filtered.append(id)
			memory_ids = filtered
	model = MODEL_SCRIPT.new()
	art = ART_SCRIPT.new()
	art.position = ART_ORIGIN
	art.model = model
	add_child(art)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	ui = UI_SCRIPT.new()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.command.connect(_handle_command)
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 6
	add_child(touch_layer)
	touch_controls = TOUCH_SCRIPT.new()
	touch_controls.label_font = load("res://assets/ui/mono.ttf")
	touch_layer.add_child(touch_controls)
	touch_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_controls.pause_requested.connect(_pause)
	touch_controls.touch_visibility_changed.connect(_on_touch_visibility)
	sfx = SFX_SCRIPT.new()
	add_child(sfx)
	music = AudioStreamPlayer.new()
	music.bus = "Master"
	add_child(music)
	music_secondary = AudioStreamPlayer.new()
	music_secondary.bus = "Master"
	add_child(music_secondary)
	art.reduced_motion = bool(settings.reduced_motion)
	sfx.set_volume(float(settings.volume))
	_to_title()
	set_physics_process(true)

func _configure_input() -> void:
	var controls := {
		"l_move_left": [KEY_A, KEY_LEFT], "l_move_right": [KEY_D, KEY_RIGHT],
		"l_move_up": [KEY_W, KEY_UP], "l_move_down": [KEY_S, KEY_DOWN],
		"l_attack": [KEY_SPACE, KEY_J], "l_dash": [KEY_SHIFT, KEY_K],
		"l_interact": [KEY_E, KEY_L], "l_pause": [KEY_ESCAPE, KEY_P],
		"l_fullscreen": [KEY_F11]
	}
	for action in controls:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code in controls[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code
			if not InputMap.action_has_event(action, key):
				InputMap.action_add_event(action, key)
	_bind_axis("l_move_left", JOY_AXIS_LEFT_X, -1)
	_bind_axis("l_move_right", JOY_AXIS_LEFT_X, 1)
	_bind_axis("l_move_up", JOY_AXIS_LEFT_Y, -1)
	_bind_axis("l_move_down", JOY_AXIS_LEFT_Y, 1)
	_bind_button("l_move_left", JOY_BUTTON_DPAD_LEFT)
	_bind_button("l_move_right", JOY_BUTTON_DPAD_RIGHT)
	_bind_button("l_move_up", JOY_BUTTON_DPAD_UP)
	_bind_button("l_move_down", JOY_BUTTON_DPAD_DOWN)
	_bind_button("l_attack", JOY_BUTTON_X)
	_bind_button("l_dash", JOY_BUTTON_B)
	_bind_button("l_interact", JOY_BUTTON_A)
	# Godot maps controller direction to menu focus but not A to ui_accept.
	_bind_button("ui_accept", JOY_BUTTON_A)
	_bind_button("l_pause", JOY_BUTTON_START)

func _bind_axis(action: String, axis: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
	InputMap.action_set_deadzone(action, 0.22)

func _bind_button(action: String, button: int) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("l_fullscreen"):
		_toggle_fullscreen()
	if Input.is_action_just_pressed("l_pause"):
		if mode_name != "playing" and ui.has_method("back") and ui.back():
			return
		if mode_name == "playing":
			_pause()
			return
		elif mode_name == "paused":
			_resume()
			return
	if mode_name != "playing" or model == null:
		return
	var move := Input.get_vector("l_move_left", "l_move_right", "l_move_up", "l_move_down")
	var physical_action := Input.is_action_just_pressed("l_attack") or Input.is_action_just_pressed("l_dash") or Input.is_action_just_pressed("l_interact")
	if is_instance_valid(touch_controls) and touch_controls.is_shown():
		# The visible touch overlay owns movement until deliberate physical input
		# crosses one takeover threshold. Small controller drift cannot override it.
		if move.length_squared() > PHYSICAL_TAKEOVER_SQUARED or physical_action:
			touch_controls.hide_for_keyboard()
		else:
			move = touch_controls.movement()
	var touch_actions: Dictionary = touch_controls.consume_actions() if is_instance_valid(touch_controls) else {}
	var actions := {
		"attack": Input.is_action_just_pressed("l_attack") or bool(touch_actions.get("attack", false)),
		"dash": Input.is_action_just_pressed("l_dash") or bool(touch_actions.get("dash", false)),
		"interact": Input.is_action_just_pressed("l_interact") or bool(touch_actions.get("interact", false))
	}
	var before: Vector2 = model.player.get("pos", Vector2.ZERO)
	var was_dashing: bool = float(model.player.get("dash", 0.0)) > 0.0
	model.step(minf(delta, 0.05), move, actions)
	_update_footstep(before, was_dashing or bool(actions.dash), move)
	total_play_seconds += delta
	_consume_events()
	hud_refresh += delta
	if hud_refresh > 0.08:
		hud_refresh = 0.0
		ui.update_hud(model)
	if model.status == "dead":
		art.queue_redraw()
		_show_death()
	elif model.status == "won" or model.status == "cleared":
		art.queue_redraw()
		if model.status == "won" or stage_index >= levels.size() - 1:
			_show_victory()
		else:
			_show_cleared()

func _update_footstep(before: Vector2, dash_active: bool, move: Vector2) -> void:
	# Distance-driven, not key-held: a blocked player, menu or dash has
	# no repeating footstep. Water receives a soft separate ripple cue.
	if dash_active or float(model.player.get("dash", 0.0)) > 0.0:
		footstep_distance = 0.0
		return
	if model.status != "playing" or move.length_squared() < 0.01:
		return
	var after: Vector2 = model.player.get("pos", before)
	var traveled: float = before.distance_to(after)
	if traveled < 0.08 or traveled > 32.0:
		return
	footstep_distance += traveled
	if footstep_distance >= 31.0:
		footstep_distance = fmod(footstep_distance, 31.0)
		sfx.play("water_step" if model.tile_at_pos(after) == "~" else "step")

func _consume_events() -> void:
	var events: Array = model.drain_events() if model.has_method("drain_events") else model.event_log.duplicate(true)
	model.event_log.clear()
	for event in events:
		if not event is Dictionary:
			continue
		var kind := str(event.get("kind", ""))
		if not kind.is_empty():
			sfx.play(kind)
		var message := str(event.get("text", ""))
		if not message.is_empty() and kind not in ["level_start", "clear", "death"]:
			# Narrative appears in dedicated readable panels, not clipped HUD toasts.
			ui.toast(message)

func _on_touch_visibility(shown: bool) -> void:
	if is_instance_valid(ui) and ui.has_method("set_touch_active"):
		ui.set_touch_active(shown)
	if is_instance_valid(art) and art.has_method("set_touch_active"):
		art.set_touch_active(shown)

func _set_mode(next: String, data: Dictionary = {}) -> void:
	mode_name = next
	if is_instance_valid(touch_controls):
		touch_controls.set_gameplay(next == "playing")
	data["touch_active"] = is_instance_valid(touch_controls) and touch_controls.is_shown()
	data["campaign"] = campaign
	data["count"] = levels.size()
	if not data.has("stage_index"):
		data["stage_index"] = stage_index
	data["shard_total"] = _campaign_shard_total()
	data["revisit_unlocked"] = completed_runs > 0
	data["revisit_allowed"] = completed_runs > 0 and (next == "title" or (next == "victory" and campaign == "revisit"))
	data["revisit_index"] = revisit_index
	if next in ["title", "paused", "cleared", "victory"]:
		data["journal"] = _journal_payload()
		data["journal_count"] = memory_ids.size()
		data["best_story_shards"] = best_story_shards
		data["best_echo_shards"] = best_echo_shards
		data["flawless_story"] = flawless_story
		data["flawless_echo"] = flawless_echo
	ui.mode(next, data)
	art.visible = next != "title"
	art.queue_redraw()
	if next == "playing":
		ui.update_hud(model)

func _to_title() -> void:
	campaign = "story"
	revisit_index = -1
	levels = story_levels
	_set_mode("title", {"can_continue": _checkpoint_valid(checkpoint), "settings": settings.duplicate(true), "completed_runs": completed_runs, "best_time": best_time,
		"trials_unlocked": completed_runs > 0 and not trial_levels.is_empty(),
		"can_continue_trials": _checkpoint_valid(trial_checkpoint, trial_levels.size()), "completed_trials": completed_trials, "best_trial_time": best_trial_time})
	_set_music("title")

func _begin_new() -> void:
	campaign = "story"
	revisit_index = -1
	levels = story_levels
	total_play_seconds = 0.0
	deaths = 0
	stage_index = 0
	stage_entry = {}
	_begin_stage(0, {}, true)

func _continue_game() -> void:
	campaign = "story"
	revisit_index = -1
	levels = story_levels
	if not _checkpoint_valid(checkpoint):
		_begin_new()
		return
	deaths = int(_safe_number(checkpoint.get("deaths", 0), 0, 1000000))
	total_play_seconds = _safe_number(checkpoint.get("play_seconds", 0.0), 0, 10000000)
	var next := clampi(int(checkpoint.get("stage", 0)), 0, levels.size() - 1)
	_begin_stage(next, _sanitize_carry(checkpoint.get("carry", {})), true)

func _begin_trials() -> void:
	if completed_runs < 1 or trial_levels.is_empty():
		ui.toast("Restore the Last Lighthouse to unlock Echo Trials.")
		return
	campaign = "trials"
	revisit_index = -1
	levels = trial_levels
	if _checkpoint_valid(trial_checkpoint):
		deaths = int(_safe_number(trial_checkpoint.get("deaths", 0), 0, 1000000))
		total_play_seconds = _safe_number(trial_checkpoint.get("play_seconds", 0.0), 0, 10000000)
		_begin_stage(clampi(int(trial_checkpoint.get("stage", 0)), 0, levels.size()-1),
			_sanitize_carry(trial_checkpoint.get("carry", {})), true)
	else:
		deaths = 0
		total_play_seconds = 0.0
		_begin_stage(0, {}, true)

func _begin_revisit(index: int) -> void:
	if completed_runs < 1 or index < 0 or index >= story_levels.size():
		return
	if mode_name != "title" and not (mode_name == "victory" and campaign == "revisit"):
		return
	campaign = "revisit"
	revisit_index = index
	levels = [story_levels[index]]
	deaths = 0
	total_play_seconds = 0.0
	# A practice chapter keeps earned vitality, but its rewards do not
	# influence story or Echo progress, records, or checkpoints.
	var capacity := mini(8, 5 + floori(float(best_story_shards) / 4.0))
	_begin_stage(0, {"max_hp": capacity}, true)

func _begin_stage(index: int, carry: Dictionary, show_intro: bool) -> void:
	stage_index = clampi(index, 0, levels.size() - 1)
	stage_entry = _sanitize_carry(carry)
	stage_start_total = total_play_seconds
	model.assist = bool(settings.assist)
	model.load_level(stage_index, levels, stage_entry.duplicate(true))
	model.assist = bool(settings.assist)
	model.time = total_play_seconds
	model.death_count = deaths
	art.model = model
	art.reduced_motion = bool(settings.reduced_motion)
	_save_checkpoint(stage_index, stage_entry)
	hud_refresh = 0.0
	footstep_distance = 0.0
	var has_warden := false
	for enemy in model.level.get("enemies", []):
		if str(enemy.get("type", "")) == "warden":
			has_warden = true
			break
	var theme := "boss" if has_warden else "explore"
	if not has_warden:
		match str(model.level.get("palette", "cave")):
			"ruins", "vault":
				theme = "archive"
			"abyss":
				theme = "abyss"
	_set_music(theme)
	if show_intro:
		var level: Dictionary = levels[stage_index]
		_set_mode("intro", {
			"title": level.get("title", "The depths"), "subtitle": level.get("subtitle", ""),
			"intro": level.get("intro", ""), "stage_index": stage_index, "count": levels.size()
		})
	else:
		_set_mode("playing")
	ui.update_hud(model)

func _show_cleared() -> void:
	var recovered := _remember_stage()
	var carry := _sanitize_carry(model.snapshot())
	_save_checkpoint(stage_index + 1, carry)
	_set_mode("cleared", {"title": model.level.get("title", ""), "outro": model.level.get("outro", ""), "shards": model.shards, "kills": model.kills, "stage_index": stage_index, "count": levels.size(), "new_memory": recovered})

func _show_death() -> void:
	deaths += 1
	# A retry carries the stage-entry rewards only, preventing farming from failed attempts.
	_save_checkpoint(stage_index, stage_entry)
	_set_mode("dead", {"title": model.level.get("title", "The Depths"), "deaths": deaths, "shards": model.shards, "stage_index": stage_index})

func _show_victory() -> void:
	var recovered := _remember_stage()
	if campaign == "revisit":
		# A practice clear without a new lore page has no persistent effect.
		if not recovered.is_empty():
			_save_profile_only()
		_set_music("title")
		_set_mode("victory", {"title": "District complete", "district_title": model.level.get("title", ""), "outro": model.level.get("outro", ""),
			"shards": model.shards, "kills": model.kills, "deaths": deaths, "time": total_play_seconds,
			"new_memory": recovered, "memory_recovered": not recovered.is_empty(), "revisit_index": revisit_index,
			"assist": settings.assist})
		return
	if campaign == "trials":
		best_echo_shards = maxi(best_echo_shards, model.shards)
		flawless_echo = flawless_echo or deaths == 0
		completed_trials += 1
		if best_trial_time <= 0.0 or total_play_seconds < best_trial_time:
			best_trial_time = total_play_seconds
		trial_checkpoint = {}
	else:
		best_story_shards = maxi(best_story_shards, model.shards)
		flawless_story = flawless_story or deaths == 0
		completed_runs += 1
		if best_time <= 0.0 or total_play_seconds < best_time:
			best_time = total_play_seconds
		checkpoint = {}
	_save_profile_only()
	_set_music("dawn")
	_set_mode("victory", {"title": "The echo is mastered" if campaign == "trials" else "The light returns",
		"outro": model.level.get("outro", "Dawn rises over the drowned city."), "shards": model.shards, "kills": model.kills, "deaths": deaths,
		"time": total_play_seconds, "play_seconds": total_play_seconds, "stages": levels.size(), "completed_runs": completed_runs,
		"completed_trials": completed_trials, "best_time": best_trial_time if campaign == "trials" else best_time,
		"best_trial_time": best_trial_time, "trials_unlocked": completed_runs > 0 and not trial_levels.is_empty(), "assist": settings.assist, "new_memory": recovered})

func _campaign_shard_total() -> int:
	var count := 0
	for level in levels:
		for item in level.get("items", []):
			if str(item.get("kind", "")) == "shard":
				count += 1
	return count

func _remember_stage() -> String:
	# A journal page is a story-completion reward, never a gate or stat upgrade.
	# Pickup rewards are rolled back on retry; so only a completed stage counts.
	if campaign not in ["story", "revisit"] or int(model.shards) <= int(stage_entry.get("shards", 0)):
		return ""
	var id := str(model.level.get("id", ""))
	if id in memory_ids:
		return ""
	for memory in memory_entries:
		if str(memory.get("id", "")) == id:
			memory_ids.append(id)
			return str(memory.get("title", "Recovered memory"))
	return ""

func _journal_payload() -> Array:
	var result := []
	for i in range(memory_entries.size()):
		var entry: Dictionary = memory_entries[i]
		var id := str(entry.get("id", ""))
		var unlocked := id in memory_ids
		var district := str(story_levels[i].get("title", "")) if i < story_levels.size() and completed_runs > 0 else ""
		result.append({"id": id, "index": i, "district": district, "unlocked": unlocked,
			"title": str(entry.get("title", "")) if unlocked else "Sealed memory",
			"text": str(entry.get("text", "")) if unlocked else "Find a memory shard and restore the lights of this district."})
	return result

func _pause() -> void:
	if mode_name != "playing":
		return
	_set_mode("paused", {"settings": settings.duplicate(true), "stage_index": stage_index})
	sfx.play("pause")

func _resume() -> void:
	_set_mode("playing")
	sfx.play("resume")

func _handle_command(action: String, data: Variant = null) -> void:
	if is_instance_valid(sfx) and action in ["start", "continue", "next", "retry", "trials", "revisit", "menu"]:
		sfx.play("click")
	match action:
		"start":
			_begin_new()
		"continue":
			_continue_game()
		"trials":
			_begin_trials()
		"revisit":
			if (data is int or data is float) and is_finite(float(data)) and float(data) == float(int(data)):
				_begin_revisit(int(data))
		"next":
			if mode_name == "intro":
				_set_mode("playing")
			elif mode_name == "cleared":
				_begin_stage(stage_index + 1, _sanitize_carry(model.snapshot()), true)
		"resume":
			if mode_name == "paused":
				_resume()
		"retry":
			if mode_name == "dead":
				_begin_stage(stage_index, stage_entry.duplicate(true), false)
			elif mode_name == "paused":
				_begin_stage(stage_index, stage_entry.duplicate(true), false)
		"menu":
			# A stage checkpoint was recorded upon entry or clear. Preserve elapsed
			# time when leaving a paused run while retaining the stage-entry inventory.
			if mode_name == "paused":
				_save_checkpoint(stage_index, stage_entry)
			_to_title()
		"quit":
			get_tree().quit()
		"setting":
			if data is Dictionary:
				_change_setting(str(data.get("key", "")), data.get("value"))
		_:
			pass

func _change_setting(key: String, value: Variant) -> void:
	if not settings.has(key):
		return
	match key:
		"volume":
			settings[key] = _safe_number(value, float(settings[key]), 1.0)
			if sfx != null:
				sfx.set_volume(settings[key])
			_set_music_volume()
		"music_enabled":
			if not value is bool:
				return
			settings[key] = value
			_set_music_volume()
		"reduced_motion":
			if not value is bool:
				return
			settings[key] = value
			if art != null:
				art.reduced_motion = settings[key]
		"assist":
			if not value is bool:
				return
			settings[key] = value
			if model != null:
				model.assist = settings[key]
	_save_settings()

func _set_music(key: String) -> void:
	if current_music == key:
		return
	current_music = key
	if not is_instance_valid(music) or not is_instance_valid(music_secondary):
		return
	var path := "res://assets/music/%s.ogg" % key
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	# The headless test display has no audio device; do not start a dummy
	# playback decoder that can survive an immediate CI shutdown.
	if DisplayServer.get_name() == "headless":
		return
	if music_tween and music_tween.is_valid():
		music_tween.kill()
	# Start the next original loop now and crossfade from the existing one.
	# A rapid new mode change can always stop/reuse the older player safely.
	var outgoing := music
	var incoming := music_secondary
	incoming.stop()
	incoming.stream = stream
	incoming.volume_db = -80.0
	incoming.play()
	music = incoming
	music_secondary = outgoing
	music_tween = create_tween().set_parallel(true)
	music_tween.tween_property(incoming, "volume_db", _music_target_db(), 0.62)
	if outgoing.playing:
		music_tween.tween_property(outgoing, "volume_db", -80.0, 0.62)
	music_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(outgoing) and outgoing == music_secondary:
			outgoing.stop()
			outgoing.stream = null
	)

func _music_target_db() -> float:
	var v := float(settings.get("volume", 0.66))
	if not bool(settings.get("music_enabled", true)) or v <= 0.001:
		return -80.0
	return linear_to_db(v * 0.38)

func _set_music_volume() -> void:
	# Volume changes apply immediately without leaving an obsolete outgoing
	# decoder playing behind the now-current song.
	if music_tween and music_tween.is_valid():
		music_tween.kill()
	music_tween = null
	if is_instance_valid(music):
		music.volume_db = _music_target_db()
	if is_instance_valid(music_secondary):
		music_secondary.stop()
		music_secondary.stream = null

func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _exit_tree() -> void:
	# Explicitly release looping audio resources before repeated scene teardown.
	if music_tween and music_tween.is_valid():
		music_tween.kill()
	music_tween = null
	if is_instance_valid(music):
		music.stop()
		music.stream = null
	if is_instance_valid(music_secondary):
		music_secondary.stop()
		music_secondary.stream = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and mode_name in ["playing", "paused", "intro"]:
		_save_checkpoint(stage_index, stage_entry)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode_name == "playing":
		if is_instance_valid(ui):
			_pause()

func _sanitize_carry(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	# Only primitive stats can cross a stage boundary or come from a save.
	var result := {}
	for key in ["hp", "max_hp", "energy", "shards", "kills", "death_count", "time"]:
		if raw.has(key) and (raw[key] is int or raw[key] is float) and is_finite(float(raw[key])):
			result[key] = clampf(float(raw[key]), 0.0, 100000.0)
	return result

func _checkpoint_valid(raw: Variant, count: int = -1) -> bool:
	if not raw is Dictionary or raw.is_empty():
		return false
	var s: Variant = raw.get("stage", -1)
	var limit := levels.size() if count < 0 else count
	return (s is int or s is float) and is_finite(float(s)) and float(s) == float(int(s)) and int(s) >= 0 and int(s) < limit and raw.get("carry", {}) is Dictionary

func _safe_number(raw: Variant, fallback: float, upper: float) -> float:
	if (raw is int or raw is float) and is_finite(float(raw)):
		return clampf(float(raw), 0.0, upper)
	return fallback

func _load_checkpoint() -> void:
	var config := _load_config(SAVE_PATH, true)
	if config == null:
		return
	var data: Variant = config.get_value("progress", "checkpoint", {})
	if data is Dictionary:
		checkpoint = data
	var trial_data: Variant = config.get_value("progress", "trial_checkpoint", {})
	if trial_data is Dictionary:
		trial_checkpoint = trial_data
	completed_runs = int(_safe_number(config.get_value("profile", "completed_runs", 0), 0, 1000000))
	best_time = _safe_number(config.get_value("profile", "best_time", 0.0), 0, 10000000)
	completed_trials = int(_safe_number(config.get_value("profile", "completed_trials", 0), 0, 1000000))
	best_trial_time = _safe_number(config.get_value("profile", "best_trial_time", 0.0), 0, 10000000)
	best_story_shards = int(_safe_number(config.get_value("profile", "best_story_shards", 0), 0, 36))
	best_echo_shards = int(_safe_number(config.get_value("profile", "best_echo_shards", 0), 0, 19))
	var fs: Variant = config.get_value("profile", "flawless_story", false)
	var fe: Variant = config.get_value("profile", "flawless_echo", false)
	flawless_story = fs if fs is bool else false
	flawless_echo = fe if fe is bool else false
	var stored_ids: Variant = config.get_value("profile", "memories", [])
	if stored_ids is Array:
		for id in stored_ids:
			if id is String and id.length() <= 64 and id not in memory_ids and memory_ids.size() < 6:
				memory_ids.append(id)

func _save_checkpoint(index: int, carry: Dictionary) -> void:
	if campaign == "revisit":
		return
	var record := {"stage": index, "carry": _sanitize_carry(carry), "play_seconds": total_play_seconds, "deaths": deaths}
	if campaign == "trials":
		trial_checkpoint = record
	else:
		checkpoint = record
	_save_profile_only()

func _save_profile_only() -> void:
	var config := ConfigFile.new()
	config.set_value("meta", "version", SAVE_VERSION)
	config.set_value("progress", "checkpoint", checkpoint)
	config.set_value("progress", "trial_checkpoint", trial_checkpoint)
	config.set_value("profile", "completed_runs", completed_runs)
	config.set_value("profile", "best_time", best_time)
	config.set_value("profile", "completed_trials", completed_trials)
	config.set_value("profile", "best_trial_time", best_trial_time)
	config.set_value("profile", "best_story_shards", best_story_shards)
	config.set_value("profile", "best_echo_shards", best_echo_shards)
	config.set_value("profile", "flawless_story", flawless_story)
	config.set_value("profile", "flawless_echo", flawless_echo)
	config.set_value("profile", "memories", memory_ids)
	var err := _write_config_safely(config, SAVE_PATH)
	if err != OK:
		push_warning("Checkpoint could not be saved: %d" % err)
		if is_instance_valid(ui):
			ui.toast("Local save unavailable; continue this session.")

func _load_settings() -> void:
	var config := _load_config(SETTINGS_PATH, false)
	if config == null:
		return
	var v: Variant = config.get_value("preferences", "volume", DEFAULT_SETTINGS.volume)
	if v is float or v is int:
		if is_finite(float(v)):
			settings.volume = clampf(float(v), 0.0, 1.0)
	var bgm: Variant = config.get_value("preferences", "music_enabled", true)
	settings.music_enabled = bgm if bgm is bool else true
	var reduced: Variant = config.get_value("preferences", "reduced_motion", false)
	var gentle: Variant = config.get_value("preferences", "assist", false)
	settings.reduced_motion = reduced if reduced is bool else false
	settings.assist = gentle if gentle is bool else false

func _save_settings() -> void:
	var config := ConfigFile.new()
	for key in settings:
		config.set_value("preferences", key, settings[key])
	var err := _write_config_safely(config, SETTINGS_PATH)
	if err != OK:
		push_warning("Could not save game preferences: %d" % err)


func _load_config(path: String, versioned: bool) -> ConfigFile:
	# A missing main file with no promotion marker is a deliberate clean state.
	# If a promotion was interrupted, a complete temp or previous good backup
	# is recoverable without guessing at partially written values.
	var candidates: Array[String] = []
	if FileAccess.file_exists(path):
		candidates = [path, path + ".tmp", path + ".bak"]
	elif FileAccess.file_exists(path + ".tmp"):
		candidates = [path + ".tmp", path + ".bak"]
	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		var config := _read_single_config(candidate, versioned)
		if config != null:
			return config
	return null

func _read_single_config(path: String, versioned: bool) -> ConfigFile:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return null
	if versioned:
		if _safe_number(config.get_value("meta", "version", -1), -1, 20) != SAVE_VERSION:
			return null
		# A parseable prefix is not a complete checkpoint. Require the original
		# story/profile core fields; Echo, lore and later additions remain optional
		# for legacy compatibility. Existing per-field sanitizers handle bad types.
		if not config.has_section_key("progress", "checkpoint") or not config.has_section_key("profile", "completed_runs") or not config.has_section_key("profile", "best_time"):
			return null
	else:
		# A valid settings file has all three original preferences. Music is
		# optional for older releases. Do not accept a parseable truncated prefix.
		for key in ["volume", "reduced_motion", "assist"]:
			if not config.has_section_key("preferences", key):
				return null
	return config

func _write_config_safely(config: ConfigFile, path: String) -> Error:
	var temp := path + ".tmp"
	var previous := path + ".bak"
	var recovery_staging := temp + ".next"
	var versioned := path == SAVE_PATH
	var primary_valid := FileAccess.file_exists(path) and _read_single_config(path, versioned) != null
	# If a previous interrupted promotion left the only current generation in
	# temp, never truncate that recovery source while preparing the next save.
	var preserve_temp := not primary_valid and FileAccess.file_exists(temp) and _read_single_config(temp, versioned) != null
	var staging := recovery_staging if preserve_temp else temp
	var err := config.save(staging)
	if err != OK:
		return err
	if _read_single_config(staging, versioned) == null:
		return ERR_FILE_CORRUPT
	var original_moved := false
	if FileAccess.file_exists(path):
		# A malformed previous primary must not overwrite a valid recovery copy.
		# Only remove a corrupt primary after the complete temp was re-read.
		if not primary_valid:
			err = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			if err != OK:
				return err
		else:
			# Rotate one previous good copy, then promote the new validated file.
			if FileAccess.file_exists(previous):
				err = DirAccess.remove_absolute(ProjectSettings.globalize_path(previous))
				if err != OK:
					return err
			err = DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(previous))
			if err != OK:
				return err
			original_moved = true
	err = DirAccess.rename_absolute(ProjectSettings.globalize_path(staging), ProjectSettings.globalize_path(path))
	if err == OK:
		# A validated primary now wins. Only after promotion may the recovered
		# temp or a stale alternate staging file be discarded. Cleanup failure
		# is harmless to recovery because primary retains precedence.
		if preserve_temp and FileAccess.file_exists(temp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		if FileAccess.file_exists(recovery_staging):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(recovery_staging))
	if err != OK and original_moved:
		var restored := DirAccess.rename_absolute(ProjectSettings.globalize_path(previous), ProjectSettings.globalize_path(path))
		if restored != OK:
			push_warning("Checkpoint promotion interrupted; previous copy remains recoverable.")
	return err
