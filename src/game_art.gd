extends Node2D
class_name GameArt
## Pixel renderer only. Does not alter collision, rules or save data.
## GameModel is injected by the main game. Draw positions are map-local world pixels.

const TILE: int = 24
const ART_ROOT: String = "res://assets/art/"
const MAP_SIZE: Vector2 = Vector2(768.0, 480.0)
const GOLD: Color = Color("#f0bd79")
const IVORY: Color = Color("#ffe7ad")
const SIGNAL: Color = Color("#ff9b7e")
const WARD: Color = Color("#d5abef")
const DARK: Color = Color("#122333")
const PALETTES: Dictionary = {
	"cave": [Color("#142d3b"), Color("#3f686f"), Color("#6aa39c"), Color("#9ed6c4"), Color("#c78e62")],
	"reef": [Color("#173b49"), Color("#46887f"), Color("#90c3ac"), Color("#b8f0ce"), Color("#eb9986")],
	"ruins": [Color("#1c2f3d"), Color("#637e81"), Color("#a3bdb6"), Color("#e3d4a3"), Color("#e0b578")],
	"vault": [Color("#251f3a"), Color("#6b637e"), Color("#aa9bb9"), Color("#e5c7ce"), Color("#d6a16d")],
	"abyss": [Color("#101c35"), Color("#4c6188"), Color("#8897c5"), Color("#b2ceec"), Color("#d992ad")],
	"temple": [Color("#1b3038"), Color("#6f927c"), Color("#b2c7a2"), Color("#d4e1b2"), Color("#edb964")]
}
var model = null
var reduced_motion: bool = false
var touch_active: bool = false
var _clock: float = 0.0
var _cache_key: String = ""
var _terrain: ImageTexture = null
var _textures: Dictionary = {}
var _water_cells: Array[Vector2i] = []
var _sigil_cells: Array[Vector2i] = []
var _palette: Array = PALETTES["cave"]
var _last_pos: Vector2 = Vector2(-10000, -10000)
var _walk_anim: float = 0.0
var _walking_visual: bool = false
var _walk_still_time: float = 1.0
var _last_level: int = -1
# Renderer-only windup predictions; never cache a moving charge or mutate model.
var _windup_previews: Dictionary = {}
var _preview_model_id: int = -1
var _preview_level_key: String = ""
var _preview_level_time: float = -1.0

func set_touch_active(shown: bool) -> void:
	if touch_active==shown:
		return
	touch_active=shown
	queue_redraw()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for direction: String in ["front","back","side"]:
		for suffix: Variant in [0,1,2,3,"idle","cast","dash"]:
			_tex("hero_"+direction+"_"+str(suffix))
	for name: String in ["lurker_0", "lurker_1", "wisp_0", "wisp_1", "sentinel_0", "sentinel_1", "warden_0", "warden_1", "beacon_off", "beacon_on", "item_shard", "item_heart", "item_spark", "exit_locked", "exit_open"]:
		_tex(name)
	set_process(true)

func _tex(key: String) -> Texture2D:
	if not _textures.has(key):
		var path := ART_ROOT + key + ".png"
		# Prefer the exact original PNG when source files are accessible. This also
		# supports direct headless source runs before the editor imports textures.
		# Exported builds omit raw source PNGs by default and use ResourceLoader.
		var image: Image = Image.new()
		if FileAccess.file_exists(path) and image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			_textures[key] = ImageTexture.create_from_image(image)
		elif ResourceLoader.exists(path):
			_textures[key] = load(path)
		else:
			_textures[key] = null
	return _textures[key] as Texture2D

func _process(delta: float) -> void:
	_clock += minf(delta, 0.1)
	if model != null and model.level is Dictionary and model.level.has("rows"):
		_update_terrain()
		if model.player is Dictionary and model.player.has("pos"):
			var pos: Vector2 = model.player["pos"]
			var travel: float = _last_pos.distance_to(pos)
			# Distance-based gait follows actual committed displacement, so
			# blocked movement neither walks in place nor foot-skates in water.
			var dash_active: bool=float(model.player.get("dash",0.0))>0.0
			if travel>0.07 and travel<120.0 and not dash_active:
				_walking_visual=true
				_walk_still_time=0.0
				_walk_anim=fposmod(_walk_anim+travel/12.0,4.0)
			elif travel>=120.0 or dash_active:
				_reset_gait()
			else:
				# On high-refresh displays, one render frame may arrive between
				# committed physics frames. Hold the last pose briefly only when
				# the simulation confirms moving; stop on blocked/paused state.
				_walk_still_time+=minf(delta,0.1)
				if not bool(model.player.get("moving",false)) or _walk_still_time>0.075:
					_reset_gait()
			_last_pos=pos
		else:
			_reset_gait()
	else:
		_reset_gait()

	queue_redraw()

func _reset_gait() -> void:
	_walking_visual=false
	_walk_anim=0.0
	_walk_still_time=1.0

func _cell(rows: Array, x: int, y: int) -> String:
	if y < 0 or y >= rows.size():
		return "#"
	var row: String = String(rows[y])
	if x < 0 or x >= row.length():
		return "#"
	return row.substr(x, 1)

