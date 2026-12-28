class_name LanternLevels
extends RefCounted
## Immutable campaign blueprint. all_levels() returns fresh dictionaries and
## arrays every call; the engine may safely instantiate its mutable stage state.
## Coordinates are zero-based tile positions, x right / y down. The engine
## maps a tile to world pixels by (Vector2(cell) + Vector2(0.5, 0.5)) * TILE_SIZE.
## # wall; . dry floor; ~ shallow water; ^ harmful coral; + inlaid dry floor.
## Ward entries identify the exact beacon cell and the spawn cells of its living
## guardians. No guardians shared between wards; the last gate already checks the boss.
const MAP_WIDTH: int = 32
const MAP_HEIGHT: int = 20
const TILE_SIZE: int = 24

static func all_levels() -> Array[Dictionary]:
	var levels: Array[Dictionary] = [
		{
			"id": "silt-gate",
			"title": "The Silt Gate",
			"subtitle": "I / The first ember",
			"palette": "cave",
			"intro": "Your lamp wakes beneath a drowned city. Two pilot flames wait in the silt gate. Give them light, Keeper, and find the way below.",
			"outro": "The brass gate sighs open. A whisper rides the current: “Follow the lamps. The city has not forgotten you.”",
			"rows": [
				"################################",
				"#.###......................#####",
				"#.###......................#####",
				"#.........+++............##....#",
				"#.........+++.####.......##....#",
				"#....~~~~.+++.#####............#",
				"#....~~~~.....#####............#",
				"#....~~.......#####............#",
				"#.............#####............#",
				"#.......++++++....+++++++..+++.#",
				"#.......++++++....+++++++..+++.#",
				"#.+++......................+++.#",
				"#.............####.............#",
				"#............#####..~~.........#",
				"#.....#......#####..~~~+++.....#",
				"#.....#......#####..~~~+++.....#",
				"#####.#......#####..~~~+++...###",
				"#####........................###",
				"#####........................###",
				"################################",
			],
			"spawn": Vector2i(3, 10),
			"exit": Vector2i(28, 10),
			"beacons": [Vector2i(11, 4), Vector2i(24, 15)],
			"wards": [],
			"enemies": [{"type": "lurker", "cell": Vector2i(11, 11)}, {"type": "lurker", "cell": Vector2i(24, 6)}, {"type": "wisp", "cell": Vector2i(21, 15)}],
			"items": [{"kind": "shard", "cell": Vector2i(5, 3)}, {"kind": "shard", "cell": Vector2i(9, 15)}, {"kind": "shard", "cell": Vector2i(20, 3)}, {"kind": "shard", "cell": Vector2i(27, 16)}, {"kind": "shard", "cell": Vector2i(19, 10)}, {"kind": "heart", "cell": Vector2i(25, 10)}, {"kind": "spark", "cell": Vector2i(12, 7)}],
		},
		{
			"id": "glasswater",
			"title": "Glasswater Garden",
			"subtitle": "II / Seeds of light",
			"palette": "reef",
			"intro": "Once a garden grew here under glass. Coral now carries its color. The old gardeners hid two lamps among the living reef.",
			"outro": "The garden blooms gold. Each spark rises like a tiny seed—someone once hoped the lights would find their way home.",
			"rows": [
				"################################",
				"#........###...~~~.............#",
				"#........###...~~~..###....+++.#",
				"#......+++.....~~~.####....+++.#",
				"#......+++.##..~~~.##......+++.#",
				"#......+++.##.+++++............#",
				"#.............+++++.......###..#",
				"#..####.......~~~~.............#",
				"#..####^......~~~~.............#",
				"#....##^.......~~~.^####.......#",
				"#....##..###...~~~..####^......#",
				"#.~~.##..###^..~~~....##...##..#",
				"#.~~.##.....^..~~~........^##..#",
				"#.~~..........++++++...+++^##..#",
				"#.............++++++...+++.....#",
				"#.+++..........~~~~....+++.....#",
				"#.+++..........~~~~............#",
				"#.+++.##^......~~~~.....###....#",
				"#.....##.......~~~......###....#",
				"################################",
			],
			"spawn": Vector2i(3, 16),
			"exit": Vector2i(28, 3),
			"beacons": [Vector2i(8, 4), Vector2i(24, 14)],
			"wards": [],
			"enemies": [{"type": "lurker", "cell": Vector2i(8, 11)}, {"type": "lurker", "cell": Vector2i(11, 16)}, {"type": "wisp", "cell": Vector2i(21, 6)}, {"type": "wisp", "cell": Vector2i(24, 12)}, {"type": "lurker", "cell": Vector2i(27, 8)}],
			"items": [{"kind": "shard", "cell": Vector2i(4, 4)}, {"kind": "shard", "cell": Vector2i(12, 8)}, {"kind": "shard", "cell": Vector2i(17, 2)}, {"kind": "shard", "cell": Vector2i(22, 17)}, {"kind": "shard", "cell": Vector2i(28, 16)}, {"kind": "heart", "cell": Vector2i(17, 14)}, {"kind": "heart", "cell": Vector2i(25, 5)}, {"kind": "spark", "cell": Vector2i(10, 13)}],
		},
		{
			"id": "stone-choir",
			"title": "The Choir of Stone",
			"subtitle": "III / Names in the dark",
			"palette": "ruins",
			"intro": "Names line these stones for those who rang the flood bells. Rekindle three lamps. The upper flame is warded; disperse its guardian first.",
			"outro": "The choir sounds again, without mouths or breath. Beneath the names, one inscription reads: “The Warden stayed when we fled.”",
			"rows": [
				"################################",
				"#....~~.##............##.~~....#",
				"#....~~.##....+++.....##.~~....#",
				"#.......##....+++.....##.......#",
				"#....+++##....+++.....##.......#",
				"#....+++##.....++.....##.......#",
				"#.##.+++##.^...++...^.##....##.#",
				"#.##.......###.++.###.......##.#",
				"#..........###.++.###..........#",
				"#..++++++++++++++++++++++++++..#",
				"#..++++++++++++++++++++++++++..#",
				"#..............++..............#",
				"#.......##.###.++.###.##.......#",
				"#.......##.###.++.###.##.......#",
				"#.##....##.^...++...^.##^...##.#",
				"#.##..........+++...........##.#",
				"#.............+++..............#",
				"#.............+++..............#",
				"#...~~~.##............##.~~~...#",
				"################################",
			],
			"spawn": Vector2i(3, 10),
			"exit": Vector2i(28, 10),
			"beacons": [Vector2i(6, 5), Vector2i(15, 3), Vector2i(15, 16)],
			"wards": [{"cell": Vector2i(15, 3), "guardians": [Vector2i(12, 5)]}],
			"enemies": [{"type": "lurker", "cell": Vector2i(6, 13)}, {"type": "sentinel", "cell": Vector2i(12, 5)}, {"type": "wisp", "cell": Vector2i(19, 4)}, {"type": "sentinel", "cell": Vector2i(21, 12)}, {"type": "lurker", "cell": Vector2i(10, 16)}, {"type": "wisp", "cell": Vector2i(27, 15)}],
			"items": [{"kind": "shard", "cell": Vector2i(3, 3)}, {"kind": "shard", "cell": Vector2i(26, 3)}, {"kind": "shard", "cell": Vector2i(15, 10)}, {"kind": "shard", "cell": Vector2i(5, 17)}, {"kind": "shard", "cell": Vector2i(28, 17)}, {"kind": "shard", "cell": Vector2i(21, 16)}, {"kind": "spark", "cell": Vector2i(10, 8)}, {"kind": "heart", "cell": Vector2i(17, 14)}, {"kind": "heart", "cell": Vector2i(26, 9)}],
		},
		{
			"id": "tide-archive",
			"title": "The Tide Archive",
			"subtitle": "IV / A debt of silence",
			"palette": "vault",
			"intro": "The ledgers survived. The Warden closed the tide gates, saving its people. Restore the archive circuit; two lamps answer to their guardians.",
			"outro": "You find the final entry: “When the lamps return, open my door. I cannot remember how to leave.”",
			"rows": [
				"################################",
				"#..............................#",
				"#.+++......~~.......##.........#",
				"#.+++......~~.......##..+++....#",
				"#.+++...................+++....#",
				"#....######^########....+++....#",
				"#....######.#......#...^####...#",
				"#.........~.#.++++.#.~~.####...#",
				"#.........~...++++.#.~~........#",
				"#.........~...++++...~~........#",
				"#....#####....++++...~~....^...#",
				"#....#####..#.++++.#...####....#",
				"#...........#......#^..####....#",
				"#..........^########...........#",
				"#....+++............~~~........#",
				"#....+++.......................#",
				"#....+++............####.......#",
				"#...#######.........##^#.......#",
				"#...#######....................#",
				"################################",
			],
			"spawn": Vector2i(28, 16),
			"exit": Vector2i(3, 3),
			"beacons": [Vector2i(6, 15), Vector2i(15, 9), Vector2i(25, 4)],
			"wards": [{"cell": Vector2i(15, 9), "guardians": [Vector2i(18, 10)]}, {"cell": Vector2i(25, 4), "guardians": [Vector2i(21, 4)]}],
			"enemies": [{"type": "sentinel", "cell": Vector2i(8, 4)}, {"type": "sentinel", "cell": Vector2i(21, 4)}, {"type": "lurker", "cell": Vector2i(23, 15)}, {"type": "lurker", "cell": Vector2i(11, 16)}, {"type": "wisp", "cell": Vector2i(17, 14)}, {"type": "wisp", "cell": Vector2i(16, 3)}, {"type": "sentinel", "cell": Vector2i(18, 10)}],
			"items": [{"kind": "shard", "cell": Vector2i(7, 2)}, {"kind": "shard", "cell": Vector2i(4, 9)}, {"kind": "shard", "cell": Vector2i(11, 12)}, {"kind": "shard", "cell": Vector2i(15, 17)}, {"kind": "shard", "cell": Vector2i(28, 4)}, {"kind": "shard", "cell": Vector2i(24, 10)}, {"kind": "shard", "cell": Vector2i(27, 2)}, {"kind": "heart", "cell": Vector2i(9, 13)}, {"kind": "heart", "cell": Vector2i(23, 8)}, {"kind": "spark", "cell": Vector2i(13, 9)}, {"kind": "spark", "cell": Vector2i(26, 13)}],
		},
		{
			"id": "hollow-current",
			"title": "Hollow Current",
			"subtitle": "V / The road to the last light",
			"palette": "abyss",
			"intro": "Beyond the archive, the dark is wide enough to hear your breath. Three relay lamps mark the way; scattered guardians still tether two.",
			"outro": "The lamps answer in turn. Across the hollow, the lighthouse opens a single bright eye. You are expected.",
			"rows": [
				"################################",
				"#~~~~~~~~~~~.......~~~~~~~~~~~~#",
				"#~.......##~.......##~........~#",
				"#~.......##~......^##~...+++..~#",
				"#~.......................+++..~#",
				"#~..................^....+++..~#",
				"#~...........................###",
				"#~##^^...^^~........~~~~~...~###",
				"#~###^...~~#........~~~^^.....~#",
				"#~.........#..................~#",
				"#~.........#..................~#",
				"#~.+++.....~........~#~~......~#",
				"#~.+++..............~#~~~~..^~~#",
				"#~.+++........................~#",
				"#~..........^....##~..........~#",
				"#~~~^^~~~~~^.+++.##..^.....+++~#",
				"#~~~~~##~~~..+++...........+++~#",
				"#~~~~~~~~~~..+++...........+++~#",
				"#~~~~~~~~~~...........~.......~#",
				"################################",
			],
			"spawn": Vector2i(15, 2),
			"exit": Vector2i(28, 16),
			"beacons": [Vector2i(4, 12), Vector2i(26, 4), Vector2i(14, 16)],
			"wards": [{"cell": Vector2i(4, 12), "guardians": [Vector2i(8, 11), Vector2i(10, 14)]}, {"cell": Vector2i(14, 16), "guardians": [Vector2i(18, 16)]}],
			"enemies": [{"type": "wisp", "cell": Vector2i(5, 5)}, {"type": "lurker", "cell": Vector2i(8, 11)}, {"type": "sentinel", "cell": Vector2i(10, 14)}, {"type": "wisp", "cell": Vector2i(21, 7)}, {"type": "lurker", "cell": Vector2i(25, 10)}, {"type": "sentinel", "cell": Vector2i(25, 14)}, {"type": "wisp", "cell": Vector2i(18, 16)}, {"type": "lurker", "cell": Vector2i(17, 7)}],
			"items": [{"kind": "shard", "cell": Vector2i(2, 3)}, {"kind": "shard", "cell": Vector2i(6, 17)}, {"kind": "shard", "cell": Vector2i(13, 4)}, {"kind": "shard", "cell": Vector2i(18, 11)}, {"kind": "shard", "cell": Vector2i(29, 2)}, {"kind": "shard", "cell": Vector2i(21, 16)}, {"kind": "shard", "cell": Vector2i(28, 10)}, {"kind": "heart", "cell": Vector2i(9, 5)}, {"kind": "heart", "cell": Vector2i(22, 12)}, {"kind": "spark", "cell": Vector2i(15, 13)}, {"kind": "spark", "cell": Vector2i(22, 3)}],
		},
		{
			"id": "last-lighthouse",
			"title": "The Last Lighthouse",
			"subtitle": "VI / An answer in light",
			"palette": "temple",
			"intro": "The Warden stands between the lost city and dawn. Its oath has become a chain. Light the three lamps, face it, and end the vigil.",
			"outro": "The Warden lowers its lamp. Beyond the opened gate, daylight touches every bell. The sea is free—and so are you. At last, the Keeper rests.",
			"rows": [
				"################################",
				"####..........+++...........####",
				"####..........+++...........####",
				"####.~.++++++++++++++++++.~.####",
				"#....~.++++++++++++++++++.~....#",
				"#....++++.##........##.++++....#",
				"#....++++.##++++++++##.++++....#",
				"#....++++...++++++++...++++....#",
				"#.##...++...++++++++...++...##.#",
				"#.##...++...++++++++...++...##.#",
				"#.##...++...++++++++...++...##.#",
				"#.##...++...++++++++...++...##.#",
				"#......++.##++++++++##.++......#",
				"#......++.##++++++++##.++......#",
				"#....~~++.....+++......++~~....#",
				"#....~~++++++++++++++++++~~....#",
				"###....++++++++++++++++++....###",
				"###..........................###",
				"###..........................###",
				"################################",
			],
			"spawn": Vector2i(15, 17),
			"exit": Vector2i(15, 2),
			"beacons": [Vector2i(6, 6), Vector2i(25, 6), Vector2i(15, 14)],
			"wards": [],
			"enemies": [{"type": "warden", "cell": Vector2i(15, 8)}, {"type": "wisp", "cell": Vector2i(5, 12)}, {"type": "sentinel", "cell": Vector2i(26, 12)}],
			"items": [{"kind": "shard", "cell": Vector2i(4, 3)}, {"kind": "shard", "cell": Vector2i(27, 3)}, {"kind": "shard", "cell": Vector2i(8, 10)}, {"kind": "shard", "cell": Vector2i(23, 10)}, {"kind": "shard", "cell": Vector2i(4, 16)}, {"kind": "shard", "cell": Vector2i(27, 16)}, {"kind": "heart", "cell": Vector2i(10, 16)}, {"kind": "heart", "cell": Vector2i(21, 16)}, {"kind": "spark", "cell": Vector2i(7, 8)}, {"kind": "spark", "cell": Vector2i(24, 8)}],
		},
	]
	# Supply the typed nested arrays promised by the level contract without
	# exposing mutable shared state between separate game/save sessions.
	for level in levels:
		var rows: Array[String] = []
		rows.assign(level["rows"])
		level["rows"] = rows
		var beacons: Array[Vector2i] = []
		beacons.assign(level["beacons"])
		level["beacons"] = beacons
		var wards: Array[Dictionary] = []
		wards.assign(level["wards"])
		for ward in wards:
			var guardians: Array[Vector2i] = []
			guardians.assign(ward["guardians"])
			ward["guardians"] = guardians
		level["wards"] = wards
		var enemies: Array[Dictionary] = []
		enemies.assign(level["enemies"])
		level["enemies"] = enemies
		var items: Array[Dictionary] = []
		items.assign(level["items"])
		level["items"] = items
	return levels
