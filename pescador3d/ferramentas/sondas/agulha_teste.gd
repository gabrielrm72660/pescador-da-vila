extends SceneTree
var jogo
var q := 0
func _initialize() -> void:
	print("mem antes ", OS.get_static_memory_usage() / 1048576, " MB")
	jogo = load("res://cenas/Jogo.tscn").instantiate()
	root.add_child(jogo)
	print("mem depois ", OS.get_static_memory_usage() / 1048576, " MB")
func _process(_d: float) -> bool:
	q += 1
	if q == 3:
		var r = jogo.recifes
		print("rochedo ", r.pos_rochedo, " naufragio ", r.pos_naufragio, " obst ", r.obstaculos.size())
		for p in [r.pos_rochedo, r.pos_naufragio, Vector2(-925, 335), r.pos_naufragio + Vector2(0, 30)]:
			print("bloqueado ", p, ": ", jogo.bloqueado_terra(Vector3(p.x, 0, p.y)), " fundo ", snappedf(jogo.altura_terra(Vector3(p.x, 0, p.y)), 0.1))
		return true
	return false