func _update_terrain() -> void:
	var rows: Array = model.level.get("rows", [])
	if rows.is_empty():
		return
	var zone_id: String = String(model.level.get("id", "cave"))
	var biome: String = String(model.level.get("palette", "cave"))
	if not PALETTES.has(biome):
		biome = "cave"
	# Validity depends on actual rows as well as stage ID; reload/edit tests won't stale-cache art.
	var key: String = zone_id + biome + str(rows.hash()) + str(hash(model.level.get("beacons", [])))
	if key == _cache_key:
		return
	var atlas: Texture2D = _tex("tiles_" + biome)
	if atlas == null:
		return
	_cache_key = key
	_reset_gait()
	_last_pos=Vector2(-10000,-10000)
	_palette = PALETTES[biome]
	var sheet: Image = atlas.get_image()
	sheet.convert(Image.FORMAT_RGBA8)
	var bitmap: Image = Image.create(384, 240, false, Image.FORMAT_RGBA8)
	bitmap.fill(Color("#253b47"))
	_water_cells.clear()
	_sigil_cells.clear()
	for y: int in range(20):
		for x: int in range(32):
			var code: String = _cell(rows, x, y)
			var variant: int = posmod(x * 19211 + y * 36497 + x * y * 101 + zone_id.hash(), 8)
			var kind: int = 0
			match code:
				"#": kind = 1
				"~": kind = 2
				"^": kind = 3
				"+": kind = 4
			var point := Vector2i(x * 12, y * 12)
			bitmap.blit_rect(sheet, Rect2i(variant * 12, kind * 12, 12, 12), point)
			if code == "~":
				_water_cells.append(Vector2i(x, y))
				# Bright submerged shoreline lip distinguishes shallow water at a glance.
				if _cell(rows, x, y - 1) != "~":
					bitmap.fill_rect(Rect2i(point, Vector2i(12, 1)), _palette[2].lerp(_palette[0], 0.30))
				if _cell(rows, x, y + 1) != "~":
					bitmap.fill_rect(Rect2i(point + Vector2i(0, 11), Vector2i(12, 1)), _palette[1].lerp(_palette[0], 0.20))
			elif code == "+":
				_sigil_cells.append(Vector2i(x, y))
				# Walkable inlaid path is bordered as a single linked architectural shape.
				# Repeated tiles no longer compete with the large beacon reliefs.
				var trim: Color = _palette[2].lerp(_palette[0], 0.38)
				var stud: Color = _palette[4].lerp(_palette[1], 0.3)
				if _cell(rows,x,y-1) != "+":
					bitmap.fill_rect(Rect2i(point,Vector2i(12,1)),trim)
					if variant % 3 == 0: bitmap.set_pixel(point.x+5,point.y,stud)
				if _cell(rows,x,y+1) != "+":
					bitmap.fill_rect(Rect2i(point+Vector2i(0,11),Vector2i(12,1)),trim)
					if variant % 3 == 0: bitmap.set_pixel(point.x+5,point.y+11,stud)
				if _cell(rows,x-1,y) != "+":
					bitmap.fill_rect(Rect2i(point,Vector2i(1,12)),trim)
				if _cell(rows,x+1,y) != "+":
					bitmap.fill_rect(Rect2i(point+Vector2i(11,0),Vector2i(1,12)),trim)
			elif code == "#":
				_edge_wall(bitmap, rows, x, y, point, biome, variant)
			else:
				# An inward one-pixel (2 world px) ambient occlusion band under stone edges.
				if y > 0 and _cell(rows, x, y - 1) == "#":
					# A wall casts two tapered bands onto the walkable floor. Use a
					# dark overlay rather than overwriting the authored tile texture.
					for n: int in range(12):
						var c0: Color = bitmap.get_pixel(point.x+n,point.y)
						var c1: Color = bitmap.get_pixel(point.x+n,point.y+1)
						bitmap.set_pixel(point.x+n,point.y,c0.lerp(_palette[0],0.46))
						bitmap.set_pixel(point.x+n,point.y+1,c1.lerp(_palette[0],0.21))
				if x > 0 and _cell(rows, x - 1, y) == "#":
					for n: int in range(12):
						var c0: Color = bitmap.get_pixel(point.x,point.y+n)
						bitmap.set_pixel(point.x,point.y+n,c0.lerp(_palette[0],0.32))
	# Each biome has its own carved beacon platform motif (fossil, coral, bell,
	# gear, tide-swirl, compass). It is painted into dry ground only, so a
	# landmark never visually changes an adjacent wall, water or spike tile.
	var stamp_texture: Texture2D = _tex("landmark_"+biome)
	if stamp_texture != null:
		var stamp: Image = stamp_texture.get_image()
		stamp.convert(Image.FORMAT_RGBA8)
		for beacon: Dictionary in model.beacons:
			var origin: Vector2i = Vector2i(_pos(beacon)*0.5) - Vector2i(stamp.get_width()/2, stamp.get_height()/2)
			_stamp_floor(bitmap, rows, stamp, origin)
	# One native alpha-blend gives the whole district restrained broad light
	# variation, avoiding per-frame shaders or washed-out enemy silhouettes.
	var ambient_tex: Texture2D = _tex("ambient_"+biome)
	if ambient_tex != null:
		var ambient_image: Image = ambient_tex.get_image()
		if ambient_image != null and not ambient_image.is_empty():
			ambient_image.convert(Image.FORMAT_RGBA8)
			bitmap.blend_rect(ambient_image,Rect2i(0,0,384,240),Vector2i.ZERO)
	_terrain = ImageTexture.create_from_image(bitmap)

func _stamp_floor(bitmap: Image, rows: Array, stamp: Image, origin: Vector2i) -> void:
	for sy: int in range(stamp.get_height()):
		for sx: int in range(stamp.get_width()):
			var q: Vector2i = origin + Vector2i(sx,sy)
			if q.x<0 or q.x>=bitmap.get_width() or q.y<0 or q.y>=bitmap.get_height():
				continue
			if _cell(rows,q.x/12,q.y/12) not in [".","+"]:
				continue
			var c: Color = stamp.get_pixel(sx,sy)
			if c.a<0.02:
				continue
			var alpha: float = c.a
			var background: Color = bitmap.get_pixel(q.x,q.y)
			c.a=1.0
			bitmap.set_pixel(q.x,q.y,background.lerp(c,alpha))

