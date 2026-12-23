class_name HeadgearBuilder
extends RefCounted
## Things a lantern might wear. The origin is the top of the lantern's lid.


static func build(top: Node3D, headgear: int, robe: Color, trim: Color, glow: Color) -> void:
	var cloth := MeshKit.lacquer(robe, 0.0, 0.5)
	var brass := MeshKit.lacquer(trim, 0.6, 0.28)
	var straw := MeshKit.lacquer(Color("d9b46a"), 0.0, 0.75)
	var dark := MeshKit.lacquer(robe.darkened(0.45), 0.0, 0.45)
	var lit := MeshKit.paper(glow.lightened(0.2), glow, 1.6)
	match headgear:
		CharacterData.Headgear.FINIAL:
			MeshKit.add(top, MeshKit.ball(0.07), brass, Vector3(0, 0.08, 0))
			MeshKit.add(top, MeshKit.ring(0.1, 0.03, 12), brass, Vector3(0, 0.18, 0), Vector3(90, 0, 0))
		CharacterData.Headgear.CREST:
			for i in 5:
				MeshKit.add(top, MeshKit.box(Vector3(0.05, 0.3 - absf(i - 1.5) * 0.05, 0.1)), lit if i % 2 == 0 else cloth, Vector3(0, 0.13, -0.2 + i * 0.1), Vector3(-14, 0, 0))
		CharacterData.Headgear.STRAW:
			MeshKit.add(top, MeshKit.prism(0.03, 0.62, 0.3, 16), straw, Vector3(0, 0.07, 0))
			MeshKit.add(top, MeshKit.prism(0.27, 0.32, 0.05, 16), cloth, Vector3(0, 0.09, 0))
		CharacterData.Headgear.HORNS:
			for side: float in [-1.0, 1.0]:
				MeshKit.add(top, MeshKit.prism(0.05, 0.09, 0.24, 6), brass, Vector3(0.26 * side, 0.04, 0), Vector3(0, 0, -52 * side))
				MeshKit.add(top, MeshKit.prism(0.0, 0.05, 0.26, 6), brass, Vector3(0.38 * side, 0.22, 0), Vector3(0, 0, -8 * side))
		CharacterData.Headgear.TOPKNOT:
			MeshKit.add(top, MeshKit.prism(0.07, 0.1, 0.12, 8), brass, Vector3(0, 0.05, 0.03))
			MeshKit.add(top, MeshKit.ball(0.13), dark, Vector3(0, 0.2, 0.04))
			MeshKit.add(top, MeshKit.box(Vector3(0.42, 0.03, 0.03)), lit, Vector3(0, 0.17, 0.04), Vector3(0, 0, 18))
		CharacterData.Headgear.HOOD:
			MeshKit.add(top, MeshKit.prism(0.1, 0.47, 0.34, 8), cloth, Vector3(0, 0.0, 0.05), Vector3(8, 0, 0))
			MeshKit.add(top, MeshKit.box(Vector3(0.66, 0.6, 0.08)), cloth, Vector3(0, -0.36, 0.4), Vector3(-5, 0, 0))
			for side: float in [-1.0, 1.0]:
				MeshKit.add(top, MeshKit.box(Vector3(0.07, 0.56, 0.42)), cloth, Vector3(0.4 * side, -0.34, 0.2))
		CharacterData.Headgear.CROWN:
			MeshKit.add(top, MeshKit.prism(0.32, 0.28, 0.1, 12), brass, Vector3(0, 0.05, 0))
			for i in 6:
				var angle := TAU * i / 6.0
				var at := Vector3(sin(angle) * 0.28, 0.2, cos(angle) * 0.28)
				MeshKit.add(top, MeshKit.prism(0.0, 0.06, 0.24, 4), brass, at)
				MeshKit.add(top, MeshKit.ball(0.035), lit, at + Vector3(0, 0.13, 0))
		CharacterData.Headgear.ANTLERS:
			var bark := MeshKit.lacquer(trim.lerp(Color("5a3d28"), 0.6), 0.0, 0.7)
			for side: float in [-1.0, 1.0]:
				MeshKit.add(top, MeshKit.prism(0.03, 0.05, 0.5, 6), bark, Vector3(0.27 * side, 0.2, 0), Vector3(0, 0, -32 * side))
				MeshKit.add(top, MeshKit.prism(0.01, 0.035, 0.28, 6), bark, Vector3(0.42 * side, 0.28, -0.06), Vector3(-20, 0, -78 * side))
				MeshKit.add(top, MeshKit.prism(0.01, 0.03, 0.24, 6), bark, Vector3(0.36 * side, 0.46, 0.02), Vector3(10, 0, 12 * side))
				MeshKit.add(top, MeshKit.ball(0.045), lit, Vector3(0.55 * side, 0.31, -0.1))
		CharacterData.Headgear.SHROOM:
			MeshKit.add(top, MeshKit.ball(0.55, 0.62), cloth, Vector3(0, 0.03, 0))
			for i in 5:
				var angle := TAU * i / 5.0 + 0.4
				MeshKit.add(top, MeshKit.ball(0.085, 0.6), lit, Vector3(sin(angle) * 0.36, 0.25, cos(angle) * 0.36))
		CharacterData.Headgear.TOPHAT:
			MeshKit.add(top, MeshKit.prism(0.46, 0.46, 0.05, 16), dark, Vector3(0, 0.03, 0))
			MeshKit.add(top, MeshKit.prism(0.33, 0.27, 0.46, 16), dark, Vector3(0, 0.27, 0))
			MeshKit.add(top, MeshKit.prism(0.295, 0.285, 0.09, 16), lit, Vector3(0, 0.1, 0))
		CharacterData.Headgear.HALO:
			MeshKit.add(top, MeshKit.ring(0.44, 0.06, 24), lit, Vector3(0, -0.1, 0.32), Vector3(90, 0, 0))
			for i in 8:
				var angle := TAU * i / 8.0
				MeshKit.add(top, MeshKit.prism(0.0, 0.05, 0.18, 4), brass, Vector3(sin(angle) * 0.53, -0.1 + cos(angle) * 0.53, 0.32), Vector3(0, 0, -rad_to_deg(angle)))
		CharacterData.Headgear.FIN:
			MeshKit.add(top, MeshKit.prism(0.0, 0.34, 0.6, 3), cloth, Vector3(0, 0.24, 0.12), Vector3(38, 0, 0), Vector3(0.16, 1, 1))
			for side: float in [-1.0, 1.0]:
				MeshKit.add(top, MeshKit.box(Vector3(0.03, 0.2, 0.36)), lit, Vector3(0.4 * side, -0.28, 0.14), Vector3(24, 22 * side, 0))
		CharacterData.Headgear.VEIL:
			MeshKit.add(top, MeshKit.prism(0.36, 0.4, 0.07, 12), brass, Vector3(0, 0.03, 0))
			for i in 5:
				MeshKit.add(top, MeshKit.box(Vector3(0.17, 0.74, 0.03)), cloth, Vector3((i - 2) * 0.16, -0.36, 0.4 - absf(i - 2) * 0.07), Vector3(-9, (i - 2) * 24, 0))
		CharacterData.Headgear.GEAR:
			MeshKit.add(top, MeshKit.prism(0.27, 0.27, 0.12, 8), brass, Vector3(0, 0.07, 0))
			for i in 8:
				MeshKit.add(top, MeshKit.box(Vector3(0.1, 0.12, 0.1)), brass, Vector3(sin(TAU * i / 8.0) * 0.31, 0.07, cos(TAU * i / 8.0) * 0.31), Vector3(0, i * 45.0, 0))
			MeshKit.add(top, MeshKit.ball(0.1), lit, Vector3(0, 0.15, 0))
