extends SceneTree
## Sonda (15/12, 2ª): prévia da tela de profundidade deitada como os relógios. Enche o histórico com um fundo de
## exemplo (com peixes), fotografa a vista do piloto, um close de frente e uma vista de lado; depois o raso (alarme).
## Fotos em /tmp/sonda_prev/.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
var cab: Node3D
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func _foto(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/sonda_prev/%s.png" % n)
func _encher(raso: bool) -> void:
	seed(7)
	for i in 96:
		var d: float
		if raso:
			d = lerpf(6.0, 1.9, float(i) / 95.0) + 0.3 * sin(i * 0.4)
		else:
			d = 12.5 - 3.5 * smoothstep(20.0, 60.0, float(i)) + 0.8 * sin(i * 0.23) + 0.4 * sin(i * 0.91)
		cab.sonda(0.21, d, 1.0)
func _vista(nome: String, desloc: Vector3, alvo_extra: Vector3, fov: float) -> void:
	var t: Node3D = cab.get_node("Sonda")
	var b: Basis = t.global_basis
	cam.fov = fov
	cam.global_position = t.global_position + b.x * desloc.x + b.y * desloc.y + b.z * desloc.z
	cam.look_at(t.global_position + alvo_extra, b.y)
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 12:
		jogo.barco.global_position = Vector3(-60.0, 0.0, 40.0)
		jogo.clima.definir_clima(0)
		jogo.clima.hora = 15.0
		jogo.clima.atualizar()
	if q == 20:
		var e := InputEventKey.new()
		e.pressed = true
		e.physical_keycode = KEY_F1
		jogo._unhandled_input(e)
	if q == 40:
		cab = jogo.camera_barco._cabine_no
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		jogo.camera_barco.process_mode = Node.PROCESS_MODE_DISABLED    # sem a leitura real por cima do exemplo
		_encher(false)
	if q == 42:
		_foto("piloto")
		cam = Camera3D.new()
		cam.near = 0.01
		root.add_child(cam)
		cam.current = true
	if q == 43:
		_vista("frente", Vector3(0, -0.02, 0.24), Vector3.ZERO, 40.0)
	if q == 45:
		_foto("frente")
		var bc: Basis = cab.global_basis
		var t: Node3D = cab.get_node("Sonda")
		cam.fov = 50.0
		cam.global_position = t.global_position - bc.x * 0.34 + bc.y * 0.03 + bc.z * 0.06
		cam.look_at(t.global_position + bc.x * 0.20 - bc.y * 0.02, bc.y)
	if q == 47:
		_foto("lado")
		_encher(true)
		_vista("frente", Vector3(0, -0.02, 0.24), Vector3.ZERO, 40.0)
	if q == 49:
		_foto("raso_a")
	if q == 54:
		_foto("raso_b")
		return true
	return false
