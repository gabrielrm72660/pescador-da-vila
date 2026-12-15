extends SceneTree
var jogo
var q := 0
func _initialize() -> void:
	jogo = load("res://cenas/Jogo.tscn").instantiate()
	root.add_child(jogo)
func _process(_d: float) -> bool:
	q += 1
	if q == 3:
		for i in jogo.ilhas:
			print("ILHA|", i.nome, "|", i.centro.x, "|", i.centro.z, "|", i.raio, "|", i.tem_cais, "|", i.cais_inicio.x, "|", i.cais_inicio.z, "|", i.cais_ponta.x, "|", i.cais_ponta.z, "|", i.tem_farol, "|", i.pos_farol.x, "|", i.pos_farol.y, "|", i.get("arquipelago"))
		for l in jogo.recifes.LOCAIS:
			print("LOCAL|", l.nome, "|", l.centro.x, "|", l.centro.y, "|", l.raio, "|", l.zona)
		for n in jogo.find_children("*", "", true, false):
			var s: String = String(n.name).to_lower()
			if (s.contains("boia") or s.contains("bóia")) and n is Node3D and not s.contains("salva"):
				print("BOIA|", n.name, "|", n.global_position.x, "|", n.global_position.z)
		print("posicoes do barco no inicio: ", jogo.barco.global_position)
		return true
	return false
