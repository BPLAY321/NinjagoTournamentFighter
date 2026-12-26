class_name FighterStage
extends Control
## The window a menu keeps open onto the Backstage: names the camera view it wants, passes the
## fighter on, and turns the fighter when dragged sideways.

@export var view: StringName = &"menu"


func _ready() -> void:
	Backstage.enter(view)


func show_fighter(data: CharacterData, suit: SuitData) -> void:
	Backstage.show_fighter(data, suit)


func look(at_view: StringName) -> void:
	Backstage.focus(at_view)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		Backstage.hold((event as InputEventMouseButton).pressed)
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask != 0:
		Backstage.drag((event as InputEventMouseMotion).relative.x)


func _exit_tree() -> void:
	Backstage.hold(false)
