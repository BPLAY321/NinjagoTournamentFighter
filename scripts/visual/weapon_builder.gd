class_name WeaponBuilder
extends RefCounted
## Builds each weapon out of primitives. Weapons lie along -Z with the grip at the origin.

const WOOD := Color("6b4226")
const STEEL := Color("d5dbe4")


static func build(hand: Node3D, weapon: int, trim: Color, glow: Color) -> void:
	var wood := MeshKit.lacquer(WOOD)
	var steel := MeshKit.lacquer(STEEL, 0.85, 0.22)
	var brass := MeshKit.lacquer(trim, 0.6, 0.28)
	var lit := MeshKit.paper(glow.lightened(0.25), glow, 1.8)
	match weapon:
		CharacterData.Weapon.BLADE, CharacterData.Weapon.TWIN:
			var length := 1.1 if weapon == CharacterData.Weapon.BLADE else 0.72
			_rod(hand, wood, 0.05, 0.3, 0.0)
			MeshKit.add(hand, MeshKit.prism(0.13, 0.13, 0.05, 6), brass, Vector3(0, 0, -0.17), Vector3(90, 0, 0))
			MeshKit.add(hand, MeshKit.box(Vector3(0.05, 0.13, length)), steel, Vector3(0, 0, -0.2 - length * 0.5))
			MeshKit.add(hand, MeshKit.box(Vector3(0.056, 0.035, length * 0.9)), lit, Vector3(0, -0.05, -0.2 - length * 0.45))
			MeshKit.add(hand, MeshKit.prism(0.0, 0.065, 0.2, 4), steel, Vector3(0, 0, -0.29 - length), Vector3(-90, 0, 0), Vector3(0.55, 1, 1.4))
		CharacterData.Weapon.STAFF:
			_rod(hand, wood, 0.045, 1.9, -0.35)
			MeshKit.add(hand, MeshKit.prism(0.1, 0.16, 0.12, 6), brass, Vector3(0, 0, -1.26), Vector3(-90, 0, 0))
			MeshKit.add(hand, MeshKit.prism(0.12, 0.17, 0.3, 6), lit, Vector3(0, 0, -1.46), Vector3(-90, 0, 0))
			MeshKit.add(hand, MeshKit.prism(0.03, 0.15, 0.1, 6), brass, Vector3(0, 0, -1.66), Vector3(-90, 0, 0))
		CharacterData.Weapon.HAMMER:
			_rod(hand, wood, 0.055, 1.25, -0.35)
			MeshKit.add(hand, MeshKit.prism(0.24, 0.24, 0.6, 8), brass, Vector3(0, 0, -0.95))
			for side: float in [-0.31, 0.31]:
				MeshKit.add(hand, MeshKit.prism(0.2, 0.2, 0.05, 8), lit, Vector3(0, side, -0.95))
		CharacterData.Weapon.SPEAR:
			_rod(hand, wood, 0.04, 2.1, -0.4)
			MeshKit.add(hand, MeshKit.prism(0.09, 0.06, 0.14, 6), brass, Vector3(0, 0, -1.48), Vector3(-90, 0, 0))
			MeshKit.add(hand, MeshKit.prism(0.0, 0.13, 0.5, 4), steel, Vector3(0, 0, -1.78), Vector3(-90, 0, 0), Vector3(1, 1, 0.45))
			MeshKit.add(hand, MeshKit.box(Vector3(0.03, 0.3, 0.22)), lit, Vector3(0, -0.17, -1.35))
		CharacterData.Weapon.FAN:
			for i in 7:
				var blade := MeshKit.pivot(hand, "Rib%d" % i)
				blade.rotation_degrees = Vector3(0, -54 + i * 18, 0)
				MeshKit.add(blade, MeshKit.box(Vector3(0.2, 0.02, 0.66)), lit if i % 2 == 0 else brass, Vector3(0, 0.004 * i, -0.45))
				MeshKit.add(blade, MeshKit.box(Vector3(0.03, 0.035, 0.8)), wood, Vector3(0, 0.004 * i, -0.42))
		CharacterData.Weapon.FLAIL:
			_rod(hand, wood, 0.05, 0.75, -0.2)
			for i in 4:
				MeshKit.add(hand, MeshKit.ring(0.06, 0.022, 8), steel, Vector3(0, 0, -0.63 - i * 0.1), Vector3(0, 0, 90 * (i % 2)))
			MeshKit.add(hand, MeshKit.prism(0.18, 0.18, 0.34, 6), lit, Vector3(0, 0, -1.2))
			for cap: float in [-0.2, 0.2]:
				MeshKit.add(hand, MeshKit.prism(0.13, 0.13, 0.07, 6), brass, Vector3(0, cap, -1.2))
		CharacterData.Weapon.SCYTHE:
			_rod(hand, wood, 0.045, 1.9, -0.45)
			MeshKit.add(hand, MeshKit.prism(0.1, 0.1, 0.16, 6), brass, Vector3(0, 0, -1.4), Vector3(90, 0, 0))
			for i in 4:
				var angle := i * 20.0
				MeshKit.add(
					hand, MeshKit.box(Vector3(0.32, 0.035, 0.2 - i * 0.04)), steel if i < 3 else lit,
					Vector3(0.2 + i * 0.24, 0, -1.42 + i * i * 0.045), Vector3(0, -angle, 0)
				)
		CharacterData.Weapon.GAUNTLETS:
			MeshKit.add(hand, MeshKit.prism(0.24, 0.2, 0.34, 6), brass, Vector3(0, 0, 0.02), Vector3(-90, 0, 0))
			MeshKit.add(hand, MeshKit.box(Vector3(0.3, 0.22, 0.14)), lit, Vector3(0, 0, -0.22))


static func is_paired(weapon: int) -> bool:
	return weapon == CharacterData.Weapon.TWIN or weapon == CharacterData.Weapon.GAUNTLETS or weapon == CharacterData.Weapon.FAN


static func _rod(hand: Node3D, material: Material, radius: float, length: float, center: float) -> void:
	MeshKit.add(hand, MeshKit.prism(radius, radius, length, 8), material, Vector3(0, 0, center), Vector3(90, 0, 0))