func _edge_wall(bitmap: Image, rows: Array, x: int, y: int, p: Vector2i, biome: String, variant: int) -> void:
	var dark: Color = _palette[0]
	var mid: Color = _palette[1]
	var edge: Color = _palette[2]
	var accent: Color = _palette[4]
	# Stone outer-face geometry. Exposed walls have distinct top ledges and shadowed feet.
	if _cell(rows, x, y + 1) != "#":
		bitmap.fill_rect(Rect2i(p + Vector2i(0, 8), Vector2i(12, 4)), dark)
		bitmap.fill_rect(Rect2i(p + Vector2i(0, 7), Vector2i(12, 1)), edge.lerp(mid, 0.38))
		bitmap.fill_rect(Rect2i(p + Vector2i(1, 8), Vector2i(10, 1)), mid)
		bitmap.fill_rect(Rect2i(p + Vector2i(1, 9), Vector2i(10, 1)), dark.lerp(mid,0.38))
		bitmap.set_pixel(p.x + posmod(variant*3,9)+1,p.y+9,dark)
		bitmap.fill_rect(Rect2i(p + Vector2i(0, 11), Vector2i(12, 1)), dark.darkened(0.23))
	if _cell(rows, x, y - 1) != "#":
		bitmap.fill_rect(Rect2i(p, Vector2i(12, 1)), edge)
		bitmap.fill_rect(Rect2i(p + Vector2i(0, 1), Vector2i(12, 1)), mid)
	if _cell(rows, x - 1, y) != "#":
		bitmap.fill_rect(Rect2i(p, Vector2i(1, 12)), edge.lerp(mid, 0.32))
	if _cell(rows, x + 1, y) != "#":
		bitmap.fill_rect(Rect2i(p + Vector2i(11, 0), Vector2i(1, 12)), mid)
	# Biome-specific engraved shapes are rendered only in stone, never potential routes.
	if variant in [1, 5] and x > 0 and x < 31 and y > 0 and y < 19:
		match biome:
			"reef":
				bitmap.fill_rect(Rect2i(p + Vector2i(4, 3), Vector2i(1, 4)), accent)
				bitmap.fill_rect(Rect2i(p + Vector2i(5, 5), Vector2i(2, 1)), accent)
				bitmap.set_pixel(p.x + 7, p.y + 4, accent.lightened(0.2))
			"ruins", "temple":
				bitmap.fill_rect(Rect2i(p + Vector2i(4, 3), Vector2i(4, 1)), edge)
				bitmap.fill_rect(Rect2i(p + Vector2i(5, 4), Vector2i(2, 3)), accent.lerp(mid, 0.4))
				bitmap.set_pixel(p.x + 6, p.y + 7, edge)
			"vault":
				bitmap.fill_rect(Rect2i(p + Vector2i(4, 3), Vector2i(5, 4)), dark)
				for n: int in range(3):
					bitmap.set_pixel(p.x + 4 + n * 2, p.y + 4, edge)
					bitmap.set_pixel(p.x + 4 + n * 2, p.y + 5, accent.lerp(mid, 0.3))
			"abyss":
				bitmap.set_pixel(p.x + 6, p.y + 2, edge)
				bitmap.set_pixel(p.x + 5, p.y + 3, edge)
				bitmap.set_pixel(p.x + 5, p.y + 4, accent)
				bitmap.set_pixel(p.x + 4, p.y + 5, accent.lerp(mid, 0.5))
			_:
				bitmap.fill_rect(Rect2i(p + Vector2i(5, 3), Vector2i(2, 1)), edge)
				bitmap.set_pixel(p.x + 5, p.y + 4, mid)

func _draw() -> void:
	# Frame and inset border make the viewport feel like an illuminated atlas plate.
	draw_rect(Rect2(Vector2(-8, -8), MAP_SIZE + Vector2(16, 16)), Color("#102332"))
	draw_rect(Rect2(Vector2(-5, -5), MAP_SIZE + Vector2(10, 10)), _palette[1], false, 1.0)
	draw_rect(Rect2(Vector2(-2, -2), MAP_SIZE + Vector2(4, 4)), Color("#081926"), false, 1.0)
	if _terrain != null:
		draw_texture_rect(_terrain, Rect2(Vector2.ZERO, MAP_SIZE), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color("#203946"))
	_draw_corner_mark(Vector2(-6, -6), Vector2.ONE)
	_draw_corner_mark(Vector2(MAP_SIZE.x + 6, -6), Vector2(-1, 1))
	_draw_corner_mark(Vector2(-6, MAP_SIZE.y + 6), Vector2(1, -1))
	_draw_corner_mark(MAP_SIZE + Vector2(6, 6), -Vector2.ONE)
	if model == null or not model.level is Dictionary or not model.level.has("rows"):
		return
	_draw_ambient()
	_draw_portal()
	_draw_beacons()
	_draw_items()
	_draw_telegraphs()
	_draw_player_light()
	var actors: Array[Dictionary] = []
	for enemy: Dictionary in model.enemies:
		actors.append({"y": _pos(enemy).y, "enemy": enemy})
	if model.player is Dictionary and model.player.has("pos"):
		actors.append({"y": _pos(model.player).y, "player": true})
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["y"]) < float(b["y"]))
	for actor: Dictionary in actors:
		if actor.has("player"):
			_draw_player()
		else:
			_draw_enemy(actor["enemy"])
	_draw_projectiles()
	_draw_effects()
	_draw_prompt()

func _draw_corner_mark(p: Vector2, outward: Vector2) -> void:
	draw_line(p, p + Vector2(outward.x * 13, 0), GOLD, 2.0)
	draw_line(p, p + Vector2(0, outward.y * 13), GOLD, 2.0)
	draw_rect(Rect2(p - Vector2.ONE, Vector2(3, 3)), IVORY)

func _draw_ambient() -> void:
	var t: float = 0.0 if reduced_motion else _clock
	# Limit to a staggered field of caustics; all terrain is cached.
	for n: int in range(0, _water_cells.size(), 5):
		var c: Vector2 = Vector2(_water_cells[n]) * TILE
		var phase: float = fposmod(t * 0.70 + n * 0.223, 1.0)
		var p: Vector2 = c + Vector2(4 + floor(phase * 9), 7 + posmod(n, 12))
		var col: Color = _palette[3]
		col.a = (0.09 + sin(phase * PI) * 0.19) if not reduced_motion else 0.12
		draw_rect(Rect2(p.floor(), Vector2(6, 1)), col)
		draw_rect(Rect2((p + Vector2(2, -1)).floor(), Vector2(2, 1)), col)
	# Motif floor lights are sparse to keep interactive beacons distinct.
	for n: int in range(0, _sigil_cells.size(), 9):
		var c: Vector2 = (Vector2(_sigil_cells[n]) + Vector2(0.5,0.5)) * TILE
		var col: Color = _palette[3]
		col.a = 0.12 + 0.12 * sin(t * 1.4 + n)
		draw_rect(Rect2(c - Vector2.ONE, Vector2(2, 2)), col)

func _pos(data: Dictionary) -> Vector2:
	var value = data.get("pos", Vector2.ZERO)
	return Vector2(value)

func _shadow(pos: Vector2, width: float, height: float = 5.0) -> void:
	draw_rect(Rect2((pos + Vector2(-width * 0.38, -height * 0.5)).floor(), Vector2(width * 0.76, height)), Color(0.03, 0.08, 0.12, 0.36))
	draw_rect(Rect2((pos + Vector2(-width * 0.5, -height * 0.26)).floor(), Vector2(width, height * 0.52)), Color(0.03, 0.08, 0.12, 0.44))

func _sprite(key: String, pos: Vector2, scale_px: float = 2.0, flip: bool = false, tint: Color = Color.WHITE, floor_offset: float = 5.0) -> void:
	var tex: Texture2D = _tex(key)
	if tex == null:
		draw_rect(Rect2(pos - Vector2(6, 6), Vector2(12, 12)), tint)
		return
	var size: Vector2 = tex.get_size() * scale_px
	var origin: Vector2 = Vector2(-size.x * 0.5, -size.y + floor_offset).floor()
	draw_set_transform(pos.floor(), 0.0, Vector2(-1, 1) if flip else Vector2.ONE)
	draw_texture_rect(tex, Rect2(origin, size), false, tint)
	draw_set_transform(Vector2.ZERO)

