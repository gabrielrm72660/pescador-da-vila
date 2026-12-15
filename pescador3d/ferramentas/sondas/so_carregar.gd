extends SceneTree
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _process(_d: float) -> bool:
	q += 1
	if q == 6:
		quit()
	return false
