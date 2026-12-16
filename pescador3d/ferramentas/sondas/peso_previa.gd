extends SceneTree
## Sonda (16/12, v0.9.20): fotos fixas para comparar o jogo antes e depois de deixar as texturas mais leves.
## Cabine em primeira pessoa (normal e com o zoom do botão do meio), o barco por fora e cada modelo do Tripo
## (estruturas das ilhas, faróis, jangada, âncora, cabeço, laje, rochedo, naufrágio, corais) visto de perto.
## Saída: /tmp/peso/<PREFIXO>/<nome>.png (PREFIXO padrão "antes"). Rodar em Forward+ a 960x540.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var fotos: Array = []          # [nome, Callable que posiciona]
var i := 0
var espera := 0
var pasta := "/tmp/peso/antes"
var fov_normal := -1.0
const DENTRO := [Vector2(0.0, -0.17), Vector2(0.0, -0.55), Vector2(0.95, -0.2), Vector2(-0.95, -0.2),
	Vector2(2.45, -0.25), Vector2(-2.45, -0.25)]
const FORA := [Vector3(35, 2.2, 10.0), Vector3(90, 1.4, 10.5), Vector3(-130, 7.0, 13.0)]
const PARTIDA := Vector3(-150.0, 0.0, -80.0)

func _initialize() -> void:
	S.apagar()
	if OS.get_environment("PREFIXO") != "":
		pasta = "/tmp/peso/" + OS.get_environment("PREFIXO")
	DirAccess.make_dir_recursive_absolute(pasta)
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _caixa(n: Node3D) -> AABB:
	var cx := AABB()
	var primeiro := true
	for v in n.find_children("*", "VisualInstance3D", true, false) + ([n] if n is VisualInstance3D else []):
		var vi := v as VisualInstance3D
		if not vi.is_visible_in_tree():
			continue
		var a: AABB = vi.global_transform * vi.get_aabb()
		if primeiro:
			cx = a
			primeiro = false
		else:
			cx = cx.merge(a)
	return cx if not primeiro else AABB(n.global_position, Vector3.ONE)

func _cabine(k: int, zoom: bool) -> void:
	var b: Node3D = jogo.barco
	b.global_position = PARTIDA
	b.rotation.y = deg_to_rad(200.0)
	var cb: Node = jogo.camera_barco
	cb.current = true
	jogo.oceano.visible = true
	if not cb.cabine:
		for t in 3:
			if cb.cabine:
				break
			cb.alternar()
	cb.cab_giro = DENTRO[k].x
	cb.cab_incl = DENTRO[k].y
	if fov_normal < 0.0:
		fov_normal = cb._fov_base
	cb._fov_base = fov_normal * (cb.ZOOM_FOV if zoom else 1.0)     # o mesmo enquadramento do botão do meio

func _fora(k: int) -> void:
	var b: Node3D = jogo.barco
	b.global_position = PARTIDA
	b.rotation.y = deg_to_rad(200.0)
	cam.current = true
	cam.fov = 50.0
	jogo.oceano.visible = true
	var v: Vector3 = FORA[k]
	var frente: Vector3 = -b.global_transform.basis.z
	var dir: Vector3 = frente.rotated(Vector3.UP, -deg_to_rad(v.x))
	var centro: Vector3 = b.global_position + Vector3(0, 1.3, 0)
	cam.global_position = centro + dir * v.z + Vector3(0, v.y, 0)
	cam.look_at(centro, Vector3.UP)

## De perto: a câmera a ~2,2 raios do centro do modelo, do lado do mar, um pouco de cima. Submerso: de cima.
func _modelo(n: Node3D, ilha: Node3D, submerso: bool, origem := Vector3.INF) -> void:
	cam.current = true
	jogo.oceano.visible = not submerso            # debaixo d'água: sem o mar na frente, para ver a textura
	cam.fov = 50.0
	var cx := _caixa(n)
	var c: Vector3 = cx.get_center()
	var r: float = clampf(cx.size.length() * 0.5, 1.5, 40.0)
	var de: Vector3 = origem if origem != Vector3.INF else (Vector3(ilha.global_position.x, 0, ilha.global_position.z) if ilha != null else Vector3(c.x - 1, 0, c.z))
	var fora := Vector3(c.x, 0, c.z) - Vector3(de.x, 0, de.z)
	fora.y = 0.0
	fora = fora.normalized() if fora.length() > 0.1 else Vector3.FORWARD
	var lado := fora.cross(Vector3.UP).normalized()
	if submerso:
		cam.global_position = c + (fora * 0.6 + lado * 0.4).normalized() * maxf(r * 1.6, 4.0) + Vector3.UP * maxf(r * 1.4, 4.0)
		cam.global_position.y = maxf(cam.global_position.y, 1.5)
	else:
		cam.global_position = c + (fora * 0.85 + lado * 0.5).normalized() * maxf(r * 2.2, 6.0) + Vector3.UP * r * 0.35
		if ilha != null and ilha.has_method("altura_em"):
			cam.global_position.y = maxf(cam.global_position.y, ilha.altura_em(cam.global_position) + 2.0)
		cam.global_position.y = maxf(cam.global_position.y, 1.2)
	cam.look_at(c, Vector3.UP)
	jogo.barco.global_position = Vector3(c.x, 0, c.z) + fora * (float(ilha.raio) + 60.0 if ilha != null else 60.0) # o mar acompanha o barco

