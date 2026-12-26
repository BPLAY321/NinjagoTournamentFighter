class_name Factions
## The orders of the Shattered Grimoire and the slice of assets/fabrics/emblems.png each one wears.

const EMBLEMS: Dictionary = {
	"The Wickfolk": 0,
	"The Crimson Woods": 1,
	"The Clockwork Syndicate": 2,
	"The Frozen Court": 3,
	"The Glass Order": 4,
	"The Jade Gate": 5,
	"The Wandering Road": 6,
	"The Witch-Hunt": 7,
	"The Tower Wardens": 8,
	"The Tallow Gang": 9,
	"The Grafters": 10,
	"The Drowned Company": 11,
	"The Folded Court": 12,
	"The Glass Swarm": 13,
	"The Moth Choir": 14,
	"The Peat Barony": 15,
	"The Kite Regiment": 16,
	"The Slag Union": 17,
	"The Redaction Office": 18,
	"The Fungal Parliament": 19,
	"The Thunder Circus": 20,
	"The Unreflected": 21,
	"The Comet Fleet": 22,
	"The Wax Court": 23,
	"The Eclipse": 24,
}


static func emblem(faction: String) -> int:
	return EMBLEMS.get(faction, 6)
