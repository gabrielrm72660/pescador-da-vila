extends SceneTree
## Sonda (15/12): quanto custa traçar a trilha do farol de São Pedro (roda de novo depois do carregamento).
var jogo: Node
var q := 0
func _initialize() -> void:
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _process(_d: float) -> bool:
	q += 1
	if q == 3:
		for i in jogo.ilhas:
			if i.nome == "Ilha de São Pedro":
				for k in 3:
					var t0 := Time.get_ticks_usec()
					var pts: Array = i._tracar_trilha_farol()
					print("trilha: %d pontos em %.0f ms" % [pts.size(), (Time.get_ticks_usec() - t0) / 1000.0])
		return true
	return false