func _glow(pos: Vector2, radius: float, color: Color, intensity: float) -> void:
	# Four tiny alpha layers, intentionally conservative for text/gameplay contrast.
	for n: int in range(4, 0, -1):
		var c: Color = color
		c.a = intensity * 0.20
		draw_circle(pos, radius * float(n) / 4.0, c)

func _draw_portal() -> void:
	var p: Vector2 = model.exit_pos
	var open: bool = bool(model.exit_unlocked())
	_shadow(p + Vector2(0, 6), 39, 8)
	if open:
		_glow(p - Vector2(0, 9), 25, Color("#92e5bc"), 0.27)
		var ring: Color = Color("#a2e2c1")
		ring.a = 0.68
		draw_arc(p, 20 + (sin(_clock * 2.3) * 2 if not reduced_motion else 0), 0, TAU, 24, ring, 1.4)
	_sprite("exit_" + ("open" if open else "locked"), p, 2.0, false, Color.WHITE, 9.0)
	if open:
		for j: int in range(4):
			var angle: float = float(j) * PI * 0.5 + (0 if reduced_motion else _clock * 0.5)
			var q: Vector2 = (p + Vector2.from_angle(angle) * 23).floor()
			draw_rect(Rect2(q - Vector2.ONE, Vector2(2, 2)), IVORY)

func _draw_beacons() -> void:
	for beacon: Dictionary in model.beacons:
		var p: Vector2 = _pos(beacon)
		var lit: bool = bool(beacon.get("lit", false))
		_shadow(p + Vector2(0, 8), 30, 7)
		var guarded: bool = bool(beacon.get("guarded", false))
		var col: Color = GOLD if lit else (WARD if guarded else _palette[3])
		if lit:
			_glow(p + Vector2(0, -14), 31, GOLD, 0.25)
		else:
			# Dormant target ring and four raised corners remain visible on all palette backgrounds.
			var ring_c: Color = col
			ring_c.a = 0.75
			draw_arc(p, 19.0, 0, TAU, 24, ring_c, 1.25)
		for j: int in range(4):
			var angle: float = float(j) * PI * 0.5
			var q: Vector2 = (p + Vector2.from_angle(angle) * 17).floor()
			draw_rect(Rect2(q - Vector2.ONE, Vector2(3, 3)), col)
		_sprite("beacon_" + ("on" if lit else "off"), p, 2.0, false, Color.WHITE, 8)
		if guarded and not lit:
			_draw_ward_seal(p, int(beacon.get("guards_remaining", 1)))
		if lit:
			# Flame embers, no random flicker and no strobing.
			if not reduced_motion:
				for j: int in range(3):
					var phase: float = fposmod(_clock * (0.47 + j * 0.08) + j * .31, 1.0)
					var q: Vector2 = p + Vector2(sin(phase * PI + j) * (4 + j * 2), -25 - phase * 18)
					var c: Color = IVORY
					c.a = sin(phase * PI) * 0.7
					draw_rect(Rect2(q.floor(), Vector2(2, 2)), c)

func _draw_ward_seal(p: Vector2, count: int) -> void:
	# A segmented violet seal, visibly locked with a guard count, distinct from red danger fields.
	var spin: float = 0.0 if reduced_motion else _clock * 0.68
	_glow(p - Vector2(0, 9), 21, WARD, 0.10)
	for j: int in range(4):
		var a: float = spin + j * PI * 0.5
		draw_arc(p, 22.0, a + 0.12, a + PI * 0.5 - 0.12, 8, WARD, 1.8)
		var q: Vector2 = (p + Vector2.from_angle(a) * 22).floor()
		draw_rect(Rect2(q - Vector2(2,2),Vector2(4,4)), Color("#78618f"))
		draw_rect(Rect2(q - Vector2.ONE,Vector2(2,2)), WARD)
	# Pixel lock and remaining guardian count, anchored above the lamp.
	var q: Vector2 = (p + Vector2(-10,-49)).floor()
	draw_rect(Rect2(q,Vector2(21,13)), Color("#251e3c"))
	draw_rect(Rect2(q,Vector2(21,13)), WARD, false,1)
	draw_rect(Rect2(q+Vector2(3,5),Vector2(7,6)), WARD)
	draw_rect(Rect2(q+Vector2(4,2),Vector2(5,5)), WARD,false,1)
	draw_rect(Rect2(q+Vector2(6,7),Vector2(1,2)), Color("#251e3c"))
	var font: Font = ThemeDB.fallback_font
	draw_string(font,q+Vector2(12,10),str(maxi(1,count)),HORIZONTAL_ALIGNMENT_LEFT,-1,10, WARD)

func _draw_items() -> void:
	for item: Dictionary in model.items:
		var p: Vector2 = _pos(item)
		var kind: String = String(item.get("kind", "shard"))
		var col: Color = GOLD if kind == "shard" else (Color("#ff9d95") if kind == "heart" else Color("#8cdccd"))
		var bob: float = 0.0 if reduced_motion else sin(_clock * 2.8 + p.x * 0.05) * 2.0
		_shadow(p + Vector2(0, 4), 13, 5)
		_glow(p, 13, col, 0.22)
		_sprite("item_" + kind, p + Vector2(0, bob), 1.5, false, Color.WHITE, 7)
		if not reduced_motion:
			var a: float = fposmod(_clock * 0.5 + p.y * 0.021, 1.0)
			if a < 0.4:
				draw_rect(Rect2((p + Vector2(7, -8 + bob)).floor(), Vector2(2, 2)), col)

