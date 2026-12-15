extends SceneTree
## Sonda: onde o barco passa a bater nas Pedras do Quebra-Quilha (16 rumos, casco de 5 pontos apontado para o centro)
## e foto da vista ao lado da boia de perigo isolado (como no print do Gabriel).
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0

func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0:
		for n in root.find_children("*", "", true, false):
			if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
				n.call("_encerrar")
	if q == 12:
		var r: Node = jogo.recifes
		var c: Vector2 = r.get("_qq_centro")
		print("mapa n=", r.get("_qq_n"), " centro=", c)
		var linha := ""
		for i in 16:
			var ang: float = TAU * i / 16.0
			var dir := Vector2.from_angle(ang)
			var frente := Vector3(-dir.x, 0, -dir.y)
			var direita := Vector3(-frente.z, 0, frente.x)
			var bateu := -1.0
			var d := 45.0
			while d > 0.0:
				var p := Vector3(c.x + dir.x * d, 0, c.y + dir.y * d)
				for off in [Vector3.ZERO, frente * 3.6 + direita * 1.1, frente * 3.6 - direita * 1.1]:
					if jogo.bloqueado_terra(p + off):
						bateu = d
						break
				if bateu > 0.0:
					break
				d -= 0.25
			linha += "%d°:%.1f  " % [int(rad_to_deg(ang)), bateu]
		print("centro do barco ao bater (m do centro): ", linha)
		var boia: Vector3 = jogo.boias.posicoes_recifes()[0]["pos"]
		print("boia em ", boia, " dist ", Vector2(boia.x, boia.z).distance_to(c), " bloqueado na boia+4m? ", jogo.bloqueado_terra(boia + Vector3((c.x - boia.x), 0, (c.y - boia.z)).normalized() * 4.0))
		# barco ao lado da boia, de frente para as pedras
		var dirb := (c - Vector2(boia.x, boia.z)).normalized()
		var pos := Vector3(boia.x, 0, boia.z) + Vector3(-dirb.y, 0, dirb.x) * 7.0 - Vector3(dirb.x, 0, dirb.y) * 6.0
		jogo.barco.global_position = pos
		jogo.barco.rotation.y = atan2(-dirb.x, -dirb.y) + 0.5
	if q == 70:
		root.get_viewport().get_texture().get_image().save_png("/tmp/qq_vista.png")
		print("FOTO OK")
		var cam: Node = jogo.camera_barco
		for k in 3:
			if String(cam.nome_modo()).to_lower().contains("cabine"):
				break
			cam.alternar()
		print("modo: ", cam.nome_modo())
	if q == 110:
		root.get_viewport().get_texture().get_image().save_png("/tmp/cabine_normais.png")
		print("FOTO CABINE OK")
		quit()
	return false
