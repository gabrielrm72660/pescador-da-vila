extends SceneTree
## Sonda (15/12): a grade da carta náutica (tecla M) em 1920x1080 e o fundo em alguns pontos de mar aberto.
var jogo
var q := 0
func _initialize() -> void:
	jogo = load("res://cenas/Jogo.tscn").instantiate()
	root.add_child(jogo)
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		var m = jogo.interface.mapa
		m.alternar()
	if q == 8:
		var m = jogo.interface.mapa
		print("CARTA|", m._grade_origem.x, "|", m._grade_origem.y, "|", m._grade_m, "|", m._grade_n.x, "|", m._grade_n.y, "|", m._centro_carta.x, "|", m._centro_carta.y, "|", m.size.x, "|", m.size.y)
		for p in [Vector2(-500, 0), Vector2(0, 300), Vector2(600, -900), Vector2(-60, 40), Vector2(-700, 200), Vector2(150, -100), Vector2(-1263, 400)]:
			var pos := Vector3(p.x, 0, p.y)
			var ilhas_max := -999.0
			var quem := ""
			for i in jogo.ilhas:
				var h: float = i.altura_em(pos)
				if h > ilhas_max:
					ilhas_max = h
					quem = i.nome
			print("FUNDO|", p, "| terra ", jogo.altura_terra(pos), " | sonda ", jogo.profundidade_em(pos), " | maior ilha ", ilhas_max, " (", quem, ")")
		return true
	return false