func _player_pose(data: Dictionary) -> Dictionary:
	# Pure visual selector, independent of collision and gameplay updates.
	# All authored images share the 18x20 sprite grid and same ground anchor.
	var dash: bool=float(data.get("dash",0.0))>0.0
	var attack: bool=float(data.get("attack",0.0))>0.0
	var facing: Vector2=Vector2(data.get("dash_dir",data.get("facing",Vector2.DOWN))) if dash else Vector2(data.get("facing",Vector2.DOWN))
	if facing.length_squared()<0.01:
		facing=Vector2.DOWN
	var direction: String="front" if facing.y>=0.0 else "back"
	if absf(facing.x)>absf(facing.y):
		direction="side"
	var flip: bool=direction=="side" and facing.x<0
	var state_name: String="idle"
	var cycle: int=0
	# Dash is committed movement; its pose supersedes a previous cast timer.
	if dash:
		state_name="dash"
	elif attack:
		state_name="cast"
	elif _walking_visual and not reduced_motion:
		state_name="walk"
		cycle=posmod(floori(_walk_anim),4)
	# Reduced motion freezes normal movement on a readable planted pose.
	# Active functional cast/dash poses remain static, useful state indicators.
	var suffix: String=str(cycle) if state_name=="walk" else state_name
	# Align the small lantern pool to the original hand/pack location. Art
	# grid origin is x=-18px, y=-32px (2x native + common 8px floor offset).
	var lx: float=13.0 if direction=="side" else 11.0
	var ly: float=-5.0
	if direction=="back" and state_name in ["idle","walk"]:
		lx=-1.0
		ly=-8.0
	elif state_name=="cast":
		ly=-15.0 if direction=="side" else (-19.0 if direction=="back" else -17.0)
		if direction=="back": lx=13.0
	elif state_name=="dash":
		ly=-11.0 if direction=="side" else (-15.0 if direction=="back" else -9.0)
		if direction=="back": lx=13.0
	elif state_name=="walk":
		ly += [0.0,2.0,0.0,-2.0][cycle]
		if cycle==3: lx-=2.0
	if flip: lx=-lx
	return {"key":"hero_"+direction+"_"+suffix,"state":state_name,"cycle":cycle,"facing":facing,"flip":flip,"lantern_offset":Vector2(lx,ly)}

func _draw_player_light() -> void:
	if not model.player is Dictionary or not model.player.has("pos"):
		return
	var p: Vector2 = _pos(model.player)
	var energy: float = clampf(float(model.player.get("energy",100.0))/100.0,0.0,1.0)
	var pose: Dictionary=_player_pose(model.player)
	_glow(p, 29.0 + 15.0*energy, GOLD, 0.11+0.05*energy)
	_glow(p + Vector2(pose["lantern_offset"]), 12.0+3.0*energy, IVORY, 0.10+0.04*energy)

func _draw_player() -> void:
	if not model.player is Dictionary:
		return
	var data: Dictionary = model.player
	var p: Vector2 = _pos(data)
	var pose: Dictionary=_player_pose(data)
	var facing: Vector2=Vector2(pose["facing"])
	var key: String=String(pose["key"])
	var flip: bool=bool(pose["flip"])
	var dash: bool=String(pose["state"])=="dash"
	var tint: Color = Color.WHITE
	if float(data.get("invulnerable", 0.0)) > 0.0:
		tint = Color(1.0, 0.77, 0.72, 0.85) if reduced_motion or int(_clock * 12.0) % 2 == 0 else Color(0.90, 1.0, 1.0, 0.82)
	if dash and not reduced_motion:
		for n: int in range(3, 0, -1):
			_sprite(key, p - facing * 8.0 * n, 2.0, flip, Color(0.55, 0.94, 1.0, 0.10 + 0.045 * (4-n)), 8)
	_shadow(p + Vector2(0, 5), 27, 6)
	# Ground marker and sprite origin never bob: only limbs/hood/cape move
	# within the authored image. Keep visual contact at the collision centre.
	draw_arc(p + Vector2(0, 5), 9.5, 0.15, PI - 0.15, 10, Color("#afded0"), 1.2)
	_sprite(key, p, 2.0, flip, tint, 8)
	if float(data.get("attack",0.0))>0.0:
		draw_arc(p, 16.0, facing.angle() - 0.67, facing.angle() + 0.67, 9, IVORY, 2.0)

func _clip_ray(p: Vector2, direction: Vector2, reach: float) -> float:
	var rows: Array = model.level.get("rows", [])
	var last: float = 0.0
	for n: int in range(4, int(reach) + 4, 4):
		var q: Vector2 = p + direction * n
		if _cell(rows, floori(q.x / TILE), floori(q.y / TILE)) == "#":
			break
		last = n
	return minf(last, reach)

func _draw_aim_ray(p: Vector2, direction: Vector2, reach: float, width: float, col: Color) -> void:
	var length: float = _clip_ray(p, direction, reach)
	if length < 3.0:
		return
	var a: Vector2 = direction.orthogonal() * width
	var b: Vector2 = direction * length
	var fill: Color = Color(col.r, col.g, col.b, 0.09)
	draw_colored_polygon(PackedVector2Array([p - a, p + a, p + b + a * 0.68, p + b - a * 0.68]), fill)
	draw_line(p - a, p + b - a * 0.68, Color(col.r,col.g,col.b,0.69), 1.25)
	draw_line(p + a, p + b + a * 0.68, Color(col.r,col.g,col.b,0.69), 1.25)
	for n: int in range(9, int(length), 15):
		var q: Vector2 = p + direction * n
		draw_line(q - a * 0.62, q + a * 0.62, Color(col.r,col.g,col.b,0.28), 1.0)
	var tip: Vector2 = p + b
	draw_line(tip-direction*7+a*0.45,tip,IVORY,1.4)
	draw_line(tip-direction*7-a*0.45,tip,IVORY,1.4)

func _sync_lunge_cache_context() -> void:
	# Include actual current map identity as well as the terrain cache key,
	# so a freshly loaded/replaced model cannot reuse an old enemy prediction.
	if model == null:
		_windup_previews.clear()
		_preview_model_id=-1
		_preview_level_key=""
		_preview_level_time=-1.0
		return
	var model_id: int = model.get_instance_id()
	var rows: Array = model.level.get("rows",[])
	var level_key: String = _cache_key + ":" + str(model.level_index) + ":" + str(model.level.get("id","")) + ":" + str(rows.hash())
	var level_time: float = float(model.level_time)
	if model_id != _preview_model_id or level_key != _preview_level_key or level_time+0.000001<_preview_level_time:
		_windup_previews.clear()
		_preview_model_id=model_id
		_preview_level_key=level_key
	_preview_level_time=level_time

func _prune_lunge_cache() -> void:
	_sync_lunge_cache_context()
	if model == null or _windup_previews.is_empty():
		return
	var active: Dictionary={}
	for data: Dictionary in model.enemies:
		if String(data.get("state",""))=="windup" and String(data.get("pattern",""))=="lunge" and float(data.get("hp",0))>0:
			active[data.get("id",-1)]=true
	for enemy_id: Variant in _windup_previews.keys():
		if not active.has(enemy_id):
			_windup_previews.erase(enemy_id)

