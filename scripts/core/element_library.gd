class_name ElementLibrary
extends RefCounted
## Elemental flames: colours, names and the status each one leaves on a foe.

enum Element {
	FLAME, STORM, STONE, FROST, TIDE, GALE, THORN, INK, GLASS, BRASS, SPORE, ECHO, LUMEN, VOID,
}

enum Status { NONE, BURN, SLOW, CHAIN, STAGGER, DRAIN, PUSH, KINDLE }

const _INFO: Dictionary = {
	Element.FLAME: ["Flame", Color("ff7a2f"), Color("ffd36b"), Status.BURN],
	Element.STORM: ["Storm", Color("6fb7ff"), Color("f4f0ff"), Status.CHAIN],
	Element.STONE: ["Stone", Color("c08a57"), Color("ecd2a6"), Status.STAGGER],
	Element.FROST: ["Frost", Color("9be8ff"), Color("ffffff"), Status.SLOW],
	Element.TIDE: ["Tide", Color("23a6b8"), Color("a5f5e4"), Status.PUSH],
	Element.GALE: ["Gale", Color("a9e6c1"), Color("f5fff2"), Status.PUSH],
	Element.THORN: ["Thorn", Color("6fbf3a"), Color("e3f08a"), Status.DRAIN],
	Element.INK: ["Ink", Color("5a55c9"), Color("b7b3ff"), Status.SLOW],
	Element.GLASS: ["Glass", Color("ff9ec7"), Color("fff0d8"), Status.BURN],
	Element.BRASS: ["Brass", Color("e0a63a"), Color("fff0b0"), Status.STAGGER],
	Element.SPORE: ["Spore", Color("d06ad0"), Color("ffd0f4"), Status.DRAIN],
	Element.ECHO: ["Echo", Color("c7b8ff"), Color("fdf6ff"), Status.PUSH],
	Element.LUMEN: ["Lumen", Color("ffe07a"), Color("ffffff"), Status.KINDLE],
	Element.VOID: ["Void", Color("b0304f"), Color("ff8fa0"), Status.DRAIN],
}

const _STATUS_TEXT: Dictionary = {
	Status.BURN: "Finishers set foes burning",
	Status.SLOW: "Finishers slow foes down",
	Status.CHAIN: "Finishers arc to nearby foes",
	Status.STAGGER: "Finishers stun for longer",
	Status.DRAIN: "Finishers steal health",
	Status.PUSH: "Finishers throw foes further",
	Status.KINDLE: "Finishers fill the Flare faster",
}


static func title(element: int) -> String:
	return _INFO[element][0]


static func color(element: int) -> Color:
	return _INFO[element][1]


static func accent(element: int) -> Color:
	return _INFO[element][2]


static func status(element: int) -> int:
	return _INFO[element][3]


static func status_text(element: int) -> String:
	return _STATUS_TEXT.get(status(element), "")
