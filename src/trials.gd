class_name LanternTrials
extends RefCounted
## Independent postgame Echo Trial blueprints. No campaign state is shared.
## Same level contract as LanternLevels, with difficulty="echo" metadata.
## All coordinates are zero-based tile cells (32 x 20, 24 px/tile).
const MAP_WIDTH: int = 32
const MAP_HEIGHT: int = 20
const TILE_SIZE: int = 24

static func all_levels() -> Array[Dictionary]:
	var levels: Array[Dictionary] = [
		{
			"id": "trial-weave",
			"title": "The Bellmaker’s Weave",
			"subtitle": "ECHO I / Hands of the clock",
			"palette": "ruins",
			"intro": "You carry the old memory into the bellmaker’s workshop. Three echoes remain, each tied to a different guardian. Unpick the weave.",
			"outro": "Three bells answer in order. The forgotten hands can loosen their grip; the workshop rings clear.",
			"difficulty": "echo",
			"rows": [
				"################################",
				"#.~~......##............##...~~#",
				"#.~~..+++.##............##...~~#",
				"#.....+++.##...........+++...~~#",
				"#.....+++.##...........+++.....#",
				"#.........##.......##..+++.....#",
				"#.........##.###...##..........#",
				"#....####.##.###...##..........#",
				"#....####.....++...##..........#",
				"#...........+++++++..+++++++++.#",
				"#..++++++...+++++++..+++++++++.#",
				"#.............++........###+++.#",
				"#....###......++##.##...####...#",
				"#.........##....##.##..........#",
				"#.........##..+++..##..........#",
				"#.........##..+++............~~#",
				"#.........##..+++............~~#",
				"#.~~......##...........##....~~#",
				"#.~~......##...........##....~~#",
				"################################",
			],
			"spawn": Vector2i(3, 10),
			"exit": Vector2i(28, 10),
			"beacons": [Vector2i(7, 3), Vector2i(15, 15), Vector2i(24, 4)],
			"wards": [{"cell": Vector2i(7, 3), "guardians": [Vector2i(8, 5)]}, {"cell": Vector2i(15, 15), "guardians": [Vector2i(12, 15), Vector2i(18, 16)]}, {"cell": Vector2i(24, 4), "guardians": [Vector2i(23, 6)]}],
			"enemies": [{"type": "sentinel", "cell": Vector2i(8, 5)}, {"type": "lurker", "cell": Vector2i(12, 15)}, {"type": "wisp", "cell": Vector2i(18, 16)}, {"type": "sentinel", "cell": Vector2i(23, 6)}, {"type": "lurker", "cell": Vector2i(5, 14)}, {"type": "wisp", "cell": Vector2i(16, 5)}, {"type": "wisp", "cell": Vector2i(27, 14)}],
			"items": [{"kind": "shard", "cell": Vector2i(3, 3)}, {"kind": "shard", "cell": Vector2i(14, 3)}, {"kind": "shard", "cell": Vector2i(28, 3)}, {"kind": "shard", "cell": Vector2i(5, 17)}, {"kind": "shard", "cell": Vector2i(15, 17)}, {"kind": "shard", "cell": Vector2i(27, 17)}, {"kind": "heart", "cell": Vector2i(5, 9)}, {"kind": "heart", "cell": Vector2i(25, 14)}, {"kind": "spark", "cell": Vector2i(13, 9)}, {"kind": "spark", "cell": Vector2i(24, 8)}],
		},
		{
			"id": "trial-channels",
			"title": "The Sundered Channels",
			"subtitle": "ECHO II / Where the tides divide",
			"palette": "reef",
			"intro": "The flooded paths are broken into ribbons of stone. Three relay lights still work: two are held by marked foes, one waits freely.",
			"outro": "The relay lights thread a clear course through the broken water. The memory of the crossing returns.",
			"difficulty": "echo",
			"rows": [
				"################################",
				"#~~~~~~~~~##~~~~~~~~~~~~~~~+++~#",
				"#~...........~~~~~~###~~...+++~#",
				"#~....+++....^~~~~~###~~...+++~#",
				"#~....+++.^^.~^~~~~###~~.....###",
				"#~..^.+++.........~~~###~....###",
				"#~..^.............^^~###~....###",
				"#~................~~^###~....~~#",
				"#~###.....###~~...~~~##~^....~~#",
				"#~###.....###........##~~....~~#",
				"#~~~~.....~~^..+++...........~~#",
				"#~~~~.....~^~..+++...........~~#",
				"#~~~^.....~~~..+++....^......~~#",
				"#~~^~.....^##..........^.....^~#",
				"#~.........##~.....#.....+++..~#",
				"#~.........##~........^..+++..~#",
				"#~+++......~~^...........+++..~#",
				"#~+++......~~~.....^....#.....~#",
				"#~+++......~~~~~~~~~....#.....~#",
				"################################",
			],
			"spawn": Vector2i(3, 17),
			"exit": Vector2i(28, 2),
			"beacons": [Vector2i(7, 4), Vector2i(16, 11), Vector2i(26, 15)],
			"wards": [{"cell": Vector2i(7, 4), "guardians": [Vector2i(9, 5), Vector2i(5, 6)]}, {"cell": Vector2i(26, 15), "guardians": [Vector2i(24, 14)]}],
			"enemies": [{"type": "sentinel", "cell": Vector2i(9, 5)}, {"type": "wisp", "cell": Vector2i(5, 6)}, {"type": "sentinel", "cell": Vector2i(24, 14)}, {"type": "lurker", "cell": Vector2i(6, 13)}, {"type": "wisp", "cell": Vector2i(17, 6)}, {"type": "lurker", "cell": Vector2i(20, 11)}, {"type": "sentinel", "cell": Vector2i(26, 9)}, {"type": "wisp", "cell": Vector2i(18, 16)}],
			"items": [{"kind": "shard", "cell": Vector2i(3, 3)}, {"kind": "shard", "cell": Vector2i(12, 2)}, {"kind": "shard", "cell": Vector2i(3, 10)}, {"kind": "shard", "cell": Vector2i(12, 11)}, {"kind": "shard", "cell": Vector2i(20, 16)}, {"kind": "shard", "cell": Vector2i(29, 11)}, {"kind": "shard", "cell": Vector2i(27, 17)}, {"kind": "heart", "cell": Vector2i(8, 8)}, {"kind": "heart", "cell": Vector2i(23, 14)}, {"kind": "spark", "cell": Vector2i(16, 8)}, {"kind": "spark", "cell": Vector2i(27, 7)}],
		},
		{
			"id": "trial-warden",
			"title": "The Warden’s Echo",
			"subtitle": "ECHO III / The vigil remembered",
			"palette": "temple",
			"intro": "The final memory takes shape. Light three lamps, free two guarded flames, and meet the Warden’s echo in the memorial nave.",
			"outro": "The echo bows, and the last chain dissolves. No debt remains; you remembered the city, and it remembers you.",
			"difficulty": "echo",
			"rows": [
				"################################",
				"###...........+++............###",
				"###...........+++............###",
				"###..++++++++++++++++++++++..###",
				"#....+++....++++++++....+++....#",
				"#...++++..##++++++++##..++++...#",
				"#...++++..##++++++++##..++++...#",
				"#...++++....++++++++....++++...#",
				"#.~~.+++##..++++++++..##+++.~~.#",
				"#.~~.+++##..++++++++..##+++.~~.#",
				"#.~~.+++.....######.....+++.~~.#",
				"#....+++................+++....#",
				"#....+++..##........##..+++....#",
				"#....+++..##.++++++.##..+++....#",
				"#....~~+.....++++++.....+~~....#",
				"###..~~+.....++++++.....+~~..###",
				"###..++++++++++++++++++++++..###",
				"###..........................###",
				"###..........................###",
				"################################",
			],
			"spawn": Vector2i(15, 17),
			"exit": Vector2i(15, 2),
			"beacons": [Vector2i(5, 6), Vector2i(26, 6), Vector2i(15, 14)],
			"wards": [{"cell": Vector2i(5, 6), "guardians": [Vector2i(5, 8)]}, {"cell": Vector2i(26, 6), "guardians": [Vector2i(25, 8)]}],
			"enemies": [{"type": "warden", "cell": Vector2i(15, 7)}, {"type": "sentinel", "cell": Vector2i(5, 8)}, {"type": "wisp", "cell": Vector2i(25, 8)}, {"type": "lurker", "cell": Vector2i(8, 12)}, {"type": "wisp", "cell": Vector2i(24, 12)}, {"type": "sentinel", "cell": Vector2i(20, 4)}],
			"items": [{"kind": "shard", "cell": Vector2i(3, 3)}, {"kind": "shard", "cell": Vector2i(28, 3)}, {"kind": "shard", "cell": Vector2i(9, 5)}, {"kind": "shard", "cell": Vector2i(22, 5)}, {"kind": "shard", "cell": Vector2i(4, 17)}, {"kind": "shard", "cell": Vector2i(27, 17)}, {"kind": "heart", "cell": Vector2i(10, 16)}, {"kind": "heart", "cell": Vector2i(21, 16)}, {"kind": "spark", "cell": Vector2i(7, 9)}, {"kind": "spark", "cell": Vector2i(24, 9)}],
		},
	]
	# Nested typed arrays are freshly allocated each call.
	for level in levels:
		var rows: Array[String] = []
		rows.assign(level["rows"])
		level["rows"] = rows
		var beacons: Array[Vector2i] = []
		beacons.assign(level["beacons"])
		level["beacons"] = beacons
		var ward_list: Array[Dictionary] = []
		ward_list.assign(level["wards"])
		for ward in ward_list:
			var guardians: Array[Vector2i] = []
			guardians.assign(ward["guardians"])
			ward["guardians"] = guardians
		level["wards"] = ward_list
		var enemies: Array[Dictionary] = []
		enemies.assign(level["enemies"])
		level["enemies"] = enemies
		var items: Array[Dictionary] = []
		items.assign(level["items"])
		level["items"] = items
	return levels
