extends SceneTree
## Sonda (15/12): a Agulha — rochedo (Tripo), naufrágio (Tripo) e farolete de perigo isolado. Fotos de longe (de São
## Pedro), de perto, à noite (com o lampejo aceso) e na bruma; e a colisão (o casco bate nos três).
## Fotos em /tmp/agulha/<PREFIXO>_*.png.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var vistas: Array = []
var pre := "a"
func _initialize() -> void:
	S.apagar()
	if OS.get_environment("PREFIXO") != "":
		pre = OS.get_environment("PREFIXO")
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func cam(pos: Vector3, alvo: Vector3, fov: float) -> void:
	var c: Camera3D = jogo.camera_barco
	c.process_mode = Node.PROCESS_MODE_DISABLED
	c.fov = fov
	c.far = 4000.0
	c.global_position = pos
	c.look_at(alvo, Vector3.UP)
func foto(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/agulha/%s_%s.png" % [pre, n])
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	var r = jogo.recifes
	var rec := Vector2(-925.0, 335.0)
	var ilheu := Vector2(-975.0, 280.0)
	if q == 10:
		jogo.barco.global_position = Vector3(-1060.0, 0.0, 240.0)
		jogo.clima.definir_clima(0)
		jogo.clima.hora = 16.0
		jogo.clima.atualizar()
		jogo.interface.esconder_hud = true
		var e := InputEventKey.new()
		e.pressed = true
		e.physical_keycode = KEY_F1
		jogo._unhandled_input(e)
	if q == 30:
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED
		print("rochedo em ", r.pos_rochedo, " naufragio em ", r.pos_naufragio, " obstaculos ", r.obstaculos.size())
		for p in [r.pos_rochedo, r.pos_naufragio, rec, r.pos_naufragio + Vector2(0, 30)]:
			print("bloqueado em ", p, ": ", jogo.bloqueado_terra(Vector3(p.x, 0, p.y)), "  fundo ", snappedf(jogo.altura_terra(Vector3(p.x, 0, p.y)), 0.1))
		var cr := Vector3(r.pos_rochedo.x, 6.0, r.pos_rochedo.y)
		var cn := Vector3(r.pos_naufragio.x, 1.5, r.pos_naufragio.y)
		var meio := Vector3((ilheu.x + rec.x) * 0.5, 5.0, (ilheu.y + rec.y) * 0.5)
		vistas = [
			[Vector3(-1170.0, 6.0, 150.0), meio, 30.0, "de_sao_pedro", 16.0],
			[meio + Vector3(-60, 14, 90), meio, 50.0, "conjunto", 16.0],
			[cr + Vector3(-55, 3, -30), cr + Vector3(0, 2, 0), 50.0, "rochedo", 16.0],
			[cn + Vector3(28, 6, 26), cn, 50.0, "naufragio", 16.0],
			[Vector3(rec.x + 40, 4.0, rec.y + 18), Vector3(rec.x, 4.5, rec.y), 45.0, "farolete", 16.0],
			[Vector3(rec.x + 55, 6.0, rec.y + 30), Vector3(rec.x - 10, 5.0, rec.y - 5), 50.0, "noite", 21.5],
			[Vector3(rec.x + 70, 6.0, rec.y + 45), Vector3(rec.x - 20, 5.0, rec.y - 15), 50.0, "bruma", 22.0],
		]
	if q >= 32:
		var i: int = (q - 32) / 14
		if i >= vistas.size():
			return true
		var v: Array = vistas[i]
		if (q - 32) % 14 == 0:
			jogo.clima.definir_clima(5 if v[3] == "bruma" else 0)
			if v[3] == "bruma":
				jogo.clima.bruma = 1.0
			jogo.clima.hora = v[4]
			jogo.clima.atualizar()
			cam(v[0], v[1], v[2])
		if (q - 32) % 14 == 13:
			if v[3] in ["noite", "bruma"]:
				var b = jogo.boias
				b._tempo = 5.0 * ceil(b._tempo / 5.0) + 0.2         # no meio do 1º lampejo
				b._acumulado = 1.0
				b._process(0.0)
			foto(v[3])
	return false
