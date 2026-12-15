extends SceneTree
## Sonda (15/12): profundidade dos corais do raso em cada ilha (Vila do Porto x São Pedro) e fotos de um de cada.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var alvos: Array = []
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 6 and q % 3 == 0:
		_fechar_dialogos()
	if q == 12:
		var grupo = jogo.recifes.get_node_or_null("Corais")
		for ilha in jogo.ilhas:
			if not ilha.nome in ["Vila do Porto", "Ilha de São Pedro"]:
				continue
			var profs: Array = []
			var menor: Node3D = null
			for m in grupo.get_children():
				var d: float = Vector2(m.global_position.x - ilha.centro.x, m.global_position.z - ilha.centro.z).length()
				if d < ilha.raio * 1.4:
					var topo: float = m.global_position.y + 0.0
					profs.append(snappedf(m.global_position.y, 0.1))
					if menor == null or m.global_position.y > menor.global_position.y:
						menor = m
			profs.sort()
			print(ilha.nome, ": ", profs.size(), " corais, fundo (m): ", profs)
			alvos.append([ilha.nome, menor, ilha.centro])
		jogo.clima.definir_clima(0)
		jogo.clima.hora = 12.0
		jogo.clima.atualizar()
		jogo.interface.esconder_hud = true
		jogo.camera_barco.process_mode = Node.PROCESS_MODE_DISABLED
	if q >= 14:
		var i: int = (q - 14) / 12
		if i >= alvos.size():
			return true
		var m: Node3D = alvos[i][1]
		jogo.barco.global_position = m.global_position + Vector3(25, 0, 25)
		jogo.barco.global_position.y = 0.0
		var c: Camera3D = jogo.camera_barco
		var fora: Vector3 = ((m.global_position - (alvos[i][2] as Vector3)) * Vector3(1, 0, 1)).normalized()
		c.global_position = m.global_position * Vector3(1, 0, 1) + fora * 7.0 + Vector3(0, 6, 0)
		c.look_at(m.global_position, Vector3.UP)
		if (q - 14) % 12 == 11:
			root.get_viewport().get_texture().get_image().save_png("/tmp/sp/coral_%d.png" % i)
	return false