func _lunge_geometry(data: Dictionary) -> Dictionary:
	# Model's exact prediction inputs are captured without rounding. While
	# winding up, position, committed direction and full charge duration stay
	# static; countdown/timer does not enter the simulation helper in that state.
	# An actual moving charge always predicts fresh remaining duration/position.
	_sync_lunge_cache_context()
	var enemy_id: Variant=data.get("id",-1)
	var state: String=String(data.get("state",""))
	var pattern: String=String(data.get("pattern",""))
	if state!="windup" or pattern!="lunge" or float(data.get("hp",0))<=0 or enemy_id==-1 or not model.has_method("_charge_speed") or not model.has_method("_charge_duration") or not model.has_method("_echo_active"):
		_windup_previews.erase(enemy_id)
		return model.lunge_preview(data)
	var signature: Array = [
		_preview_model_id,_preview_level_key,enemy_id,state,pattern,
		data.get("type",""),data.get("pos",Vector2.ZERO),
		data.get("attack_dir",Vector2.ZERO),data.get("phase",1),
		data.get("body_radius",0.0),data.get("hp",0),
		bool(model.assist),bool(model.echo_trial),bool(model._echo_active()),
		float(model._charge_speed(data)),float(model._charge_duration(data))
	]
	if _windup_previews.has(enemy_id):
		var previous: Dictionary=_windup_previews[enemy_id]
		if previous["signature"]==signature:
			return previous["geometry"]
	var geometry: Dictionary=model.lunge_preview(data)
	_windup_previews[enemy_id]={"signature":signature,"geometry":geometry}
	return geometry

func _draw_conservative_warning(info: Dictionary, col: Color) -> void:
	# Variable physics substeps can produce a different wall-slide path than
	# the primary deterministic preview. The model supplies a guaranteed
	# superset only near blocking corners. Show this as a gentle hatched area
	# on traversable terrain, clearly secondary to the direction capsule.
	if not bool(info.get("conservative",false)):
		return
	var bounds: Rect2 = info.get("fallback_bounds",Rect2())
	bounds = bounds.intersection(Rect2(Vector2.ZERO,MAP_SIZE))
	if not bounds.has_area():
		return
	var rows: Array = model.level.get("rows",[])
	var lo: Vector2i = Vector2i(floori(bounds.position.x/TILE),floori(bounds.position.y/TILE))
	var hi: Vector2i = Vector2i(floori((bounds.end.x-0.01)/TILE),floori((bounds.end.y-0.01)/TILE))
	var fill: Color = Color(col.r,col.g,col.b,0.055)
	var hatch: Color = Color(col.r,col.g,col.b,0.22)
	var outline: Color = Color(col.r,col.g,col.b,0.49)
	for y: int in range(lo.y,hi.y+1):
		for x: int in range(lo.x,hi.x+1):
			if _cell(rows,x,y)=="#":
				continue
			var tile_bounds: Rect2=Rect2(Vector2(x*TILE,y*TILE),Vector2(TILE,TILE)).intersection(bounds)
			if not tile_bounds.has_area():
				continue
			draw_rect(tile_bounds,fill)
			if tile_bounds.size.x>5 and tile_bounds.size.y>5:
				draw_line(tile_bounds.position+Vector2(2,tile_bounds.size.y-2),tile_bounds.position+Vector2(tile_bounds.size.x-2,2),hatch,1.2)
	# Dashed angular range boundary is deliberately distinct from rounded charge path.
	var tl: Vector2=bounds.position
	var tr: Vector2=Vector2(bounds.end.x,bounds.position.y)
	var bl: Vector2=Vector2(bounds.position.x,bounds.end.y)
	var br: Vector2=bounds.end
	draw_dashed_line(tl,tr,outline,1.2,6.0)
	draw_dashed_line(tr,br,outline,1.2,6.0)
	draw_dashed_line(br,bl,outline,1.2,6.0)
	draw_dashed_line(bl,tl,outline,1.2,6.0)

func _draw_lunge_capsule(data: Dictionary, col: Color) -> bool:
	# The simulation owns charge movement/collision and contact radius. Art
	# renders its exact predicted path and the conservative contact footprint.
	if not model.has_method("lunge_preview"):
		return false
	var info: Dictionary = _lunge_geometry(data)
	_draw_conservative_warning(info,col)
	var source: PackedVector2Array = info.get("points",PackedVector2Array())
	if source.size()<1:
		return false
	var radius: float = maxf(2.0,float(info.get("radius",12.0))+maxf(0,float(info.get("padding",0.0))))
	var points: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in source:
		if not points.is_empty() and p.distance_to(points[points.size()-1])<=0.25:
			continue
		if points.size()>=2:
			var a: Vector2=points[-1]-points[-2]
			var b: Vector2=p-points[-1]
			if absf(a.normalized().cross(b.normalized()))<0.001 and a.dot(b)>0:
				points[points.size()-1]=p
				continue
		points.append(p)
	if points.is_empty():
		return false
	var fill: Color = Color(col.r,col.g,col.b,0.075)
	var boundary: Color = Color(col.r,col.g,col.b,0.72)
	if points.size()==1:
		draw_circle(points[0],radius,fill)
		draw_arc(points[0],radius,0,TAU,32,boundary,1.4)
		return true
	# A single wide polyline avoids stacking overlapping filled rectangles.
	draw_polyline(points,fill,radius*2.0,false)
	var first_dir: Vector2 = (points[1]-points[0]).normalized()
	var last_dir: Vector2 = (points[-1]-points[-2]).normalized()
	draw_circle(points[0],radius,fill)
	draw_circle(points[-1],radius,fill)
	var left: PackedVector2Array=PackedVector2Array()
	var right: PackedVector2Array=PackedVector2Array()
	for i: int in range(points.size()):
		var prev: Vector2 = points[maxi(0,i-1)]
		var next: Vector2 = points[mini(points.size()-1,i+1)]
		var normal: Vector2 = (next-prev).normalized().orthogonal()*radius
		left.append(points[i]+normal)
		right.append(points[i]-normal)
	draw_polyline(left,boundary,1.35,false)
	draw_polyline(right,boundary,1.35,false)
	draw_arc(points[0],radius,first_dir.angle()+PI*0.5,first_dir.angle()+PI*1.5,20,boundary,1.35)
	draw_arc(points[-1],radius,last_dir.angle()-PI*0.5,last_dir.angle()+PI*0.5,20,boundary,1.35)
	for i: int in range(1,points.size()):
		var a: Vector2 = points[i-1]
		var b: Vector2 = points[i]
		var delta: Vector2=b-a
		var sideways: Vector2=delta.normalized().orthogonal()*radius*0.65
		for offset: int in range(10,int(delta.length()),16):
			var q: Vector2=a+delta.normalized()*offset
			draw_line(q-sideways,q+sideways,Color(col.r,col.g,col.b,0.22),1)
	draw_line(points[-1]-last_dir*6+last_dir.orthogonal()*5,points[-1],IVORY,1.5)
	draw_line(points[-1]-last_dir*6-last_dir.orthogonal()*5,points[-1],IVORY,1.5)
	return true

