class_name LanternMemories
extends RefCounted
## Optional post-district journal vignettes. IDs match the story campaign.
## Unlock belongs to the profile, not the level model: finish a district after
## collecting at least one of its authored shards. No unlock is required to play.
## Fresh arrays and dictionaries avoid accidental mutation of another profile.

static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{
			"id": "silt-gate",
			"title": "The Brass Nameplate",
			"text": "The brass plate has room for two names. One was polished smooth by years of touch. Beside the other is a tiny, stubborn scratch of a sun.",
		},
		{
			"id": "glasswater",
			"title": "The Gardener’s Promise",
			"text": "When the glass roof trembled, the gardeners tied blue ribbons to seed jars. Not for the plants, a note says, but so a lost child could follow them.",
		},
		{
			"id": "stone-choir",
			"title": "Shoes Beneath the Bell",
			"text": "Two small shoes lie beneath a bell rope. The chime pattern is scratched on their soles: a drummer could feel it even when thunder drowned the sound.",
		},
		{
			"id": "tide-archive",
			"title": "A Ledger of Empty Rooms",
			"text": "The archive lists each room by the sound its door made. On the final page, the clerk left the closing bell unmarked, as if there were still time.",
		},
		{
			"id": "hollow-current",
			"title": "A Map of Breaths",
			"text": "The relay keeper marked distances in breaths instead of paces. Here, they wrote, rest for three. Here, listen for the lamp, and take one more.",
		},
		{
			"id": "last-lighthouse",
			"title": "The Smallest Bell",
			"text": "At dawn, the smallest bell sounds first. A second answers from the gate. All the city's lost names become warmth in the Keeper's palm, at last.",
		},
	]
	return result
