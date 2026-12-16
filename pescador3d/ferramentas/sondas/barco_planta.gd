extends SceneTree
## Sonda (16/12, andar no barco): planta do barco do jogador. Câmeras ortogonais de cima, de lado e de trás, sem o mar,
## com o barco parado na origem; mais duas vistas de dentro da cabine olhando para trás (porta) e de cima do convés.
## Saída: /tmp/planta/<nome>.png e /tmp/planta/info.txt (caixas de cada malha em coordenadas do barco).
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var fotos: Array = []
var i := 0
var espera := 0
var pasta := "/tmp/planta"

func _initialize() -> void:
	S.apagar()
	DirAccess.make_dir_recursive_absolute(pasta)
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _orto(nome: String, pos: Vector3, alvo: Vector3, cima: Vector3, tam: float) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = tam
	var b: Node3D = jogo.barco
	cam.global_position = b.global_transform * pos
	cam.look_at(b.global_transform * alvo, b.global_transform.basis * cima)
	cam.current = true

func _persp(pos: Vector3, alvo: Vector3, fov: float) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	var b: Node3D = jogo.barco
	cam.global_position = b.global_transform * pos
	cam.look_at(b.global_transform * alvo, Vector3.UP)
	cam.current = true

func _info() -> void:
	var b: Node3D = jogo.barco
	var inv: Transform3D = b.global_transform.affine_inverse()
	var f := FileAccess.open(pasta + "/info.txt", FileAccess.WRITE)
	f.store_line("barco: %s" % b.global_transform)
	var cab: Node = jogo.camera_barco.get("_cabine_no")
	if cab != null:
		f.store_line("cabine (no barco): %s  pai=%s" % [inv * (cab as Node3D).global_transform, cab.get_parent().name])
	for vi in b.find_children("*", "VisualInstance3D", true, false):
		var v := vi as VisualInstance3D
		if not v.is_visible_in_tree():
			continue
		var a: AABB = (inv * v.global_transform) * v.get_aabb()
		if a.size.length() < 0.15:
			continue
		f.store_line("%-40s %s" % [String(v.get_path()).replace(String(b.get_path()), ""), a])
	f.close()

func _process(_d: float) -> bool:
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
		jogo.barco.global_position = Vector3(-600.0, 0.0, -150.0)
		jogo.barco.rotation = Vector3.ZERO
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		var cb: Node = jogo.camera_barco
		for t in 3:
			if cb.cabine:
				break
			cb.alternar()
	if q == 30:
		_info()
		jogo.oceano.visible = false
	if q == 39:
		cam = Camera3D.new()
		cam.far = 200.0
		cam.near = 0.02
		root.add_child(cam)
		fotos = [["cima", _orto.bind("cima", Vector3(0, 20, 0), Vector3(0, 0, 0), Vector3(0, 0, -1), 14.0)],
			["lado", _orto.bind("lado", Vector3(20, 1.5, 0), Vector3(0, 1.5, 0), Vector3.UP, 14.0)],
			["tras", _orto.bind("tras", Vector3(0, 1.5, 20), Vector3(0, 1.5, 0), Vector3.UP, 6.0)],
			["porta_dentro", _persp.bind(Vector3(0.0, 1.30, -1.2), Vector3(0.0, 1.0, 0.3), 80.0)],
			["porta_fora", _persp.bind(Vector3(0.0, 2.0, 2.6), Vector3(0.0, 1.0, 0.2), 70.0)],
			["popa", _persp.bind(Vector3(0.0, 2.0, 0.8), Vector3(0.0, 0.5, 4.2), 80.0)],
			["proa", _persp.bind(Vector3(0.0, 2.6, -1.6), Vector3(0.0, 0.5, -4.0), 80.0)]]
	if q == 39 and OS.get_environment("SO_VISTAS") != "":
		fotos = fotos.slice(3)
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
