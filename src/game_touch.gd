class_name GameTouch
extends Control
## Optional mobile input overlay; all positions use the logical 960×640 viewport.
## No dependencies on game models, scenes, resources, menus, or project input maps.
## Parent enables it only in gameplay and consumes the action edges at physics tick.
##
## CanvasItem already owns the argument-less native visibility_changed signal.
## The additional typed signal tells parent UI whether touch controls are shown.
signal pause_requested
signal touch_visibility_changed(shown: bool)

const LOGICAL_SIZE := Vector2(960.0, 640.0)
const STICK_CENTER := Vector2(48.0, 502.0)
const STICK_RADIUS := 42.0
const STICK_TRAVEL := 30.0
const DEAD_ZONE := 0.15
const BUTTONS := {
	"attack": {"center": Vector2(912.0, 342.0), "radius": 36.0, "label": "PULSE"},
	"dash": {"center": Vector2(912.0, 426.0), "radius": 36.0, "label": "DASH"},
	"interact": {"center": Vector2(912.0, 510.0), "radius": 36.0, "label": "INTERACT"},
	"pause": {"center": Vector2(912.0, 120.0), "radius": 36.0, "label": "PAUSE"},
}
const ACTIONS := ["attack", "dash", "interact"]
const INK := Color(0.025, 0.075, 0.105, 0.61)
const TEAL := Color(0.35, 0.86, 0.78, 0.82)
const GOLD := Color(0.92, 0.76, 0.48, 0.88)
const PAPER := Color(0.97, 0.94, 0.84, 0.95)
const DIM := Color(0.53, 0.72, 0.73, 0.72)

@export var label_font: Font

var _gameplay := false
var _prefer_touch := false
# Explicit input preference survives subsequent stage/menu transitions. Until
# a real input chooses it, capability detection can retry after Web startup.
var _touch_preference_chosen := false
var _shown := false
var _stick_index: int = -1
var _move := Vector2.ZERO
var _knob := Vector2.ZERO
# Each finger receives exactly one role on press. A canceled/outside finger
# never re-arms by dragging into another control: a fresh press is required.
var _roles: Dictionary = {} # touch index -> stick/outside/action/pause
var _owners: Dictionary = {} # action/pause -> touch index
var _tokens: Dictionary = {} # touch index -> unique press serial
var _serial: int = 0
# Edge sets preserve quick tap-release pairs before the next physics tick.
# Releasing a canceled finger removes only its own not-yet-consumed edge.
var _edges: Dictionary = {"attack": {}, "dash": {}, "interact": {}}
var _blocked_indices: Dictionary = {} # suppress release/drag across mode changes
var _pause_pending := false
var _suppress_emulated_until: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_prefer_touch = _device_wants_touch()
	set_process_input(true)
	_sync_visibility()
	resized.connect(queue_redraw)


## Game shell calls this on every screen transition. Only the playing screen
## should pass true. Leaving gameplay clears inputs before menus receive focus.
func set_gameplay(active: bool) -> void:
	if _gameplay == active:
		_sync_visibility()
		return
	_gameplay = active
	_reset_contacts(true)
	if active and not _touch_preference_chosen and not _prefer_touch:
		_prefer_touch = _device_wants_touch()
	_sync_visibility()


func is_shown() -> bool:
	return _shown


## Returns an analogue vector with a small radial dead zone, clamped to length 1.
func movement() -> Vector2:
	return _move if _gameplay and _shown and not _pause_pending else Vector2.ZERO


## These are one-shot edges, not held button state. Multiple different buttons
## can be pressed in the same frame; multiple taps of one action collapse to one
## bool because the simulation accepts one edge per action per physics tick.
func consume_actions() -> Dictionary:
	var result := {"attack": false, "dash": false, "interact": false}
	if _gameplay and _shown and not _pause_pending:
		for role in ACTIONS:
			var pending: Dictionary = _edges[role]
			result[role] = not pending.is_empty()
	for role in ACTIONS:
		var pending: Dictionary = _edges[role]
		pending.clear()
	return result


## Optional keyboard/controller takeover. A fresh real touch shows controls
## again. This does not alter any other input maps or player settings.
func hide_for_keyboard() -> void:
	_touch_preference_chosen = true
	_prefer_touch = false
	_reset_contacts(true, false)
	_sync_visibility()


