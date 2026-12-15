extends SceneTree
## Sonda (15/12): a cabine sem a bússola e o velocímetro do HUD, a sonda de profundidade, as teclas novas
## (L, K, Y, F1, F5–F8) e as Opções avançadas em inglês. Fotos em /tmp/v15/.
const S = preload("res://scripts/salvamento.gd")
const Cabine = preload("res://scripts/cabine.gd")
const Idioma = preload("res://scripts/idioma.gd")
var jogo: Node
var q := 0
var cam: Camera3D
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func _tecla(k: int) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.physical_keycode = k
	e.keycode = k
	jogo._unhandled_input(e)
	print("tecla ", OS.get_keycode_string(k), " -> ", jogo.interface.hud.aviso_texto)
func _foto(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/v15/%s.png" % n)
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 12:
		# raso perto da ilha principal (o fundo sobe e desce na tela da sonda)
		jogo.barco.global_position = Vector3(-60.0, 0.0, 40.0)
		jogo.clima.hora = 10.5
		jogo.clima.definir_clima(1)
		jogo.clima.atualizar()
		print("profundidade aqui: %.1f m" % jogo.profundidade_em(jogo.barco.global_position))
	if q > 14 and q < 90:
		jogo.barco.velocidade = 3.0                   # anda devagar para o perfil mudar
	if q == 90:
		print("cabine: ", jogo.camera_barco.cabine, " hud.na_cabine: ", jogo.interface.hud.na_cabine)
		_foto("piloto_hud")
	if q == 92:
		for k in [KEY_L, KEY_K, KEY_Y, KEY_L, KEY_K, KEY_Y]:
			_tecla(k)
		print("luzes: fora %s dentro %s painel %s | luz_ligada %s" % [jogo.luz_externa, jogo.luz_interna, jogo.luz_painel, jogo.luz_ligada])
		for k in [KEY_F1, KEY_F1, KEY_F6, KEY_F8, KEY_F7, KEY_F7, KEY_F8]:
			_tecla(k)
		jogo.barco.global_position = Vector3(-200.0, 0.0, -400.0)
		_tecla(KEY_F5)
		print("vultos: ", jogo.fantasmas._vultos.size(), " clima: ", jogo.clima.modo_clima)
		jogo.barco.global_position = Vector3(-60.0, 0.0, 40.0)
	if q == 95:
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		cam = Camera3D.new()
		cam.near = 0.01
		cam.fov = 40
		root.add_child(cam)
	if q >= 96 and q < 102 and cam != null:
		var s: float = Cabine.PAINEL_ESCALA
		var c: Vector3 = Cabine.PAINEL_POS + Vector3(-0.280, 0.400, 0.027) * s
		var bal: Transform3D = jogo.barco.balanceio.global_transform
		cam.current = true
		cam.global_position = bal * (Cabine.DESLOCAMENTO + c + Vector3(0.0, 0.04, 0.20))
		cam.look_at(bal * (Cabine.DESLOCAMENTO + c), bal.basis.y)
	if q == 101:
		_foto("sonda")
		jogo.camera_barco.current = true
	if q == 104:
		Idioma.lingua = "en"
		jogo.graficos.abrir_avancado()
	if q == 110:
		_foto("avancado_en")
		Idioma.lingua = "pt"
		return true
	return false