func _draw_telegraphs() -> void:
	_prune_lunge_cache()
	for data: Dictionary in model.enemies:
		if float(data.get("hp", 1)) <= 0.0:
			continue
		var state: String = String(data.get("state", "idle"))
		if state not in ["windup", "charge", "telegraph", "attack"]:
			continue
		var p: Vector2 = _pos(data)
		var direction: Vector2 = Vector2(data.get("attack_dir", Vector2.DOWN)).normalized()
		if direction.length_squared() < 0.01:
			direction = Vector2.DOWN
		var progress: float = clampf(float(data.get("telegraph", 0.5)), 0.0, 1.0)
		var kind: String = String(data.get("type", "lurker"))
		var pattern: String = String(data.get("pattern", "lunge"))
		var body: float = float(data.get("body_radius", 9.0))
		var radius: float = maxf(12.0, float(data.get("radius", 9.0)))
		var phase: int = int(data.get("phase", 1))
		var col: Color = SIGNAL
		match pattern:
			"slam":
				# Engine damage radius (rather than a direction arrow). Clear outward timing ring.
				var rr: float = radius + 7.5
				draw_circle(p, rr, Color(col.r,col.g,col.b,0.11))
				draw_arc(p, rr, 0, TAU, 40, Color(col.r,col.g,col.b,0.88), 1.6)
				draw_arc(p, rr * (0.3+progress*.7), 0, TAU, 32, IVORY, 1.5)
				for n: int in range(12):
					var a: Vector2 = Vector2.from_angle(float(n)*TAU/12.0)
					draw_line(p+a*(rr-7),p+a*rr,col,1.5)
			"ring":
				# Wind-up rays indicate each actual radial projectile's safe gaps.
				var count: int = 6 if phase <= 2 else 8
				var a: float = direction.angle() + .18
				for j: int in range(count):
					_draw_aim_ray(p, Vector2.from_angle(a+TAU*float(j)/count), 65.0, 3.5, col)
			"volley":
				var count: int = (3 if phase <= 2 else 5) if kind == "warden" else 1
				for j: int in range(count):
					var a: float = (float(j)-float(count-1)*0.5)*0.25
					_draw_aim_ray(p, direction.rotated(a), 125.0, 4.5, col)
			_:
				if not _draw_lunge_capsule(data,col):
					var reach: float = 85.0+float(phase-1)*7.0 if kind == "warden" else 46.0
					if state == "charge":
						reach = maxf(6.0,reach*clampf(float(data.get("timer",0.22))/ (0.35 if kind=="warden" else 0.22),0.0,1.0))
					_draw_aim_ray(p, direction, reach, body+5.0, col)
		# Countdown arc centred on enemy's collision footprint, visible with reduced motion.
		draw_arc(p, body+4.0, -PI*0.5, -PI*.5+TAU*maxf(0.08,progress), 28, IVORY, 1.8)

func _draw_enemy(data: Dictionary) -> void:
	if float(data.get("hp", 1.0)) <= 0.0:
		return
	var p: Vector2 = _pos(data)
	var kind: String = String(data.get("type", "lurker"))
	if kind not in ["lurker", "wisp", "sentinel", "warden"]:
		kind = "lurker"
	var frame: int = 0 if reduced_motion else int(_clock * (3.0 if kind == "warden" else 4.8) + p.x * .12) % 2
	var state: String = String(data.get("state", "idle"))
	var rad: float = float(data.get("body_radius", 9.0))
	var size_factor: float = 2.0
	var offset: float = 6.0
	var bob: float = 0.0
	var tint: Color = Color.WHITE
	if kind == "warden":
		size_factor = 2.0
		offset = 13.0
	elif kind == "wisp":
		bob = 0.0 if reduced_motion else -3.0 + sin(_clock * 3.4 + p.x) * 2.0
	if state in ["windup", "charge"]:
		tint = Color("#ffd0a0")
	elif state == "stunned":
		tint = Color("#b9e3e6")
	elif float(data.get("hurt", 0.0)) > 0:
		tint = Color("#ffae9b")
	_shadow(p + Vector2(0, 5), maxf(rad * 2.0, 20.0), 7.0 if kind != "warden" else 10.0)
	if kind == "wisp":
		_glow(p - Vector2(0, 10), 17, Color("#99c8e4"), 0.16)
	if kind == "warden":
		var phase: int = int(data.get("phase",1))
		var phase_color: Color = GOLD if phase==1 else (WARD if phase==2 else Color("#ffc486"))
		_glow(p - Vector2(0, 18), 30+4*phase, phase_color, 0.10+0.025*phase)
		# Warden phase glyphs frame the exact body footprint, not its overhanging shell.
		for j: int in range(clampi(phase,1,3)):
			var a: float = PI*.25+PI*.5*float(j)
			var q: Vector2 = (p+Vector2.from_angle(a)*(rad+7)).floor()
			draw_rect(Rect2(q-Vector2(2,2),Vector2(4,4)),Color("#263347"))
			draw_rect(Rect2(q-Vector2.ONE,Vector2(2,2)),phase_color)
	if state=="charge" and not reduced_motion:
		var back: Vector2 = Vector2(data.get("attack_dir",Vector2.DOWN)).normalized()
		_sprite(kind + "_" + str(frame), p-back*11.0, size_factor, false,Color(1.0,0.58,0.53,0.21),offset)
	_sprite(kind + "_" + str(frame), p + Vector2(0, bob), size_factor, false, tint, offset)
	if state in ["recover","stunned"]:
		# Two small opportunity ticks signal the readable post-attack cooldown.
		var opening_col: Color = Color("#b2e1d9") if state=="stunned" else Color("#c4caab")
		for n: int in [-1,1]:
			var q: Vector2 = (p+Vector2(n*(rad+3),5)).floor()
			draw_line(q+Vector2(-2,0),q+Vector2(2,0),opening_col,1.4)
	if bool(data.get("guarding", false)):
		var tex: Texture2D = _tex(kind + "_" + str(frame))
		var h: float = tex.get_height()*size_factor if tex != null else 24.0
		var q: Vector2 = (p + Vector2(0, -h + offset - 5 + bob)).floor()
		# Distinct violet diamond, with white center. Avoiding a second HP label.
		draw_colored_polygon(PackedVector2Array([q+Vector2(0,-8),q+Vector2(6,-2),q+Vector2(0,4),q+Vector2(-6,-2)]),Color("#302443"))
		draw_colored_polygon(PackedVector2Array([q+Vector2(0,-6),q+Vector2(4,-2),q+Vector2(0,2),q+Vector2(-4,-2)]),WARD)
		draw_rect(Rect2(q+Vector2(-1,-3),Vector2(2,2)),Color("#fff0f9"))
	if kind == "warden" or float(data.get("hp", 0)) < float(data.get("max_hp", 1)):
		var tex: Texture2D = _tex(kind + "_" + str(frame))
		var height: float = tex.get_height() * size_factor if tex != null else 24.0
		var q: Vector2 = p + Vector2(0, -height + offset - (14 if bool(data.get("guarding",false)) else 5) + bob)
		var width: float = maxf(16.0, rad * 2.0)
		var hp: float = clampf(float(data.get("hp", 1.0)) / maxf(1.0,float(data.get("max_hp", 1.0))), 0.0, 1.0)
		draw_rect(Rect2(q - Vector2(width * 0.5, 2), Vector2(width, 4)), DARK)
		draw_rect(Rect2(q - Vector2((width-2) * 0.5, 1), Vector2((width-2) * hp, 2)), Color("#e38c84") if kind != "warden" else GOLD)

