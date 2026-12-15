extends SceneTree
## Sonda: luzes do barco. Começa de dia, vira noite (o automático acende), depois [L] três vezes.
## Fotos em /tmp/previas_luz/: fora e cabine em cada estágio.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam
var fotos := []
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
func _estado(r: String) -> void:
	print(r, " | hora %.1f escuro %.2f auto %s fora %s dentro %s painel %s | sinal %.2f holo %.2f int %.2f | luz_barco %.2f" % [jogo.clima.hora, jogo.clima.escuridao(), jogo.luzes_auto, jogo.luz_externa, jogo.luz_interna, jogo.luz_painel, jogo._forca_sinal, jogo._forca_holo, jogo._forca_int, jogo.luz_barco.light_energy])
func _foto(n: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("/tmp/previas_luz/%s.png" % n)
func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 60:
		_fechar_dialogos()
	if q == 12:
		cam = jogo.camera_barco
		jogo.barco.global_position = Vector3(-150.0, 0.0, -80.0)
		jogo.barco.rotation.y = deg_to_rad(200.0)
		for c in root.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		if jogo.assombro != null:
			jogo.assombro.set_process(false)
		_estado("dia")
	if q == 20:
		jogo.clima.hora = 21.0
		jogo.clima.atualizar()
	if q == 40:
		_estado("noite (auto)")
	var seq := [[50, "fora"], [60, "cabine"], [70, "L"], [80, "fora"], [90, "cabine"], [100, "L"], [110, "fora"], [120, "cabine"], [130, "L"], [140, "fora"], [150, "cabine"]]
	for s in seq:
		if q == s[0]:
			if s[1] == "L":
				jogo.alternar_luz()
			else:
				cam.cabine = s[1] == "cabine"
				if s[1] == "fora":
					cam.giro = 2.4
					cam.elevacao = 0.7
		if q == s[0] + 8 and s[1] != "L":
			var e: int = int(jogo.luz_externa) + 2 * int(jogo.luz_interna)
			_estado("%s e%d" % [s[1], e])
			_foto("e%d_%s" % [e, s[1]])
	if q == 160:
		jogo.clima.hora = 7.5
		jogo.clima.atualizar()
	if q == 175:
		_estado("amanheceu")
		return true
	return false
