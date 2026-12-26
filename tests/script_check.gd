extends SceneTree
## Loads every script in the project once and reports the ones that will not compile.
##
## The play-through cannot report a parse error in a script it never reaches, and a broken script
## that the game loads at start-up leaves an empty scene tree, which looks exactly like a hang.
## This check is quick, it names the file, and it runs before the long test:
##   godot --headless --path . --script res://tests/script_check.gd


func _initialize() -> void:
	var paths: Array[String] = []
	_collect("res://", paths)
	paths.sort()
	var bad: int = 0
	for path in paths:
		if path == "res://tests/script_check.gd":
			continue
		var script := load(path) as GDScript
		if script == null:
			bad += 1
			print("PARSE FAILED: %s" % path)
			continue
		# A script that is already running -- every autoload -- cannot be recompiled in place, and
		# that is not an error. load() above has compiled it either way.
		var error := script.reload()
		if error != OK and error != ERR_ALREADY_IN_USE and error != ERR_LOCKED:
			bad += 1
			print("PARSE FAILED: %s (error %d)" % [path, error])
	print("checked %d scripts, %d would not compile" % [paths.size(), bad])
	quit(1 if bad > 0 else 0)


func _collect(folder: String, into: Array[String]) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		var path := folder.path_join(entry)
		if dir.current_is_dir():
			if entry != "addons":
				_collect(path, into)
		elif entry.ends_with(".gd"):
			into.append(path)
		entry = dir.get_next()
	dir.list_dir_end()