func _draw_projectiles() -> void:
	for data: Dictionary in model.projectiles:
		var p: Vector2 = _pos(data)
		var vel: Vector2 = Vector2(data.get("vel", Vector2.ZERO))
		var rad: float = float(data.get("radius", 4.0))
		var dir: Vector2 = vel.normalized()
		var col: Color = Color("#ef9c9a")
		_glow(p, rad * 2.5, col, 0.18)
		if not reduced_motion:
			draw_line(p - dir * 11.0, p, Color("#f4b2a1"), 2.0)
		draw_rect(Rect2((p - Vector2.ONE * rad).floor(), Vector2.ONE * (rad * 2.0)), DARK)
		draw_rect(Rect2((p - Vector2.ONE * (rad - 1.0)).floor(), Vector2.ONE * maxf(2.0,(rad-1.0)*2)), col)
		draw_rect(Rect2((p - Vector2.ONE).floor(), Vector2(2,2)), IVORY)

func _draw_effects() -> void:
	for data: Dictionary in model.effects:
		var p: Vector2 = _pos(data)
		var life: float = float(data.get("life", 0.0))
		var max_life: float = maxf(0.001, float(data.get("max_life", 0.35)))
		var f: float = clampf(life / max_life, 0, 1)
		var progress: float = 1.0 - f
		var kind: String = String(data.get("kind", "spark"))
		var r: float = float(data.get("radius", 28.0))
		var col: Color = GOLD
		match kind:
			"pulse":
				col = IVORY
				col.a = maxf(0.06, f * .9)
				var rr: float = maxf(5.0,r * (0.36 + progress * 0.64))
				draw_arc(p, rr, 0, TAU, 36, col, 2.0)
				draw_arc(p, rr * 0.79, 0, TAU, 30, Color(0.52, 0.83, 0.83, f * 0.45), 1.0)
			"shockwave", "ward":
				col = SIGNAL if kind == "shockwave" else WARD
				col.a = f * 0.83
				draw_arc(p, maxf(6.0, r * (0.25 + progress * .75)), 0, TAU, 32, col, 2.0)
			"hurt":
				col = SIGNAL
			"beacon", "pickup":
				col = IVORY
				draw_arc(p, 6.0 + progress * r, 0, TAU, 20, Color(col.r,col.g,col.b,f*0.55),1.5)
			"dash":
				col = Color("#9ddcd6")
				draw_arc(p, 8 + progress * 10, 0, TAU, 14, Color(col.r,col.g,col.b,f*0.48),1.0)
			"death":
				col = Color("#da9cbb")
			"hit":
				col = IVORY
			_:
				col = GOLD
		if not reduced_motion:
			var count: int = 10 if kind in ["pulse", "beacon", "death", "shockwave"] else 4
			for n: int in range(count):
				var ang: float = float(n) * TAU / float(count) + p.x * 0.029
				var q: Vector2 = (p + Vector2.from_angle(ang) * (5.0 + progress * minf(42.0,r))).floor()
				var c: Color = col
				c.a = f * 0.86
				draw_rect(Rect2(q - Vector2.ONE, Vector2(2,2)), c)
		elif kind in ["hit", "hurt", "pickup", "death"]:
			col.a = 0.85 * f
			draw_rect(Rect2(p.floor() - Vector2(3,3), Vector2(6,6)), col, false, 1.4)

func _draw_prompt() -> void:
	if not model.player is Dictionary or not model.player.has("pos"):
		return
	var target: Vector2 = Vector2.ZERO
	var label: String = ""
	var blocked: bool = false
	if model.has_method("interaction_target"):
		var info: Dictionary = model.interaction_target()
		if not info.is_empty():
			target = Vector2(info.get("pos",Vector2.ZERO))
			label = String(info.get("label",""))
			blocked = bool(info.get("blocked",false))
	else:
		# Compatible with older art fixtures; production model owns target choice.
		var p: Vector2 = _pos(model.player)
		var closest: float = 32.0
		for b: Dictionary in model.beacons:
			var dist: float = p.distance_to(_pos(b))
			if not bool(b.get("lit", false)) and dist < closest:
				closest = dist
				target = _pos(b)
				blocked = bool(b.get("guarded",false))
				label = "CLEAR GUARDS" if blocked else "KINDLE"
		if p.distance_to(model.exit_pos) < closest:
			target = model.exit_pos
			blocked = not model.exit_unlocked()
			label = "SEALED" if blocked else "ENTER"
	if label.is_empty():
		return
	if touch_active and not blocked and label in ["KINDLE","ENTER"]:
		label="TAP INTERACT"
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var q: Vector2 = Vector2(clampf(target.x - size.x * 0.5, 4, MAP_SIZE.x-size.x-4), clampf(target.y + 23, 12, MAP_SIZE.y-12)).floor()
	var bg: Rect2 = Rect2(q + Vector2(-4,-10), size + Vector2(8,1))
	draw_rect(bg, Color(0.045,0.095,0.14,0.94))
	if blocked:
		draw_rect(bg, WARD if label=="CLEAR GUARDS" else Color("#a39784"),false,1.0)
	draw_string(font,q,label,HORIZONTAL_ALIGNMENT_LEFT,-1,10, WARD if label=="CLEAR GUARDS" else IVORY)
