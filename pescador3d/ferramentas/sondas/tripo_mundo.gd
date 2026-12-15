extends SceneTree
## Sonda: fotos do Recife do Leste montado e dos objetos do Tripo na vila (jangada, âncora, cabeços do cais).
## Saída em /tmp/mundo3d/N.png. Fotos com câmera livre e o HUD escondido.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var fotos: Array = []          # [posição da câmera, alvo, nome]
var k := 0
var espera := 0
var sem_agua := false

func _initialize() -> void:
	S.apagar()
	DirAccess.make_dir_recursive_absolute("/tmp/mundo3d")
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		for n in root.find_children("*", "", true, false):
			if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
				n.call("_encerrar")
	if q == 11:
		jogo.graficos.definir_qualidade(2)          # Alta: água clara no raso (o fundo do recife aparece)
	if q == 14:
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		var rec: Node = jogo.recifes
		print("leste montado: ", rec.get("_leste_montado"), "  mapa n=", rec.get("_leste_n"),
			"  pecas no leste: ", rec.find_child("RecifedoLeste", true, false).get_child_count(),
			"  transparencia: ", jogo.oceano.get("_material").get_shader_parameter("transparencia"))
		var C := Vector3(425.0, 0.0, -530.0)
		var parte: String = OS.get_environment("PARTE")
		if parte == "vila":
			sem_agua = true
		fotos.append([C + Vector3(0.0, 30.0, 5.0), C + Vector3(0, -2, 0), "recife_de_cima"])
		fotos.append([C + Vector3(17.0, 5.5, 13.0), C + Vector3(0, -2.5, 0), "recife_3_4"])
		fotos.append([C + Vector3(-9.0, 2.6, 8.5), C + Vector3(1.0, -2.8, -1.0), "recife_rente"])
		fotos.append([C + Vector3(4.0, 7.0, 7.0), C + Vector3(0.0, -3.0, -2.0), "recife_de_perto"])
		for j in root.find_children("Jangada", "", true, false):
			var p: Vector3 = (j as Node3D).global_position
			print("jangada em ", p)
			var fora: Vector3 = (p - Vector3((j.get_parent().get_parent() as Node3D).global_position.x, p.y, (j.get_parent().get_parent() as Node3D).global_position.z)).normalized()
			fotos.append([p + fora * 9.0 + Vector3(4.0, 4.0, 0.0), p + Vector3(0, 1.0, 0), "jangada_" + str(fotos.size())])
		for a in root.find_children("AncoraVelha", "", true, false):
			var pa: Vector3 = (a as Node3D).global_position
			print("ancora em ", pa)
			fotos.append([pa + Vector3(2.2, 2.0, 2.2), pa + Vector3(0, 0.2, 0), "ancora_" + str(fotos.size())])
			break
		var cabs: Array = root.find_children("Cabeco", "", true, false)
		print("cabecos: ", cabs.size())
		if not cabs.is_empty():
			var pc: Vector3 = (cabs[0] as Node3D).global_position
			fotos.append([pc + Vector3(1.6, 1.3, 1.6), pc + Vector3(0, 0.25, 0), "cabeco_cais"])
		if parte == "vila":
			fotos = fotos.filter(func(f): return not String(f[2]).begins_with("recife"))
			jogo.recifes.visible = false
		elif parte == "recife":
			fotos = fotos.filter(func(f): return String(f[2]).begins_with("recife"))
			for i in jogo.ilhas:
				(i as Node3D).visible = false           # memória: o Forward+ por software não aguenta tudo junto
		cam = Camera3D.new()
		cam.fov = 55.0
		root.add_child(cam)
		# o barco longe das fotos
		jogo.barco.global_position = Vector3(300.0, 0.0, -420.0)
	if cam == null or q < 45:
		return false
	if k >= fotos.size():
		if not sem_agua:
			# por último: o recife sem a água, para ver o que fica embaixo
			sem_agua = true
			jogo.oceano.visible = false
			var C2 := Vector3(425.0, 0.0, -530.0)
			fotos.append([C2 + Vector3(17.0, 5.5, 13.0), C2 + Vector3(0, -2.5, 0), "recife_sem_agua"])
		else:
			print("FIM")
			quit()
			return false
	cam.current = true
	var f: Array = fotos[k]
	cam.global_position = f[0]
	var alvo: Vector3 = f[1]
	cam.look_at(alvo, Vector3.UP if absf((alvo - cam.global_position).normalized().y) < 0.95 else Vector3.FORWARD)
	espera += 1
	if espera >= 5:
		root.get_viewport().get_texture().get_image().save_png("/tmp/mundo3d/%d_%s.png" % [k, f[2]])
		print("foto ", k, " ", f[2])
		k += 1
		espera = 0
	return false
