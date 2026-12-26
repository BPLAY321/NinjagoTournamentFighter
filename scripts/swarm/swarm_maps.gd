class_name SwarmMaps
extends RefCounted
## The five places an Abyssal Swarm run can happen in. Each map changes the sky, the stone,
## the number of pillars on the rim and the way the light falls, so a run looks different
## each time the player picks one. Kept as plain data so a new map is one more entry.

const MAPS: Array[Dictionary] = [
	{
		"id": &"court", "name": "The Abyssal Court",
		"note": "Broken flagstones on the far side of the Mirror. Wide, flat and honest.",
		"sky": Color(0.0706, 0.0471, 0.1490), "horizon": Color(0.2275, 0.1412, 0.4392), "brim": Color(0.6275, 0.4196, 1.0000),
		"floor": Color(0.1961, 0.1804, 0.2824), "glow": Color(0.6275, 0.4196, 1.0000), "stone": Color(0.6588, 0.6275, 1.0000),
		"hover": Color(0.7529, 0.3020, 1.0000), "motes": Color(0.7255, 0.5412, 1.0000),
		"fog": 24.0, "far": 62.0, "pillars": 30, "monoliths": 9, "splinters": 26, "sun": 1.25,
	},
	{
		"id": &"drowned", "name": "The Drowned Steps",
		"note": "A harbour stair that goes down further than the sea does.",
		"sky": Color(0.0314, 0.0863, 0.1176), "horizon": Color(0.1098, 0.2667, 0.3137), "brim": Color(0.4980, 0.8784, 0.8157),
		"floor": Color(0.1490, 0.2431, 0.2745), "glow": Color(0.4980, 0.8784, 0.8157), "stone": Color(0.6235, 0.8471, 0.8157),
		"hover": Color(0.3098, 0.7529, 0.7216), "motes": Color(0.6235, 0.9412, 0.8784),
		"fog": 30.0, "far": 70.0, "pillars": 24, "monoliths": 11, "splinters": 34, "sun": 0.95,
	},
	{
		"id": &"embershelf", "name": "The Ember Shelf",
		"note": "A ledge of cooling slag above a furnace that never went out.",
		"sky": Color(0.1020, 0.0392, 0.0314), "horizon": Color(0.3529, 0.1412, 0.0627), "brim": Color(1.0000, 0.6039, 0.2902),
		"floor": Color(0.2431, 0.1412, 0.0941), "glow": Color(1.0000, 0.6039, 0.2902), "stone": Color(0.9098, 0.6275, 0.4392),
		"hover": Color(1.0000, 0.4157, 0.1647), "motes": Color(1.0000, 0.7529, 0.4392),
		"fog": 18.0, "far": 48.0, "pillars": 26, "monoliths": 7, "splinters": 20, "sun": 1.45,
	},
	{
		"id": &"hollow", "name": "The Glass Hollow",
		"note": "A bowl of black glass that gives every footstep back twice.",
		"sky": Color(0.0392, 0.0549, 0.1098), "horizon": Color(0.1647, 0.2353, 0.4157), "brim": Color(0.6588, 0.8157, 1.0000),
		"floor": Color(0.1255, 0.1569, 0.2353), "glow": Color(0.6588, 0.8157, 1.0000), "stone": Color(0.7529, 0.8471, 0.9412),
		"hover": Color(0.4157, 0.6039, 1.0000), "motes": Color(0.7843, 0.8941, 1.0000),
		"fog": 22.0, "far": 58.0, "pillars": 34, "monoliths": 12, "splinters": 30, "sun": 1.1,
	},
	{
		"id": &"mothverge", "name": "The Moth Verge",
		"note": "The edge of the lamps where the moths are, and the moths are everywhere.",
		"sky": Color(0.1098, 0.0627, 0.0314), "horizon": Color(0.2902, 0.1725, 0.0784), "brim": Color(1.0000, 0.7843, 0.4706),
		"floor": Color(0.2275, 0.1725, 0.1098), "glow": Color(1.0000, 0.7843, 0.4706), "stone": Color(0.9098, 0.8000, 0.6039),
		"hover": Color(1.0000, 0.6902, 0.3137), "motes": Color(1.0000, 0.8784, 0.6275),
		"fog": 26.0, "far": 54.0, "pillars": 28, "monoliths": 8, "splinters": 24, "sun": 1.3,
	},
]


static func count() -> int:
	return MAPS.size()


## Wraps out-of-range numbers, so a run can pick a map at random without checking.
static func at(index: int) -> Dictionary:
	return MAPS[posmod(index, MAPS.size())]


static func by_id(id: StringName) -> int:
	for i in MAPS.size():
		if MAPS[i]["id"] == id:
			return i
	return 0


static func map_name(index: int) -> String:
	return at(index)["name"]


static func map_note(index: int) -> String:
	return at(index)["note"]