func _ilha_de(n: Node) -> Node3D:
	var p := n.get_parent()
	while p != null:
		if p.get("raio") != null and p.has_method("altura_em"):
			return p
		p = p.get_parent()
	return null

func _montar() -> void:
	for k in DENTRO.size():
		fotos.append(["cabine_%d" % k, _cabine.bind(k, false)])
	fotos.append(["cabine_zoom_0", _cabine.bind(0, true)])
	fotos.append(["cabine_zoom_1", _cabine.bind(1, true)])
	for k in FORA.size():
		fotos.append(["barco_%d" % k, _fora.bind(k)])
	var vistos := {}
	for ilha in jogo.ilhas:
		var nome_ilha := String(ilha.nome).replace(" ", "_")
		var e: Node = ilha.get_node_or_null("EstruturasTripo")
		if e != null:
			for n in e.get_children():
				fotos.append([nome_ilha + "_" + n.name, _modelo.bind(n, ilha, false)])
		for f in ilha.find_children("TorreFarol", "", true, false):
			fotos.append([nome_ilha + "_farol", _modelo.bind(f, ilha, false)])
		for nm in ["Jangada", "AncoraVelha", "Cabeco"]:
			if vistos.has(nm):
				continue
			var achados: Array = ilha.find_children(nm, "", true, false)
			if not achados.is_empty():
				vistos[nm] = true
				fotos.append([nome_ilha + "_" + nm, _modelo.bind(achados[0], ilha, false)])
	var r: Node = jogo.recifes
	for g in r.get_children():
		for n in g.get_children():
			var nm := String(n.name)
			var mi := nm.to_lower()
			if mi.contains("agulha") or not (n is Node3D):
				continue
			if (mi.begins_with("laje") or mi.begins_with("rochedo") or nm == "Canhao") and not vistos.has(mi.left(5)):
				vistos[mi.left(5)] = true
				fotos.append(["recife_" + nm, _modelo.bind(n, null, nm == "Canhao", (n as Node3D).global_position + Vector3(-30, 0, -20))])
	var ag: Node = r.get_node_or_null("Agulha")
	if ag != null:
		for n in ag.get_children():
			if n is Node3D and _caixa(n).size.length() > 3.0:
				fotos.append(["agulha_" + n.name, _modelo.bind(n, null, false, Vector3(-975.0, 0.0, 280.0))])
	var corais: Node = r.get_node_or_null("Corais")
	if corais != null:
		var tipos := {}
		for n in corais.get_children():
			var t := String(n.name).rstrip("0123456789_")
			if not tipos.has(t) and tipos.size() < 6:
				tipos[t] = true
				fotos.append(["coral_" + t, _modelo.bind(n, _ilha_mais_perto(n), true)])
	print("FOTOS ", fotos.size())

func _ilha_mais_perto(n: Node3D) -> Node3D:
	var melhor: Node3D = null
	var d := INF
	for ilha in jogo.ilhas:
		var dd: float = ilha.global_position.distance_to(n.global_position)
		if dd < d:
			d = dd
			melhor = ilha
	return melhor

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 12:
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		jogo.clima.hora = 10.0
		jogo.clima.definir_clima(1)
		jogo.clima.atualizar()
		if jogo.get("assombro") != null:
			jogo.assombro.set_process(false)
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
	if q == 39:
		cam = Camera3D.new()
		cam.far = 3000.0
		cam.near = 0.05
		root.add_child(cam)
		_montar()
	if q < 40:
		return false
	if i >= fotos.size():
		print("FIM")
		return true
	var f: Array = fotos[i]
	(f[1] as Callable).call()
	espera += 1
	if espera >= 6:
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, f[0]])
		print("foto ", f[0])
		espera = 0
		i += 1
	return false
