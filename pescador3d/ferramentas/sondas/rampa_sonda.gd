extends SceneTree
## Sonda (16/12, estudo da rampa do fundo): leva o barco pela rota Vila do Porto → São Pedro (a 8 m/s, em primeira
## pessoa) e fotografa a tela da sonda do painel em dois trechos: saindo do cais da Vila (0 a 154 m) e chegando a
## São Pedro (os últimos 170 m). A rota vem de /tmp/rampa/rotas.json (a mesma do gráfico).
## Saída: /tmp/rampa/<PREFIXO>/sonda_saida.png e sonda_chegada.png.
const S = preload("res://scripts/salvamento.gd")
const VEL := 8.0                       # m/s: com 96 amostras de 0,2 s a tela mostra ~154 m de caminho
var jogo: Node
var q := 0
var pasta := "/tmp/rampa/antes"
var pts: Array = []
var comp := 0.0
var trechos: Array = []                # [nome, s inicial, s final]
var k := 0
var s := 0.0
var foto_cam: Camera3D
var fase := 0                          # 0 andando, 1..3 foto

func _initialize() -> void:
	S.apagar()
	if OS.get_environment("PREFIXO") != "":
		pasta = "/tmp/rampa/" + OS.get_environment("PREFIXO")
	DirAccess.make_dir_recursive_absolute(pasta)
	var rotas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/tmp/rampa/rotas.json"))
	for p in rotas["Vila do Porto → Ilha de São Pedro"]:
		pts.append(Vector2(float(p[0]), float(p[1])))
	for i in pts.size() - 1:
		comp += pts[i].distance_to(pts[i + 1])
	trechos = [["sonda_saida", 0.0, 154.0], ["sonda_chegada", comp - 170.0, comp - 16.0]]
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _no_caminho(d: float) -> Array:
	var resto := d
	for i in pts.size() - 1:
		var seg: float = pts[i].distance_to(pts[i + 1])
		if resto <= seg or i == pts.size() - 2:
			var a: Vector2 = pts[i].lerp(pts[i + 1], clampf(resto / maxf(seg, 0.01), 0.0, 1.0))
			return [a, (pts[i + 1] - pts[i]).normalized()]
		resto -= seg
	return [pts[-1], Vector2.RIGHT]

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _process(delta: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 12:
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		jogo.clima.hora = 11.0
		jogo.clima.definir_clima(1)
		jogo.clima.atualizar()
		if jogo.get("assombro") != null:
			jogo.assombro.set_process(false)
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		var cb: Node = jogo.camera_barco
		for t in 3:
			if cb.cabine:
				break
			cb.alternar()
		cb.current = true
	if q < 40:
		return false
	if k >= trechos.size():
		print("FIM")
		return true
	var tr: Array = trechos[k]
	if fase == 0:
		if q == 40 or s < float(tr[1]):
			s = float(tr[1])
		var c: Array = _no_caminho(s)
		var p: Vector2 = c[0]
		var dir: Vector2 = c[1]
		jogo.barco.global_position = Vector3(p.x, 0.0, p.y)
		jogo.barco.rotation.y = atan2(-dir.x, -dir.y)          # proa (-Z local) no rumo da rota
		s += VEL * delta
		if s >= float(tr[2]):
			fase = 1
		return false
	if fase == 1:
		var suporte: Node3D = root.find_children("Sonda", "Node3D", true, false)[0]
		if foto_cam == null:
			foto_cam = Camera3D.new()
			foto_cam.near = 0.01
			foto_cam.fov = 28.0
			root.add_child(foto_cam)
		var g: Transform3D = suporte.global_transform
		foto_cam.global_position = g * Vector3(0.0, 0.0, 0.19)
		foto_cam.look_at(g.origin, g.basis.y.normalized())
		foto_cam.current = true
		fase = 2
		return false
	if fase == 2:
		fase = 3
		return false
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, tr[0]])
	print("foto ", tr[0], " s=", s)
	jogo.camera_barco.current = true
	fase = 0
	k += 1
	return false
