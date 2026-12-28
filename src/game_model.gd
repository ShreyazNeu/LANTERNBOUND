class_name GameModel
extends RefCounted
## Deterministic, engine-independent simulation for Lanternbound.
## All map coordinates are cell centers, all dynamic positions are world pixels.
## Scene presentation, sound and save I/O belong to the game shell.

const TILE: float = 24.0
const WIDTH: int = 32
const HEIGHT: int = 20
const PLAYER_RADIUS: float = 7.5
const INTERACT_RADIUS: float = 32.0
const PULSE_RADIUS: float = 59.0
const PULSE_COST: float = 18.0
const DASH_COST: float = 23.0
const BASE_HP: int = 5
const MAX_HP: int = 8
const STEP_MAX: float = 1.0 / 60.0
const CARDINALS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var level_index: int = 0
var level: Dictionary = {}
var player: Dictionary = {}
var enemies: Array = []
var beacons: Array = []
var items: Array = []
var effects: Array = []
var projectiles: Array = []
var event_log: Array = []
var status: String = "playing"
var time: float = 0.0
var level_time: float = 0.0
var shards: int = 0
var kills: int = 0
var death_count: int = 0
var exit_pos: Vector2 = Vector2.ZERO
var boss_defeated: bool = true
var assist: bool = false
var echo_trial: bool = false
var _levels: Array = []
var _exit_announced: bool = false
var _level_had_boss: bool = false
var _path_field: Dictionary = {}
var _path_target: Vector2i = Vector2i(-999, -999)
var _path_refresh: float = 0.0
var _pulse_id: int = 0
var _enemy_serial: int = 0
var _step_clock: float = 0.0

func load_level(index: int, levels: Array, carry: Dictionary = {}) -> void:
	_levels = levels
	level_index = clampi(index, 0, maxi(0, levels.size() - 1))
	if levels.is_empty():
		level = {}
		player = {}
		status = "dead"
		_event("blocked", "No levels are available.")
		return
	level = levels[level_index].duplicate(true)
	echo_trial = str(level.get("difficulty", "")) == "echo"
	level_time = 0.0
	time = maxf(0.0, float(carry.get("time", 0.0)))
	shards = maxi(0, int(carry.get("shards", 0)))
	kills = maxi(0, int(carry.get("kills", 0)))
	death_count = maxi(0, int(carry.get("death_count", 0)))
	var prior_player: Dictionary = carry.get("player", {})
	var max_health: int = clampi(int(carry.get("max_hp", prior_player.get("max_hp", BASE_HP))), BASE_HP, MAX_HP)
	# All stages begin with a full, reliable checkpoint. No damaged-save trap.
	var start: Vector2 = cell_center(_as_cell(level.get("spawn", Vector2i(2, 2))))
	if not _can_place(start, PLAYER_RADIUS):
		start = _find_safe_cell(start, PLAYER_RADIUS)
	player = {
		"pos": start, "hp": max_health, "max_hp": max_health, "energy": 100.0,
		"facing": Vector2.DOWN, "dash_dir": Vector2.DOWN, "dash": 0.0,
		"dash_cooldown": 0.0, "attack": 0.0, "attack_cooldown": 0.0,
		"invulnerable": 0.7, "hurt": 0.0, "moving": false, "velocity": Vector2.ZERO,
		"hazard_clock": 0.0, "hint_cooldown": 0.0,
	}
	enemies.clear()
	beacons.clear()
	items.clear()
	effects.clear()
	projectiles.clear()
	event_log.clear()
	status = "playing"
	_exit_announced = false
	_level_had_boss = false
	boss_defeated = true
	_path_field.clear()
	_path_target = Vector2i(-999, -999)
	_path_refresh = 0.0
	_enemy_serial = 0
	_pulse_id = 0
	_step_clock = 0.0
	exit_pos = cell_center(_as_cell(level.get("exit", Vector2i(WIDTH - 3, HEIGHT - 3))))
	if not _can_place(exit_pos, PLAYER_RADIUS):
		exit_pos = _find_safe_cell(exit_pos, PLAYER_RADIUS)
	for entry in level.get("beacons", []):
		var cell: Vector2i = _as_cell(entry)
		var pos: Vector2 = cell_center(cell)
		if not _can_place(pos, 4.0):
			pos = _find_safe_cell(pos, 4.0)
		beacons.append({"pos": pos, "cell": pixel_cell(pos), "lit": false, "glow": 0.0,
			"warded": false, "guarded": false, "guard_ids": [], "guards_remaining": 0})
	for entry in level.get("items", []):
		if entry is Dictionary:
			_add_item(str(entry.get("kind", "shard")), cell_center(_as_cell(entry)))
	for entry in level.get("enemies", []):
		if entry is Dictionary:
			_add_enemy(str(entry.get("type", "lurker")), cell_center(_as_cell(entry)))
	_configure_wards()
	boss_defeated = not _level_had_boss
	_event("level_start", str(level.get("intro", "Find and kindle every beacon.")), {"level": level_index})
	_check_exit()

func snapshot() -> Dictionary:
	# JSON-safe checkpoint fields. Runtime vectors/entities are deliberately omitted.
	var max_health: int = int(player.get("max_hp", BASE_HP))
	var health: int = int(player.get("hp", max_health))
	var en: float = float(player.get("energy", 100.0))
	return {
		"level_index": level_index, "next_level": mini(level_index + (1 if status in ["cleared", "won"] else 0), maxi(0, _levels.size() - 1)),
		"hp": health, "max_hp": max_health, "energy": en,
		"player": {"hp": health, "max_hp": max_health, "energy": en},
		"shards": shards, "kills": kills, "death_count": death_count,
		"time": time, "level_time": level_time,
		"status": status, "echo_trial": echo_trial, "cleared": status in ["cleared", "won"],
		"lit_count": lit_count(), "beacons_total": beacons.size(), "boss_defeated": boss_defeated,
	}

func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE

