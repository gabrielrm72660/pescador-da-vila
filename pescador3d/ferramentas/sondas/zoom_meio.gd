extends SceneTree
## Sonda (15/12, 3ª): o zoom do botão do meio (segura = fecha o campo de visão, solta = volta) e um close da bússola
## inclinada no máximo. Fotos em /tmp/bussola/.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func _meio(apertado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_MIDDLE
	e.pressed = apertado
	e.button_mask = MOUSE_BUTTON_MASK_MIDDLE if apertado else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func _foto(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/bussola/%s.png" % n)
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
	if q == 38:
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		print("foco: ", DisplayServer.window_is_focused(), " fov: ", jogo.camera_barco.fov)
		_foto("zoom_0")
		_meio(true)
	if q == 40:
		print("meio apertado: ", Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE), " fov: %.1f" % jogo.camera_barco.fov)
	if q == 50:
		print("depois de 1 s segurando, fov: %.1f" % jogo.camera_barco.fov)
		_foto("zoom_1")
		_meio(false)
	if q == 60:
		print("1 s depois de soltar, fov: %.1f" % jogo.camera_barco.fov)
		jogo.barco.balanceio.rotation = Vector3(0.25, 0.0, -0.25)
	if q == 85:
		var t: Node3D = jogo.camera_barco._cabine_no.get_node("Relogio1")
		var cam := Camera3D.new()
		cam.near = 0.01
		cam.fov = 35.0
		root.add_child(cam)
		cam.current = true
		var b: Basis = t.global_basis
		cam.global_position = t.global_position + b.z * 0.30 - b.y * 0.10
		cam.look_at(t.global_position, b.y)
	if q == 88:
		_foto("close_inclinada")
		return true
	return false
