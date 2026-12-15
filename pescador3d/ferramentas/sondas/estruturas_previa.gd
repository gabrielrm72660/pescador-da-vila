extends SceneTree
## Sonda: uma foto de cada estrutura do Tripo nas ilhas (EstruturasTripo) e de cada farol (TorreFarol), de dia.
## Saída: /tmp/previas_estr/<ilha>_<nome>.png. Env NOITE=1 fotografa os faróis à noite.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var alvos: Array = []          # [nome, Node3D, distância, altura]
var i := 0
var espera := 0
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
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 12:
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		jogo.clima.hora = 21.5 if OS.get_environment("NOITE") == "1" else 10.0
		jogo.clima.definir_clima(1)
		jogo.clima.atualizar()
		if jogo.assombro != null:
			jogo.assombro.set_process(false)
		for ilha in jogo.ilhas:
			var e: Node = ilha.get_node_or_null("EstruturasTripo")
			if e != null and OS.get_environment("NOITE") != "1":
				for n in e.get_children():
					if OS.get_environment("SO") == "" or n.name.contains(OS.get_environment("SO")):
						alvos.append([String(ilha.nome).replace(" ", "_") + "_" + n.name, n, float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 9.0, float(OS.get_environment("ALTURA")) if OS.get_environment("ALTURA") != "" else 3.0, ilha])
					print("ESTRUTURA ", ilha.nome, " ", n.name, " em ", n.global_position)
			for f in (ilha.find_children("TorreFarol", "", true, false) if OS.get_environment("SO") == "" else []):
				alvos.append([String(ilha.nome).replace(" ", "_") + "_farol", f, 34.0, 9.0, ilha])
				print("FAROL ", ilha.nome, " em ", f.global_position)
		cam = Camera3D.new()
		cam.fov = 50
		cam.far = 3000
		root.add_child(cam)
		cam.current = true
	if q < 40 or cam == null:
		return false
	if i >= alvos.size():
		return true
	var a: Array = alvos[i]
	var n: Node3D = a[1]
	var p: Vector3 = n.global_position
	if espera == 0:
		# de frente (o +Z do nó), um pouco de lado e de cima
		var frente: Vector3 = n.global_transform.basis.z.normalized()
		var lado: Vector3 = n.global_transform.basis.x.normalized()
		cam.global_position = p + (frente * 0.85 + lado * 0.5).normalized() * float(a[2]) + Vector3.UP * float(a[3])
		var chao: float = (a[4] as Node3D).altura_em(cam.global_position)
		cam.global_position.y = maxf(cam.global_position.y, chao + 2.5)
		cam.look_at(p + Vector3.UP * float(a[3]) * 0.45, Vector3.UP)
		var fora: Vector3 = (p - (a[4] as Node3D).global_position)
		fora.y = 0.0
		jogo.barco.global_position = p + fora.normalized() * (float(a[4].raio) + 90.0)     # o mar acompanha o barco
	espera += 1
	if espera >= 6:
		root.get_viewport().get_texture().get_image().save_png("/tmp/previas_estr/%s.png" % a[0])
		espera = 0
		i += 1
	return false
