extends SceneTree
## Sonda (16/12): fotos da manete do painel (neutro, meia força, toda força, ré), da cabine inteira e do HUD em 3ª pessoa.
## Saída: /tmp/manete/<nome>.png
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var fotos: Array = []
var i := 0
var espera := 0
var pasta := "/tmp/manete"

func _initialize() -> void:
	S.apagar()
	DirAccess.make_dir_recursive_absolute(pasta)
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _hud(v: bool) -> void:
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = v

func _cabine(valor: float, giro: float, incl: float) -> void:
	_hud(false)
	jogo.barco.manete = valor
	var cb: Node = jogo.camera_barco
	cb.current = true
	for t in 3:
		if cb.cabine:
			break
		cb.alternar()
	cb.cab_giro = giro
	cb.cab_incl = incl

## Bem perto da manete: a câmera de lado e um pouco acima, para ver a haste inclinar.
func _perto(valor: float) -> void:
	_hud(false)
	jogo.barco.manete = valor
	var m: Node3D = root.find_children("Manete", "Node3D", true, false)[0]
	var g: Transform3D = m.global_transform
	cam.global_position = g * Vector3(0.30, 0.17, 0.06)
	cam.look_at(g * Vector3(0.0, 0.07, -0.01), g.basis.y.normalized())
	cam.current = true

func _fora(valor: float) -> void:
	_hud(true)
	jogo.barco.manete = valor
	var cb: Node = jogo.camera_barco
	cb.current = true
	for t in 3:
		if not cb.cabine:
			break
		cb.alternar()

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 12:
		jogo.clima.hora = 10.5
		jogo.clima.definir_clima(1)
		jogo.clima.atualizar()
		if jogo.get("assombro") != null:
			jogo.assombro.set_process(false)
		jogo.barco.global_position = Vector3(-600.0, 0.0, -150.0)
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
	if q == 39:
		cam = Camera3D.new()
		cam.near = 0.01
		cam.fov = 40.0
		root.add_child(cam)
		fotos = [["cabine_neutro", _cabine.bind(0.0, 0.0, -0.17)], ["cabine_toda", _cabine.bind(1.0, 0.0, -0.17)],
			["cabine_re", _cabine.bind(-1.0, 0.0, -0.17)], ["cabine_olhando", _cabine.bind(0.6, -0.42, -0.42)],
			["perto_neutro", _perto.bind(0.0)], ["perto_meia", _perto.bind(0.5)], ["perto_toda", _perto.bind(1.0)],
			["perto_re", _perto.bind(-1.0)], ["fora_hud", _fora.bind(0.6)], ["fora_hud_re", _fora.bind(-0.4)]]
		if OS.get_environment("SO_CABINE") != "":
			fotos = fotos.slice(0, 4)
	if q < 40:
		return false
	if i >= fotos.size():
		print("FIM")
		return true
	var f: Array = fotos[i]
	(f[1] as Callable).call()
	espera += 1
	if espera >= 8:
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, f[0]])
		print("foto ", f[0])
		espera = 0
		i += 1
	return false
