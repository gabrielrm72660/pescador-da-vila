extends SceneTree
## Sonda (15/12, 3ª): a bússola com o barco no balanço máximo (proa e bombordo/boreste), vista do piloto e de perto.
## A rosa não pode sumir em nenhuma posição. Fotos em /tmp/bussola/.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var cam: Camera3D
const POSES := [["parado", 0.0, 0.0], ["proa_sobe", -0.25, 0.0], ["proa_desce", 0.25, 0.0], ["bombordo", 0.0, 0.25], ["boreste", 0.0, -0.25], ["diagonal", 0.25, -0.25]]
func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)
func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")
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
		jogo.barco.process_mode = Node.PROCESS_MODE_DISABLED     # o balanço fica onde a sonda pôr
	if q >= 40:
		var i: int = (q - 40) / 30
		if i >= POSES.size():
			return true
		var p: Array = POSES[i]
		jogo.barco.balanceio.rotation = Vector3(p[1], 0.0, p[2])
		if (q - 40) % 30 == 29:
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("/tmp/bussola/%d_%s.png" % [i, p[0]])
			var cab = jogo.camera_barco._cabine_no
			print(p[0], " incl ", cab._rosa_incl)
	return false