func pixel_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))

func _as_cell(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	if value is Vector2:
		return Vector2i(value)
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	if value is Dictionary:
		if value.has("cell"):
			return _as_cell(value["cell"])
		if value.has("x") and value.has("y"):
			return Vector2i(int(value["x"]), int(value["y"]))
	return Vector2i(2, 2)

func tile_at(cell: Vector2i) -> String:
	if cell.x < 0 or cell.x >= WIDTH or cell.y < 0 or cell.y >= HEIGHT:
		return "#"
	var rows: Array = level.get("rows", [])
	if cell.y >= rows.size():
		return "#"
	var row: String = str(rows[cell.y])
	if cell.x >= row.length():
		return "#"
	return row.substr(cell.x, 1)

func tile_at_pos(pos: Vector2) -> String:
	return tile_at(pixel_cell(pos))

func lit_count() -> int:
	var count: int = 0
	for b in beacons:
		if bool(b.get("lit", false)):
			count += 1
	return count

func all_beacons_lit() -> bool:
	return lit_count() == beacons.size()

func exit_unlocked() -> bool:
	return all_beacons_lit() and boss_defeated

func guarded_count() -> int:
	var count: int = 0
	for b in beacons:
		if bool(b.get("guarded", false)):
			count += 1
	return count

func remaining_guards() -> int:
	var ids: Dictionary = {}
	for b in beacons:
		if bool(b.get("guarded", false)):
			for id in b.get("guard_ids", []):
				ids[id] = true
	var count: int = 0
	for enemy in enemies:
		if int(enemy["hp"]) > 0 and ids.has(enemy["id"]):
			count += 1
	return count

func objective_text() -> String:
	if not all_beacons_lit():
		if guarded_count() > 0:
			return "Kindle %d/%d • Break %d ward%s" % [lit_count(), beacons.size(), guarded_count(), "" if guarded_count() == 1 else "s"]
		return "Kindle the beacons  %d / %d" % [lit_count(), beacons.size()]
	if not boss_defeated:
		return "Defeat the drowned Warden"
	return "Gate open • Reach and interact"

func step(dt: float, movement: Vector2, actions: Dictionary = {}) -> void:
	if status != "playing" or player.is_empty() or not is_finite(dt) or dt <= 0.0:
		return
	# Small steps prevent tunneling and make frame-rate variation predictable.
	# A suspended window never leaps an arbitrarily large simulation interval.
	var left: float = minf(dt, 0.5)
	var dir: Vector2 = movement.limit_length(1.0) if movement.is_finite() else Vector2.ZERO
	var first: bool = true
	while left > 0.000001 and status == "playing":
		var elapsed: float = minf(STEP_MAX, left)
		_substep(elapsed, dir, actions if first else {})
		left -= elapsed
		first = false

func _substep(dt: float, movement: Vector2, actions: Dictionary) -> void:
	time += dt
	level_time += dt
	_step_clock += dt
	for k in ["attack", "dash", "attack_cooldown", "dash_cooldown", "invulnerable", "hurt", "hint_cooldown", "hazard_clock"]:
		player[k] = maxf(0.0, float(player[k]) - dt)
	var pos: Vector2 = player["pos"]
	if movement.length_squared() > 0.01 and float(player["dash"]) <= 0.0:
		# A committed dash travels and faces its locked direction until it ends.
		player["facing"] = movement.normalized()
	var en: float = float(player["energy"])
	# Recharge is time-based, rather than tied to frame count or enemy kills.
	var recovery: float = 13.5 if float(player["attack"]) > 0.0 else 23.0
	if float(player["dash"]) <= 0.0:
		player["energy"] = minf(100.0, en + dt * recovery)
	if bool(actions.get("dash", false)):
		_try_dash(movement)
	if bool(actions.get("attack", false)):
		_try_attack()
	if bool(actions.get("interact", false)):
		_try_interact()
		if status != "playing":
			return
	var velocity: Vector2 = Vector2.ZERO
	if float(player["dash"]) > 0.0:
		velocity = Vector2(player["dash_dir"]) * 356.0
	else:
		var speed: float = 116.0
		if tile_at_pos(pos) == "~":
			speed *= 0.63
		velocity = movement * speed
	var target: Vector2 = _move_circle(pos, velocity * dt, PLAYER_RADIUS)
	player["pos"] = target
	player["velocity"] = (target - pos) / maxf(dt, 0.000001)
	player["moving"] = target.distance_squared_to(pos) > 0.001
	# Small trail accents, limited to avoid a frame-relative particle flood.
	if float(player["dash"]) > 0.0 and int(_step_clock * 28.0) != int((_step_clock - dt) * 28.0):
		_fx(pos, "dash", 0.22, {"dir": player["dash_dir"], "radius": PLAYER_RADIUS})
	# Coral/spike tiles are visible, dodgeable and only harm after a grace window.
	if tile_at_pos(target) == "^" and float(player["hazard_clock"]) <= 0.0:
		if _hurt_player(1, Vector2.ZERO, "coral"):
			player["hazard_clock"] = 0.9
	if status != "playing":
		return
	_tick_pickups(dt)
	_tick_beacons(dt)
	_path_refresh -= dt
	if _path_refresh <= 0.0:
		_update_path_field()
		_path_refresh = 0.22
	_tick_enemies(dt)
	if status != "playing":
		return
	_tick_projectiles(dt)
	_tick_fx(dt)
	_check_exit()

func _try_dash(movement: Vector2) -> void:
	if float(player["dash_cooldown"]) > 0.0 or float(player["dash"]) > 0.0:
		return
	if float(player["energy"]) < DASH_COST:
		_low_energy()
		return
	var dir: Vector2 = movement.normalized() if movement.length_squared() > 0.01 else Vector2(player["facing"]).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	player["energy"] = maxf(0.0, float(player["energy"]) - DASH_COST)
	player["dash_dir"] = dir
	player["facing"] = dir
	player["dash"] = 0.18
	player["dash_cooldown"] = 0.46
	player["invulnerable"] = maxf(float(player["invulnerable"]), 0.25)
	_fx(player["pos"], "dash", 0.24, {"dir": dir, "radius": 12.0})
	_event("dash", "", {"pos": player["pos"], "dir": dir})

func _try_attack() -> void:
	if float(player["attack_cooldown"]) > 0.0:
		return
	if float(player["energy"]) < PULSE_COST:
		_low_energy()
		return
	player["energy"] = maxf(0.0, float(player["energy"]) - PULSE_COST)
	player["attack"] = 0.28
	player["attack_cooldown"] = 0.38
	_pulse_id += 1
	var pos: Vector2 = player["pos"]
	_fx(pos, "pulse", 0.31, {"radius": PULSE_RADIUS, "dir": player["facing"]})
	_event("attack", "", {"pos": pos, "radius": PULSE_RADIUS})
	# Radial lantern pulse is forgiving about aim, but walls block the light.
	for enemy in enemies:
		if int(enemy["hp"]) <= 0:
			continue
		var ep: Vector2 = enemy["pos"]
		if pos.distance_to(ep) <= PULSE_RADIUS + float(enemy["body_radius"]) and _line_clear(pos, ep):
			_hurt_enemy(enemy, 1, (ep - pos).normalized())
	# A well-timed light pulse dissolves hostile bolts as well as enemies.
	for i in range(projectiles.size() - 1, -1, -1):
		var bolt: Dictionary = projectiles[i]
		var bp: Vector2 = bolt["pos"]
		if bp.distance_to(pos) <= PULSE_RADIUS and _line_clear(pos, bp):
			_fx(bp, "spark", 0.20, {"radius": 9.0})
			projectiles.remove_at(i)

func _low_energy() -> void:
	if float(player["hint_cooldown"]) <= 0.0:
		player["hint_cooldown"] = 1.2
		_event("hint", "Lantern dim. Let the light recharge.")

func interaction_target() -> Dictionary:
	# Rendering and actual activation share one range, LOS and priority rule.
	# An unlit beacon takes priority over the nearby gate, even if guarded.
	if player.is_empty() or not player.has("pos"):
		return {}
	var pos: Vector2 = player["pos"]
	var nearest: int = -1
	var best: float = INTERACT_RADIUS * INTERACT_RADIUS
	for i in range(beacons.size()):
		var b: Dictionary = beacons[i]
		var bp: Vector2 = b["pos"]
		if bool(b["lit"]) or not _line_clear(pos, bp):
			continue
		var dist: float = pos.distance_squared_to(bp)
		if dist <= best:
			best = dist
			nearest = i
	if nearest >= 0:
		var b: Dictionary = beacons[nearest]
		var guarded: bool = bool(b.get("guarded", false))
		return {"kind": "beacon", "index": nearest, "pos": b["pos"],
			"label": "CLEAR GUARDS" if guarded else "KINDLE", "blocked": guarded}
	if pos.distance_to(exit_pos) <= INTERACT_RADIUS + 2.0 and _line_clear(pos, exit_pos):
		var locked: bool = not exit_unlocked()
		return {"kind": "gate", "pos": exit_pos, "label": "SEALED" if locked else "ENTER", "blocked": locked}
	return {}

func _try_interact() -> void:
	var target: Dictionary = interaction_target()
	if str(target.get("kind", "")) == "beacon":
		var nearest: int = int(target["index"])
		var b: Dictionary = beacons[nearest]
		if bool(b.get("guarded", false)):
			var n: int = int(b.get("guards_remaining", 0))
			_event("ward_blocked", "Ward sealed: defeat %d marked guardian%s." % [n, "" if n == 1 else "s"], {"index": nearest, "guard_ids": b["guard_ids"].duplicate()})
			_fx(b["pos"], "ward", 0.36, {"radius": 28.0, "guards_remaining": n})
			return
		b["lit"] = true
		b["glow"] = 1.0
		player["hp"] = mini(int(player["max_hp"]), int(player["hp"]) + 1)
		player["energy"] = minf(100.0, float(player["energy"]) + 42.0)
		_fx(b["pos"], "beacon", 0.62, {"radius": 50.0})
		_event("beacon", "Lantern restored  %d / %d" % [lit_count(), beacons.size()], {"index": nearest, "pos": b["pos"]})
		_check_exit()
		return
	if str(target.get("kind", "")) == "gate":
		if not exit_unlocked():
			_event("blocked", "The gate needs every lantern." if not all_beacons_lit() else "The Warden holds the final gate.")
			return
		status = "won" if level_index >= _levels.size() - 1 else "cleared"
		_fx(exit_pos, "beacon", 0.8, {"radius": 64.0})
		_event("clear", str(level.get("outro", "The gate opens. Follow the light.")), {"level": level_index, "final": level_index >= _levels.size() - 1})
		return
	if float(player["hint_cooldown"]) <= 0.0:
		player["hint_cooldown"] = 0.7
		_event("hint", "Stand beside an unlit beacon or the gate, then interact.")

func _check_exit() -> void:
	if exit_unlocked() and not _exit_announced:
		_exit_announced = true
		_fx(exit_pos, "beacon", 1.0, {"radius": 52.0})
		_event("gate_open", "The gate is open. Follow the golden light.", {"pos": exit_pos})

func _tick_beacons(dt: float) -> void:
	for b in beacons:
		b["glow"] = maxf(0.0, float(b["glow"]) - dt * 0.9)

func _add_item(kind: String, pos: Vector2) -> void:
	if kind not in ["shard", "heart", "spark"]:
		kind = "shard"
	if not _can_place(pos, 3.0):
		pos = _find_safe_cell(pos, 3.0)
	items.append({"kind": kind, "pos": pos, "cell": pixel_cell(pos), "age": 0.0})

func _tick_pickups(dt: float) -> void:
	var pos: Vector2 = player["pos"]
	for i in range(items.size() - 1, -1, -1):
		var item: Dictionary = items[i]
		item["age"] = float(item.get("age", 0.0)) + dt
		var ip: Vector2 = item["pos"]
		# Pickup radius allows forgiving collection while still respecting a wall.
		if pos.distance_to(ip) > 17.0 or not _line_clear(pos, ip):
			continue
		var kind: String = str(item["kind"])
		var msg: String = ""
		match kind:
			"heart":
				if int(player["hp"]) >= int(player["max_hp"]):
					continue # Leave it for later, rather than wasting recovery.
				player["hp"] = mini(int(player["max_hp"]), int(player["hp"]) + 2)
				msg = "Heart recovered"
			"spark":
				if float(player["energy"]) >= 99.9:
					continue
				player["energy"] = minf(100.0, float(player["energy"]) + 55.0)
				msg = "Lantern renewed"
			_:
				shards += 1
				msg = "Memory shard  %d" % shards
				# Optional exploration reward; neither shards nor kills lock progression.
				if shards % 4 == 0 and int(player["max_hp"]) < MAX_HP:
					player["max_hp"] = int(player["max_hp"]) + 1
					player["hp"] = int(player["max_hp"])
					msg = "Lantern strengthened! +1 heart"
		_fx(ip, "pickup", 0.39, {"radius": 15.0, "item": kind})
		_event("pickup", msg, {"kind_item": kind, "pos": ip, "shards": shards})
		items.remove_at(i)

func _add_enemy(kind: String, pos: Vector2) -> void:
	var spawn_cell: Vector2i = pixel_cell(pos)
	var hp: int = 2
	var radius: float = 8.0
	var speed: float = 64.0
	match kind:
		"wisp":
			hp = 2
			radius = 7.0
			speed = 56.0
		"sentinel":
			hp = 4
			radius = 10.0
			speed = 48.0
		"warden":
			hp = 12
			radius = 11.0
			speed = 77.0
			_level_had_boss = true
		_:
			kind = "lurker"
	if not _can_place(pos, radius):
		pos = _find_safe_cell(pos, radius)
	_enemy_serial += 1
	enemies.append({
		"id": _enemy_serial, "pos": pos, "home": pos, "spawn_cell": spawn_cell, "type": kind,
		"guarding": false, "guarded_beacons": [],
		"hp": hp, "max_hp": hp, "body_radius": radius, "speed": speed,
		"state": "idle", "phase": 1, "timer": 0.0, "windup_total": 1.0,
		"attack_dir": Vector2.DOWN, "facing": Vector2.DOWN,
		"telegraph": 0.0, "radius": 0.0, "pattern": "",
		"cooldown": 0.42 + float(_enemy_serial % 4) * 0.12,
		"hurt": 0.0, "invulnerable": 0.0, "hit_once": false,
		"attack_serial": 0, "aggro": false, "velocity": Vector2.ZERO,
	})

func _configure_wards() -> void:
	# Authored links use the guardian's fixed spawn cell / stable runtime ID.
	# Malformed or absent ward metadata fails open rather than soft-locking a run.
	for spec in level.get("wards", []):
		if not spec is Dictionary or not spec.has("cell") or not spec.has("guardians"):
			continue
		var target_cell: Vector2i = _as_cell(spec["cell"])
		var index: int = -1
		for i in range(beacons.size()):
			if Vector2i(beacons[i]["cell"]) == target_cell:
				index = i
				break
		if index < 0 or not spec["guardians"] is Array:
			continue
		var b: Dictionary = beacons[index]
		var ids: Array = b["guard_ids"]
		for spawn in spec["guardians"]:
			var cell: Vector2i = _as_cell(spawn)
			for enemy in enemies:
				if Vector2i(enemy["spawn_cell"]) != cell:
					continue
				var id: int = int(enemy["id"])
				if id not in ids:
					ids.append(id)
				enemy["guarding"] = true
				var links: Array = enemy["guarded_beacons"]
				if index not in links:
					links.append(index)
		b["warded"] = not ids.is_empty()
	_refresh_wards(false)

func _refresh_wards(announce: bool) -> void:
	for i in range(beacons.size()):
		var b: Dictionary = beacons[i]
		if not bool(b.get("warded", false)):
			continue
		var before: int = int(b["guards_remaining"])
		var n: int = 0
		for enemy in enemies:
			if enemy["id"] in b["guard_ids"] and int(enemy["hp"]) > 0:
				n += 1
		b["guards_remaining"] = n
		b["guarded"] = n > 0
		if announce and before > 0 and n == 0:
			_fx(b["pos"], "ward", 0.68, {"radius": 54.0, "guards_remaining": 0})
			_event("ward_broken", "Ward broken! Kindle the freed beacon.", {"index": i, "pos": b["pos"]})
		elif announce and n < before:
			_event("ward_guard_down", "%d marked guardian%s remain." % [n, "" if n == 1 else "s"], {"index": i, "remaining": n})

func _hurt_enemy(enemy: Dictionary, amount: int, away: Vector2) -> void:
	if int(enemy["hp"]) <= 0 or float(enemy["invulnerable"]) > 0.0:
		return
	enemy["hp"] = maxi(0, int(enemy["hp"]) - amount)
	enemy["hurt"] = 0.22
	enemy["invulnerable"] = 0.12
	var pos: Vector2 = enemy["pos"]
	_fx(pos, "hit", 0.24, {"radius": 11.0, "dir": away})
	if int(enemy["hp"]) <= 0:
		enemy["state"] = "dead"
		enemy["velocity"] = Vector2.ZERO
		enemy["telegraph"] = 0.0
		kills += 1
		if bool(enemy.get("guarding", false)):
			_refresh_wards(true)
		_fx(pos, "death", 0.44, {"radius": 25.0, "enemy_type": enemy["type"]})
		if str(enemy["type"]) == "warden":
			boss_defeated = true
			for other in enemies:
				if str(other["type"]) == "warden" and int(other["hp"]) > 0:
					boss_defeated = false
					break
			# Avoid a frustrating leftover projectile after the boss goes down.
			if boss_defeated:
				projectiles.clear()
				_event("boss_defeated", "The Warden's light returns.", {"pos": pos})
		else:
			_event("enemy_down", "", {"type": enemy["type"], "pos": pos})
			# Deterministic occasional recovery. No random loot or required grinding.
			if int(enemy["id"]) % 5 == 0:
				_add_item("heart", pos)
			elif int(enemy["id"]) % 3 == 0:
				_add_item("spark", pos)
		_check_exit()
		return
	if str(enemy["type"]) == "warden":
		var hp: int = int(enemy["hp"])
		var phase: int = 3 if hp <= 4 else (2 if hp <= 8 else 1)
		if phase != int(enemy["phase"]):
			enemy["phase"] = phase
			enemy["state"] = "stunned"
			enemy["timer"] = 0.82
			enemy["telegraph"] = 0.0
			enemy["cooldown"] = 0.55
			_fx(pos, "ward", 0.7, {"radius": 72.0, "phase": phase})
			projectiles.clear()
			_event("phase", "The Warden awakens — phase %d / 3" % phase, {"phase": phase, "pos": pos})
	else:
		enemy["pos"] = _move_circle(pos, away * 10.0, float(enemy["body_radius"]))
		# A pulse can interrupt a normal enemy's windup, not a boss attack.
		enemy["state"] = "stunned"
		enemy["timer"] = 0.28
		enemy["telegraph"] = 0.0
		enemy["cooldown"] = maxf(float(enemy["cooldown"]), 0.55)

func _hurt_player(amount: int, away: Vector2, source: String) -> bool:
	if status != "playing" or float(player["invulnerable"]) > 0.0 or float(player["dash"]) > 0.0:
		return false
	player["hp"] = maxi(0, int(player["hp"]) - amount)
	player["invulnerable"] = 1.65 if assist else 1.10
	player["hurt"] = 0.28
	var pos: Vector2 = player["pos"]
	_fx(pos, "hurt", 0.38, {"radius": 22.0, "dir": away})
	if away.length_squared() > 0.01:
		player["pos"] = _move_circle(pos, away.normalized() * 14.0, PLAYER_RADIUS)
	_event("damage", "Careful — %s!" % source, {"hp": player["hp"], "pos": pos, "source": source})
	if int(player["hp"]) <= 0:
		status = "dead"
		death_count += 1
		_fx(player["pos"], "death", 0.8, {"radius": 55.0})
		_event("death", "The lantern fades. Your checkpoint endures.", {"level": level_index})
	return true

func _echo_active() -> bool:
	# Assist is intentionally an override, even inside a harder authored trial.
	return echo_trial and not assist

func _enemy_move_scale(kind: String) -> float:
	if assist:
		return 0.78
	if _echo_active():
		return 1.12 if kind == "warden" else 1.15
	return 1.0

func _enemy_charge_scale() -> float:
	return 0.73 if assist else (1.12 if _echo_active() else 1.0)

func _charge_speed(enemy: Dictionary) -> float:
	var kind: String = str(enemy["type"])
	var speed: float = 235.0 if kind == "warden" else 205.0
	if kind == "warden":
		speed += float(int(enemy["phase"]) - 1) * 22.0
	return speed * _enemy_charge_scale()

func _charge_duration(enemy: Dictionary) -> float:
	return (0.33 if _echo_active() else 0.35) if str(enemy["type"]) == "warden" else 0.22

func lunge_preview(enemy: Dictionary) -> Dictionary:
	# Read-only renderer query. Simulate the SAME wall-sliding movement, speed
	# and remaining timer as the committed charge. The charge moves once after
	# its timer first reaches zero, so include one conservative full step.
	# The physical contact radius is exposed separately from a one-step
	# safety margin which covers fractional substeps and pixel rounding.
	if str(enemy.get("pattern", "")) != "lunge" or int(enemy.get("hp", 0)) <= 0:
		return {}
	var state: String = str(enemy.get("state", ""))
	if state not in ["windup", "charge"]:
		return {}
	var direction: Vector2 = Vector2(enemy.get("attack_dir", Vector2.DOWN)).normalized()
	if direction.length_squared() < 0.0001:
		direction = Vector2.DOWN
	var duration: float = float(enemy["timer"]) if state == "charge" else _charge_duration(enemy)
	var speed: float = _charge_speed(enemy)
	var body: float = float(enemy["body_radius"])
	var physical_radius: float = body + PLAYER_RADIUS + 5.0
	var origin: Vector2 = enemy["pos"]
	var pos: Vector2 = origin
	var points: PackedVector2Array = PackedVector2Array([pos])
	var reach: float = 0.0
	var max_step: float = speed * STEP_MAX
	var padding: float = ceilf(max_step)
	var max_travel: float = speed * (maxf(0.0, duration) + STEP_MAX)
	var count: int = maxi(1, ceili((maxf(0.0, duration) + STEP_MAX) / STEP_MAX))
	# A fixed-step predicted line is exact on clear floor. Around a wall corner
	# a different fractional step can slide farther down one axis instead.
	# Detect proximity using the ideal path with body + one-step clearance, plus
	# sample spacing. In these cases augment the main line with the guaranteed
	# monotone-axis movement bound: each component can only advance by its
	# intended signed velocity for at most duration + one step.
	var conservative: bool = false
	var checks: int = maxi(1, ceili(max_travel / maxf(1.0, max_step * 0.5)))
	var sample_spacing: float = max_travel / float(checks)
	for i in range(checks + 1):
		if not _can_place(origin + direction * (sample_spacing * float(i)), body + max_step + sample_spacing):
			conservative = true
			break
	for i in range(count):
		var next: Vector2 = _move_circle(pos, direction * speed * STEP_MAX, body)
		var travel: float = pos.distance_to(next)
		if travel < max_step - 0.001:
			conservative = true
		if travel > 0.0001:
			points.append(next)
			reach += travel
		pos = next
		if travel / STEP_MAX < 1.0:
			break # Runtime also stops a charge whose velocity is blocked.
	# Bounds already include the actual contact radius and the safety margin.
	# Clip to the playfield, not the UI. A renderer should display this faint
	# extra region only when conservative=true; the main path remains visible.
	var fallback_bounds: Rect2 = Rect2()
	if conservative:
		var intended_end: Vector2 = origin + direction * max_travel
		var lower: Vector2 = Vector2(minf(origin.x, intended_end.x), minf(origin.y, intended_end.y))
		var upper: Vector2 = Vector2(maxf(origin.x, intended_end.x), maxf(origin.y, intended_end.y))
		fallback_bounds = Rect2(lower, upper - lower).grow(physical_radius + padding)
		fallback_bounds = fallback_bounds.intersection(Rect2(Vector2.ZERO, Vector2(WIDTH * TILE, HEIGHT * TILE)))
	return {"points": points, "radius": physical_radius, "padding": padding,
		"reach": reach, "dir": direction, "duration": duration, "speed": speed,
		"conservative": conservative, "fallback_bounds": fallback_bounds}

func _projectile_scale() -> float:
	return 0.76 if assist else (1.15 if _echo_active() else 1.0)

func _tick_enemies(dt: float) -> void:
	var pp: Vector2 = player["pos"]
	for enemy in enemies:
		if int(enemy["hp"]) <= 0:
			continue
		enemy["hurt"] = maxf(0.0, float(enemy["hurt"]) - dt)
		enemy["invulnerable"] = maxf(0.0, float(enemy["invulnerable"]) - dt)
		enemy["timer"] = maxf(0.0, float(enemy["timer"]) - dt)
		enemy["cooldown"] = maxf(0.0, float(enemy["cooldown"]) - dt)
		var kind: String = str(enemy["type"])
		var pos: Vector2 = enemy["pos"]
		var to_player: Vector2 = pp - pos
		var dist: float = to_player.length()
		var dir: Vector2 = to_player.normalized() if dist > 0.001 else Vector2.DOWN
		var sight: bool = dist < (325.0 if kind == "warden" else 205.0) and _line_clear(pos, pp)
		enemy["velocity"] = Vector2.ZERO
		var state: String = str(enemy["state"])
		match state:
			"windup":
				var total: float = maxf(float(enemy["windup_total"]), 0.01)
				enemy["telegraph"] = clampf(1.0 - float(enemy["timer"]) / total, 0.0, 1.0)
				if float(enemy["timer"]) <= 0.0:
					_execute_enemy_attack(enemy)
			"charge":
				var charge_dir: Vector2 = enemy["attack_dir"]
				var speed: float = _charge_speed(enemy)
				_move_enemy(enemy, charge_dir * speed * dt, dt)
				var ep: Vector2 = enemy["pos"]
				var now_pp: Vector2 = player["pos"]
				var touch: float = float(enemy["body_radius"]) + PLAYER_RADIUS + 5.0
				if not bool(enemy["hit_once"]) and ep.distance_to(now_pp) <= touch and _line_clear(ep, now_pp):
					enemy["hit_once"] = true
					_hurt_player(1, (now_pp - ep).normalized(), "charging " + kind)
				if float(enemy["timer"]) <= 0.0 or Vector2(enemy["velocity"]).length_squared() < 1.0:
					_recover_enemy(enemy, 0.76 if kind == "warden" else 0.61)
			"recover", "stunned":
				enemy["telegraph"] = 0.0
				if float(enemy["timer"]) <= 0.0:
					enemy["state"] = "chase"
			_:
				# Aggro is earned through visibility; a chase persists around corners.
				if sight:
					enemy["aggro"] = true
				if not bool(enemy["aggro"]):
					enemy["state"] = "idle"
					continue
				enemy["state"] = "chase"
				if dist > 0.01:
					enemy["facing"] = dir
				var attack_range: float = 38.0
				if kind == "wisp":
					attack_range = 142.0
				elif kind == "sentinel":
					attack_range = 46.0
				elif kind == "warden":
					attack_range = 112.0
				if sight and dist <= attack_range and float(enemy["cooldown"]) <= 0.0:
					_start_enemy_attack(enemy, dir, dist)
				else:
					var desire: Vector2 = _chase_direction(pos, pp, float(enemy["body_radius"]))
					# Wisps are ranged creatures; allow a readable near-range retreat.
					if sight and kind == "wisp" and dist < 64.0:
						desire = -dir
					elif sight and kind == "wisp" and dist < 117.0:
						desire = Vector2.ZERO
					elif sight and kind != "wisp" and dist < float(enemy["body_radius"]) + PLAYER_RADIUS + 6.0:
						desire = Vector2.ZERO
					var seek_speed: float = float(enemy["speed"])
					if kind == "warden":
						seek_speed += float(int(enemy["phase"]) - 1) * 9.0
					var repel: Vector2 = _enemy_separation(enemy)
					var adjusted: Vector2 = (desire + repel * 0.46).limit_length(1.0)
					_move_enemy(enemy, adjusted * seek_speed * _enemy_move_scale(kind) * dt, dt)
		if status != "playing":
			break

func _start_enemy_attack(enemy: Dictionary, dir: Vector2, dist: float) -> void:
	var kind: String = str(enemy["type"])
	var wind: float = 0.58
	var pattern: String = "lunge"
	var radius: float = 18.0
	if kind == "wisp":
		wind = 0.82
		pattern = "volley"
		radius = 8.0
	elif kind == "sentinel":
		wind = 0.78
		pattern = "slam"
		radius = 39.0
	elif kind == "warden":
		var phase: int = int(enemy["phase"])
		var counter: int = int(enemy["attack_serial"])
		var patterns: Array = ["lunge", "slam", "volley"] if phase == 1 else (["slam", "lunge", "ring", "volley"] if phase == 2 else ["ring", "lunge", "slam", "volley", "lunge"])
		pattern = str(patterns[counter % patterns.size()])
		# A slow huge slam at range is fine: readable, no unavoidable contact hit.
		if pattern == "slam" and dist > 82.0:
			pattern = "volley"
		wind = 0.93 if pattern == "slam" else 0.90
		wind -= float(phase - 1) * 0.085
		radius = 55.0 + float(phase - 1) * 5.0 if pattern == "slam" else (18.0 if pattern == "lunge" else 11.0)
	if assist:
		wind += 0.22
	elif _echo_active():
		wind = maxf(0.64 if kind == "warden" else 0.48, wind * 0.87)
	enemy["attack_serial"] = int(enemy["attack_serial"]) + 1
	enemy["state"] = "windup"
	enemy["pattern"] = pattern
	enemy["attack_dir"] = dir
	enemy["facing"] = dir
	enemy["timer"] = wind
	enemy["windup_total"] = wind
	enemy["radius"] = radius
	enemy["telegraph"] = 0.01
	enemy["hit_once"] = false
	_event("telegraph", "", {"type": kind, "pattern": pattern, "pos": enemy["pos"], "dir": dir, "radius": radius})

func _execute_enemy_attack(enemy: Dictionary) -> void:
	var kind: String = str(enemy["type"])
	var pattern: String = str(enemy["pattern"])
	var pos: Vector2 = enemy["pos"]
	var dir: Vector2 = enemy["attack_dir"]
	enemy["telegraph"] = 0.0
	match pattern:
		"lunge":
			enemy["state"] = "charge"
			enemy["timer"] = _charge_duration(enemy)
			enemy["hit_once"] = false
			_fx(pos, "spark", 0.22, {"radius": 18.0, "dir": dir})
		"slam":
			var rad: float = float(enemy["radius"])
			_fx(pos, "shockwave", 0.46, {"radius": rad, "enemy_type": kind})
			var pp: Vector2 = player["pos"]
			if pp.distance_to(pos) <= rad + PLAYER_RADIUS and _line_clear(pos, pp):
				_hurt_player(1, (pp - pos).normalized(), "shockwave")
			_recover_enemy(enemy, 0.78 if kind == "warden" else 0.75)
		"ring":
			var count: int = 6 if int(enemy["phase"]) == 2 else 8
			var base_angle: float = dir.angle() + 0.18
			for i in range(count):
				_fire_bolt(pos, Vector2.from_angle(base_angle + TAU * float(i) / float(count)), 114.0 + float(int(enemy["phase"]) - 1) * 13.0, 4.5, 2.8, kind)
			_fx(pos, "shockwave", 0.33, {"radius": 36.0, "enemy_type": kind})
			_recover_enemy(enemy, 0.99)
		_:
			if kind == "warden":
				var count: int = 3 if int(enemy["phase"]) <= 2 else 5
				for i in range(count):
					var angle: float = (float(i) - float(count - 1) / 2.0) * 0.25
					_fire_bolt(pos, dir.rotated(angle), 138.0 + float(int(enemy["phase"]) - 1) * 12.0, 4.5, 2.6, kind)
				_recover_enemy(enemy, 0.83)
			else:
				_fire_bolt(pos, dir, 126.0, 4.0, 2.5, kind)
				_recover_enemy(enemy, 1.05)
			_fx(pos, "spark", 0.25, {"radius": 19.0, "dir": dir})
	_event("enemy_attack", "", {"type": kind, "pattern": pattern, "pos": pos})

func _recover_enemy(enemy: Dictionary, delay: float) -> void:
	if _echo_active():
		delay = maxf(0.67 if str(enemy["type"]) == "warden" else 0.50, delay * 0.90)
	enemy["state"] = "recover"
	enemy["timer"] = delay
	enemy["telegraph"] = 0.0
	enemy["cooldown"] = delay + (0.32 if str(enemy["type"]) == "warden" else 0.50)
	enemy["velocity"] = Vector2.ZERO

func _move_enemy(enemy: Dictionary, delta: Vector2, dt: float) -> void:
	var pos: Vector2 = enemy["pos"]
	var target: Vector2 = _move_circle(pos, delta, float(enemy["body_radius"]))
	enemy["pos"] = target
	enemy["velocity"] = (target - pos) / maxf(dt, 0.000001)

func _enemy_separation(enemy: Dictionary) -> Vector2:
	var pos: Vector2 = enemy["pos"]
	var result: Vector2 = Vector2.ZERO
	for other in enemies:
		if other["id"] == enemy["id"] or int(other["hp"]) <= 0:
			continue
		var op: Vector2 = other["pos"]
		var away: Vector2 = pos - op
		var distance: float = away.length()
		var desired: float = float(enemy["body_radius"]) + float(other["body_radius"]) + 3.0
		if distance < desired and distance > 0.001:
			result += away.normalized() * (1.0 - distance / desired)
		elif distance <= 0.001:
			result += Vector2.RIGHT if int(enemy["id"]) % 2 == 0 else Vector2.LEFT
	return result.limit_length(1.0)

func _fire_bolt(pos: Vector2, dir: Vector2, speed: float, radius: float, lifespan: float, source: String) -> void:
	var norm: Vector2 = dir.normalized()
	var origin: Vector2 = pos + norm * 13.0
	if not _can_place(origin, radius):
		_fx(pos, "spark", 0.18, {"radius": 8.0})
		return
	projectiles.append({
		"pos": origin, "vel": norm * speed * _projectile_scale(), "dir": norm, "radius": radius,
		"life": lifespan, "max_life": lifespan, "kind": "projectile", "source": source,
	})

func _tick_projectiles(dt: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var bolt: Dictionary = projectiles[i]
		var from: Vector2 = bolt["pos"]
		var to: Vector2 = from + Vector2(bolt["vel"]) * dt
		bolt["life"] = float(bolt["life"]) - dt
		if float(bolt["life"]) <= 0.0 or not _can_place(to, float(bolt["radius"])):
			_fx(from, "spark", 0.16, {"radius": 6.0})
			projectiles.remove_at(i)
			continue
		bolt["pos"] = to
		var pp: Vector2 = player["pos"]
		if pp.distance_to(to) <= PLAYER_RADIUS + float(bolt["radius"]):
			_hurt_player(1, (pp - from).normalized(), "shadow bolt")
			_fx(to, "spark", 0.21, {"radius": 10.0})
			projectiles.remove_at(i)
			if status != "playing":
				break

func _can_place(pos: Vector2, radius: float) -> bool:
	if pos.x - radius < 0.0 or pos.y - radius < 0.0 or pos.x + radius >= WIDTH * TILE or pos.y + radius >= HEIGHT * TILE:
		return false
	var lo: Vector2i = pixel_cell(pos - Vector2(radius, radius))
	var hi: Vector2i = pixel_cell(pos + Vector2(radius, radius))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			if tile_at(Vector2i(x, y)) != "#":
				continue
			var nearest: Vector2 = Vector2(
				clampf(pos.x, float(x) * TILE, float(x + 1) * TILE),
				clampf(pos.y, float(y) * TILE, float(y + 1) * TILE)
			)
			if nearest.distance_squared_to(pos) < radius * radius:
				return false
	return true

func _move_circle(pos: Vector2, delta: Vector2, radius: float) -> Vector2:
	var target: Vector2 = pos
	# Axis separated sweep permits natural slides along walls and corner collision.
	# Use sub-sweeps for knockback or any high-speed caller.
	var parts: int = maxi(1, ceili(delta.length() / 5.0))
	var increment: Vector2 = delta / float(parts)
	for i in range(parts):
		var next_x: Vector2 = target + Vector2(increment.x, 0.0)
		if _can_place(next_x, radius):
			target = next_x
		var next_y: Vector2 = target + Vector2(0.0, increment.y)
		if _can_place(next_y, radius):
			target = next_y
	return target

func _find_safe_cell(initial: Vector2, radius: float) -> Vector2:
	var center: Vector2i = pixel_cell(initial)
	for ring in range(0, WIDTH + HEIGHT):
		for y in range(maxi(0, center.y - ring), mini(HEIGHT, center.y + ring + 1)):
			for x in range(maxi(0, center.x - ring), mini(WIDTH, center.x + ring + 1)):
				if maxi(absi(x - center.x), absi(y - center.y)) != ring:
					continue
				var pp: Vector2 = cell_center(Vector2i(x, y))
				if _can_place(pp, radius) and tile_at(Vector2i(x, y)) != "^":
					return pp
	return initial

func _line_clear(a: Vector2, b: Vector2) -> bool:
	var total: float = a.distance_to(b)
	var count: int = maxi(1, ceili(total / 6.0))
	for i in range(count + 1):
		if tile_at_pos(a.lerp(b, float(i) / float(count))) == "#":
			return false
	return true

func _update_path_field() -> void:
	var target: Vector2i = pixel_cell(player["pos"])
	if target == _path_target and not _path_field.is_empty():
		return
	_path_target = target
	_path_field.clear()
	if tile_at(target) == "#":
		return
	# A reverse BFS distance field serves all enemies, not one BFS per actor.
	var queue: Array[Vector2i] = [target]
	var cursor: int = 0
	_path_field[target] = 0
	while cursor < queue.size():
		var cell: Vector2i = queue[cursor]
		cursor += 1
		var distance: int = int(_path_field[cell]) + 1
		for dir in CARDINALS:
			var next: Vector2i = cell + dir
			if _path_field.has(next) or tile_at(next) == "#":
				continue
			_path_field[next] = distance
			queue.append(next)

func _chase_direction(pos: Vector2, goal: Vector2, radius: float) -> Vector2:
	var direct: Vector2 = (goal - pos).normalized()
	if _line_clear(pos, goal) and _can_place(pos + direct * 6.0, radius):
		return direct
	var cell: Vector2i = pixel_cell(pos)
	if not _path_field.has(cell):
		return direct
	var best: int = int(_path_field[cell])
	var waypoint: Vector2i = cell
	for d in CARDINALS:
		var next: Vector2i = cell + d
		var steps: int = int(_path_field.get(next, best + 1))
		if steps < best:
			best = steps
			waypoint = next
	if waypoint == cell:
		return direct
	# Center before turning through a narrow corridor; avoids clipping corners.
	var center: Vector2 = cell_center(cell)
	if pos.distance_to(center) > 4.0:
		var towards_center: Vector2 = (center - pos).normalized()
		var toward_next: Vector2 = (cell_center(waypoint) - pos).normalized()
		if not _can_place(pos + toward_next * 7.0, radius):
			return towards_center
	return (cell_center(waypoint) - pos).normalized()

func _fx(pos: Vector2, kind: String, lifetime: float, extra: Dictionary = {}) -> void:
	if effects.size() >= 180:
		effects.pop_front()
	var e: Dictionary = {"pos": pos, "kind": kind, "life": lifetime, "max_life": lifetime, "radius": 12.0, "dir": Vector2.ZERO}
	e.merge(extra, true)
	effects.append(e)

func _tick_fx(dt: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var e: Dictionary = effects[i]
		e["life"] = maxf(0.0, float(e["life"]) - dt)
		if float(e["life"]) <= 0.0:
			effects.remove_at(i)

func _event(kind: String, message: String, extra: Dictionary = {}) -> void:
	# Shell or tests may consume events each frame; bound this queue in case they don't.
	if event_log.size() >= 128:
		event_log.pop_front()
	var e: Dictionary = {"kind": kind, "text": message, "time": time}
	e.merge(extra, true)
	event_log.append(e)

func drain_events() -> Array:
	var events: Array = event_log.duplicate()
	event_log.clear()
	return events