func _device_wants_touch() -> bool:
	# Native mobile can show the controls right away. A touchscreen laptop still
	# begins in desktop mode until it receives an actual ScreenTouch.
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	# Some Web builds do not report mobile feature tags. Query only local input
	# capability, not user-agent strings or external resources. Coarse primary
	# touch distinguishes phones/tablets from an ordinary mouse-first desktop.
	if OS.has_feature("web"):
		# JavaScriptBridge is a GDScript global singleton. Access its documented
		# API directly rather than depending on Engine's singleton registry.
		var result: Variant = JavaScriptBridge.eval("(typeof navigator !== 'undefined' && navigator.maxTouchPoints > 0 && typeof matchMedia === 'function' && matchMedia('(pointer: coarse)').matches)", true)
		return result is bool and result
	return false


func _sync_visibility() -> void:
	var wanted := _gameplay and _prefer_touch
	if _shown != wanted:
		_shown = wanted
		visible = wanted
		touch_visibility_changed.emit(wanted)
		queue_redraw()
	elif visible != wanted:
		visible = wanted


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_contacts(true)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		# Godot may synthesize a mouse sequence for a screen gesture. Suppress
		# only emulated mouse events during play or a one-frame menu transition,
		# not real desktop mouse or fresh menu touch input.
		if event.device == InputEvent.DEVICE_ID_EMULATION and (_gameplay or Engine.get_process_frames() <= _suppress_emulated_until):
			_mark_handled()
		return
	if event is InputEventScreenTouch:
		# Ignore desktop mouse-to-touch emulation: a mouse click must not make
		# the mobile controls appear or trigger a virtual action.
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_handle_touch(event)
	elif event is InputEventScreenDrag:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_handle_drag(event)


func _handle_touch(event: InputEventScreenTouch) -> void:
	var index := int(event.index)
	if _blocked_indices.has(index):
		if event.pressed and not event.canceled:
			# A new press means the old gesture ended (including lost releases).
			_blocked_indices.erase(index)
		else:
			_blocked_indices.erase(index)
			_suppress_mouse()
			_mark_handled()
			return
	if not _gameplay:
		# Genuine touches used to select Begin, enter an intro, navigate a
		# journal, or resume are strong evidence of touch intent. Remember the
		# preference, but neither draw controls nor consume a menu event. The
		# next playing screen can show the controls without a blind first tap.
		if event.pressed and not event.canceled:
			_touch_preference_chosen = true
			_prefer_touch = true
			_sync_visibility()
		return # Menus use the normal Godot touch-to-mouse/button path.
	_suppress_mouse()
	_mark_handled()
	# A valid pause release clears the gameplay input synchronously, but the
	# pause signal itself is deferred to prevent touch-to-mouse menu click-through.
	# Do not accept new presses in that one-frame interval.
	if _pause_pending:
		if event.pressed and not event.canceled:
			_blocked_indices[index] = true
		else:
			_blocked_indices.erase(index)
		return
	# Every genuine press reveals controls on a touch-capable desktop/browser.
	# A tap outside all controls still produces no game action.
	if event.canceled:
		_release(index, Vector2.INF, true)
		return
	var point: Vector2 = _touch_point(event)
	if event.pressed:
		_touch_preference_chosen = true
		_prefer_touch = true
		_sync_visibility()
		if _roles.has(index):
			return # Guard against duplicate press events from the same finger.
		_press(index, point)
	else:
		_release(index, point, not point.is_finite())
	queue_redraw()


func _handle_drag(event: InputEventScreenDrag) -> void:
	var index := int(event.index)
	if _blocked_indices.has(index):
		_suppress_mouse()
		_mark_handled()
		return
	if not _gameplay:
		return
	_suppress_mouse()
	_mark_handled()
	if _pause_pending or not _roles.has(index):
		return
	var point: Vector2 = _touch_point(event)
	var role := str(_roles[index])
	if role == "stick":
		_update_stick(point) # May extend outside the base; still clamped.
	elif BUTTONS.has(role) and not _inside_button(role, point):
		# A slide away cancels held highlighting and any pending (not consumed)
		# edge. It never begins a different action on the path.
		_cancel_press(index, role)
		_roles[index] = "outside"
	queue_redraw()


func _touch_point(event: InputEvent) -> Vector2:
	# Godot maps window touch coordinates into the viewport/canvas transform.
	# make_input_local handles CanvasLayers and any Control layout offset.
	var local: InputEvent = make_input_local(event)
	var point: Vector2 = local.position
	var extent: Vector2 = size
	if extent.x > 0.001 and extent.y > 0.001:
		point *= LOGICAL_SIZE / extent
	return point


