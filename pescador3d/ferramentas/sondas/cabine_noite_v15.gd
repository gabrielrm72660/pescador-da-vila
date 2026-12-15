extends SceneTree
## Sonda (15/12): à noite na cabine, o automático acende fora/dentro/painel; Y apaga o painel; K apaga a cabine.
const S = preload("res://scripts/salvamento.gd")
const Idioma = preload("res://scripts/idioma.gd")
var jogo: Node
var q := 0
func _initialize() -> void:
	S.apagar()
	Idioma.lingua = "en"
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
		jogo.barco.global_position = Vector3(-60.0, 0.0, 40.0)
		jogo.clima.definir_clima(0)
		jogo.clima.hora = 21.5
		jogo.clima.atualizar()
	if q == 20:
		_tecla(KEY_F1)                                   # dispensa o tutorial (tira a caixa da frente)
	if q == 60:
		print("noite: fora %s dentro %s painel %s" % [jogo.luz_externa, jogo.luz_interna, jogo.luz_painel])
		_foto("noite_tudo_aceso")
	if q == 61:
		_tecla(KEY_Y)
	if q == 75:
		_foto("noite_sem_painel")
		_tecla(KEY_Y)
		_tecla(KEY_K)
	if q == 90:
		_foto("noite_so_painel")
		Idioma.lingua = "pt"
		return true
	return false
