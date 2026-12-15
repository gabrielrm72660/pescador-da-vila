extends SceneTree
func _initialize() -> void:
	var j = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(j)
func _process(_d: float) -> bool:
	return true