func _press(index: int, point: Vector2) -> void:
	_serial += 1
	_tokens[index] = _serial
	var role := "outside"
	if point.is_finite() and point.distance_to(STICK_CENTER) <= STICK_RADIUS:
		if _stick_index < 0:
			_stick_index = index
			role = "stick"
			_update_stick(point)
	else:
		for candidate in BUTTONS:
			if not _inside_button(candidate, point):
				continue
			if not _owners.has(candidate):
				_owners[candidate] = index
				role = candidate
				if role in ACTIONS:
					var pending: Dictionary = _edges[role]
					pending[_serial] = true
			break
	_roles[index] = role


func _release(index: int, point: Vector2, canceled: bool) -> void:
	if not _roles.has(index):
		return
	var role := str(_roles[index])
	if role == "stick":
		_stick_index = -1
		_move = Vector2.ZERO
		_knob = Vector2.ZERO
	elif BUTTONS.has(role):
		var invalid := canceled or not _inside_button(role, point)
		if invalid:
			_cancel_press(index, role)
		else:
			_owners.erase(role)
			# Pulse/dash/interact were queued on press; valid quick releases
			# preserve their edge. Pause waits for a valid release so the same
			# finger cannot touch-through into a dialog created by that pause.
			if role == "pause" and not _pause_pending:
				# The pause finger itself already released; block every other
				# still-held finger, and clear pending edges NOW. Physics can
				# run before a deferred callback, so clearing only in
				# _commit_pause would leak one queued pulse/movement tick.
				_roles.erase(index)
				_tokens.erase(index)
				_reset_contacts(true, false)
				_pause_pending = true
				_commit_pause.call_deferred()
				return
	_roles.erase(index)
	_tokens.erase(index)
	queue_redraw()


func _cancel_press(index: int, role: String) -> void:
	if int(_owners.get(role, -1)) == index:
		_owners.erase(role)
	if role in ACTIONS:
		var pending: Dictionary = _edges[role]
		pending.erase(int(_tokens.get(index, -1)))


func _commit_pause() -> void:
	if not _pause_pending or not _gameplay:
		return
	_pause_pending = false
	_reset_contacts(true)
	_suppress_mouse()
	pause_requested.emit()


func _reset_contacts(block_followups: bool, cancel_pause: bool = true) -> void:
	if block_followups:
		for index in _roles:
			_blocked_indices[index] = true
		if not _roles.is_empty():
			_suppress_mouse()
	_roles.clear()
	_tokens.clear()
	_owners.clear()
	for role in ACTIONS:
		var pending: Dictionary = _edges[role]
		pending.clear()
	_stick_index = -1
	_move = Vector2.ZERO
	_knob = Vector2.ZERO
	if cancel_pause:
		_pause_pending = false
	queue_redraw()


func _suppress_mouse() -> void:
	_suppress_emulated_until = Engine.get_process_frames() + 1


func _mark_handled() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _inside_button(role: String, point: Vector2) -> bool:
	if not point.is_finite() or not BUTTONS.has(role):
		return false
	var spec: Dictionary = BUTTONS[role]
	return point.distance_to(Vector2(spec["center"])) <= float(spec["radius"])


func _update_stick(point: Vector2) -> void:
	if not point.is_finite():
		_move = Vector2.ZERO
		_knob = Vector2.ZERO
		return
	var delta := point - STICK_CENTER
	var length := delta.length()
	var amount := minf(length / STICK_TRAVEL, 1.0)
	_knob = delta.limit_length(STICK_TRAVEL)
	if amount <= DEAD_ZONE:
		_move = Vector2.ZERO
	else:
		_move = delta.normalized() * ((amount - DEAD_ZONE) / (1.0 - DEAD_ZONE))


func _draw() -> void:
	if not _shown:
		return
	var extent: Vector2 = size
	var scale_to := Vector2.ONE
	if extent.x > 0.001 and extent.y > 0.001:
		scale_to = extent / LOGICAL_SIZE
	draw_set_transform(Vector2.ZERO, 0.0, scale_to)
	_draw_stick()
	for role in BUTTONS:
		_draw_button(role)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Scaled integer-step silhouette, inspired by the game's inlaid gold/teal trim.
