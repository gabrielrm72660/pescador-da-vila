extends SceneTree
## Sonda: o interior da cabine visto de fora, sem teto ("casa de bonecas"), de 4 cantos, com fundo liso — referência
## para o Tripo gerar uma cabine melhor. Saída em /tmp/colagem/vista_N.png.
## As paredes da cabine só têm a face de dentro: vistas de fora, as do lado da câmera somem sozinhas, e o teto também.
const S = preload("res://scripts/salvamento.gd")
const Cabine = preload("res://scripts/cabine.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var passo := 0
var espera := 0
# cantos (x, altura, z) em volta do centro da cabine, no espaço da cabine: frente-esquerda, frente-direita,
# fundo-direita, fundo-esquerda (proa em -z)
const CANTOS := [Vector3(-1.9, 3.1, -2.1), Vector3(1.9, 3.1, -2.1), Vector3(1.9, 3.1, 2.1), Vector3(-1.9, 3.1, 2.1)]

func _initialize() -> void:
	S.apagar()
	DirAccess.make_dir_recursive_absolute("/tmp/colagem")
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
	if q == 12:
		jogo.barco.global_position = Vector3(-150.0, 0.0, -80.0)
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		var cb: Node = jogo.camera_barco
		for t in 3:
			if cb.cabine:
				break
			cb.alternar()
	if q == 20:
		# só a cabine: some o mar, as ilhas, o casco e o resto do barco; fundo liso e sem névoa
		var cab: Node = jogo.barco.balanceio.get_node_or_null("Cabine")
		print("cabine montada: ", cab != null)
		for f in jogo.barco.balanceio.get_children():
			if f != cab and f is Node3D:
				(f as Node3D).visible = false
		for nome in ["oceano", "recifes", "boias", "fauna_costeira", "vida_portuaria", "baleias", "fantasmas", "cardumes"]:
			var n = jogo.get(nome)
			if n is Node3D:
				(n as Node3D).visible = false
		for i in jogo.ilhas:
			(i as Node3D).visible = false
		for we in root.find_children("*", "WorldEnvironment", true, false):
			var e: Environment = (we as WorldEnvironment).environment.duplicate()
			e.background_mode = Environment.BG_COLOR
			e.background_color = Color(0.92, 0.92, 0.90)
			e.fog_enabled = false
			e.volumetric_fog_enabled = false
			e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			e.ambient_light_color = Color(0.85, 0.85, 0.88)
			e.ambient_light_energy = 0.55
			(we as WorldEnvironment).environment = e
		cam = Camera3D.new()
		cam.fov = 48.0
		root.add_child(cam)
	if q < 26 or cam == null:
		return false
	if passo >= CANTOS.size():
		print("FIM")
		quit()
		return false
	cam.current = true
	if espera == 0:
		_esconder_paredes_perto(CANTOS[passo])
	var bal: Transform3D = jogo.barco.balanceio.global_transform
	var centro: Vector3 = Vector3(0.0, 0.95, (Cabine.Z_FRENTE + Cabine.Z_FUNDO) * 0.5) + Cabine.DESLOCAMENTO
	var c: Vector3 = CANTOS[passo]
	cam.global_position = bal * (centro + Vector3(c.x, c.y, c.z))
	cam.look_at(bal * centro, bal.basis.y)
	espera += 1
	if espera >= 5:
		root.get_viewport().get_texture().get_image().save_png("/tmp/colagem/vista_%d.png" % passo)
		print("vista ", passo)
		passo += 1
		espera = 0
	return false

## Molduras, vidros, limpador, rodapés e cantoneiras das paredes do lado da câmera (as paredes em si já somem por
## terem só a face de dentro) ficariam boiando no ar: somem também.
func _esconder_paredes_perto(c: Vector3) -> void:
	var cab: Node3D = jogo.barco.balanceio.get_node_or_null("Cabine")
	var inv: Transform3D = cab.global_transform.affine_inverse()
	for n in cab.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		var p: Vector3 = inv * (mi.global_transform * mi.get_aabb().get_center())
		var perto := false
		if c.x < 0.0 and absf(p.x + Cabine.X_PAREDE) < 0.06: perto = true
		if c.x > 0.0 and absf(p.x - Cabine.X_PAREDE) < 0.06: perto = true
		if c.z < 0.0 and absf(p.z - Cabine.Z_FRENTE) < 0.07: perto = true
		if c.z > 0.0 and absf(p.z - Cabine.Z_FUNDO) < 0.07: perto = true
		mi.visible = not perto