## Deliberately not a thin high-resolution circle: remains sharp with pixel art.
func _octagon(center: Vector2, radius: float) -> PackedVector2Array:
	var q := floorf(radius * 0.41)
	return PackedVector2Array([
		center + Vector2(-q, -radius), center + Vector2(q, -radius),
		center + Vector2(radius, -q), center + Vector2(radius, q),
		center + Vector2(q, radius), center + Vector2(-q, radius),
		center + Vector2(-radius, q), center + Vector2(-radius, -q),
	])


func _inlay(center: Vector2, radius: float, accent: Color, held: bool) -> void:
	var fill := INK
	if held:
		fill = Color(0.12, 0.27, 0.27, 0.70)
	draw_colored_polygon(_octagon(center, radius), fill)
	var line := _octagon(center, radius - 1.0)
	line.append(line[0])
	draw_polyline(line, accent, 2.0, false)
	# Small four-axis blocks carry the squared shoreline motif, keeping all
	# decorative marks comfortably inside the controller hit region.
	for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var p: Vector2 = center + axis * (radius - 5.0)
		draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), accent)


func _caption(text_value: String, center: Vector2, color: Color, height: int = 12) -> void:
	var font: Font = label_font if label_font != null else get_theme_default_font()
	if font == null:
		return
	var text_size: Vector2 = font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, height)
	var at := Vector2(roundf(center.x - text_size.x * 0.5), roundf(center.y))
	draw_string(font, at + Vector2(1.0, 1.0), text_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, height, Color(0.0, 0.0, 0.0, 0.87))
	draw_string(font, at, text_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, height, color)


func _draw_stick() -> void:
	_inlay(STICK_CENTER, STICK_RADIUS, TEAL, _stick_index >= 0)
	var center := STICK_CENTER
	for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var p: Vector2 = center + axis * 24.0
		draw_line(p, p + axis * 10.0, DIM, 2.0, false)
	draw_rect(Rect2(center - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), DIM)
	var knob_at := center + _knob.round()
	_inlay(knob_at, 14.0, GOLD if _stick_index >= 0 else DIM, _stick_index >= 0)
	draw_rect(Rect2(knob_at - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color(0.73, 0.89, 0.84, 0.72))
	_caption("MOVE", center + Vector2(0.0, 43.0), PAPER)


func _draw_button(role: String) -> void:
	var spec: Dictionary = BUTTONS[role]
	var center: Vector2 = spec["center"]
	var held := _owners.has(role)
	var accent := GOLD if role == "interact" or role == "pause" else TEAL
	_inlay(center, float(spec["radius"]), accent, held)
	var icon := center + Vector2(0.0, -8.0)
	match role:
		"attack":
			# Nested stepped diamonds evoke a pulse ripple.
			for radius in [14.0, 8.0]:
				var path := PackedVector2Array([icon + Vector2(0.0, -radius), icon + Vector2(radius, 0.0), icon + Vector2(0.0, radius), icon + Vector2(-radius, 0.0), icon + Vector2(0.0, -radius)])
				draw_polyline(path, accent, 2.0, false)
			draw_rect(Rect2(icon - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), PAPER)
		"dash":
			for x in [-8.0, 2.0]:
				var p := icon + Vector2(x, 0.0)
				draw_polyline(PackedVector2Array([p + Vector2(-4.0, -9.0), p + Vector2(6.0, 0.0), p + Vector2(-4.0, 9.0)]), accent, 3.0, false)
		"interact":
			# Small lantern glyph echoes the interact target.
			draw_rect(Rect2(icon + Vector2(-8.0, -8.0), Vector2(16.0, 16.0)), accent, false, 2.0)
			draw_rect(Rect2(icon + Vector2(-4.0, -12.0), Vector2(8.0, 4.0)), accent)
			draw_rect(Rect2(icon + Vector2(-10.0, 8.0), Vector2(20.0, 3.0)), accent)
			draw_rect(Rect2(icon + Vector2(-3.0, -5.0), Vector2(6.0, 10.0)), PAPER)
		"pause":
			draw_rect(Rect2(icon + Vector2(-8.0, -8.0), Vector2(5.0, 16.0)), accent)
			draw_rect(Rect2(icon + Vector2(3.0, -8.0), Vector2(5.0, 16.0)), accent)
	_caption(str(spec["label"]), center + Vector2(0.0, 20.0), PAPER, 11 if role == "interact" else 12)
