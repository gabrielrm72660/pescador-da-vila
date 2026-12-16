extends SceneTree
## Sonda (16/12): fotos andando no barco, de pontos fixos (coordenadas do Balanceio: x boreste, z popa), para conferir
## a casca da cabine (para-brisa, proa) e a saída da porta. Com tela: xvfb-run ... --script res://ferramentas/sondas/cabine_fotos.gd
## Grava em /tmp/cabine_fotos/<nome>.png
const S = preload("res://scripts/salvamento.gd")
## [nome, x, z, giro (0 = proa, PI = popa), inclinação (negativo = olha para baixo)]
const PONTOS := [
	["a_timao_pe", 0.0, -0.95, 0.0, -0.05],
	["b_meio", -0.30, -0.45, 0.0, -0.05],
	["c_porta_proa", -0.36, -0.05, 0.0, -0.05],
	["d_boreste_proa", 0.25, -0.10, 0.0, -0.05],
	["e_vidro_perto", -0.25, -1.30, 0.15, -0.20],
	["f_porta_popa", -0.36, -0.05, PI, -0.35],
	["g_fora_popa", -0.36, 0.61, PI, -0.45],
	["h_fora_bombordo", -0.36, 0.61, PI * 0.75, -0.35],
	["i_capa", -0.20, -0.55, PI * 0.62, -0.10],
	["j_conves_proa", -0.45, 2.35, 0.25, -0.25],
	["k_lampiao", -0.15, -0.05, -PI * 0.15, 0.05],
]
var jogo: Node
var cb: Node
var q := 0
var i := 0
var t0 := 0

func _initialize() -> void:
	S.apagar()
	t0 = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute("/tmp/cabine_fotos")
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _tecla(k: int, apertada: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = apertada
	Input.parse_input_event(ev)

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		for n in root.find_children("*", "", true, false):
			if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
				n.call("_encerrar")
	if q == 12:
		for c in root.find_children("*", "CanvasLayer", true, false):
			if c.layer < 80:
				(c as CanvasLayer).visible = false
		jogo.clima.hora = 10.5
		jogo.clima.definir_clima(1)
		jogo.clima.atualizar()
		cb = jogo.camera_barco
		for t in 3:
			if cb.cabine:
				break
			cb.alternar()
	if q == 30:
		jogo.barco.global_position = Vector3(-600.0, 0.0, -150.0)
	if q == 45:
		_tecla(KEY_T, true)
	if q == 46:
		_tecla(KEY_T, false)
	if q < 60:
		return false
	var k := q - 60
	var p_i := k / 6
	if p_i == PONTOS.size():                 # por fim, de fora (3ª pessoa): a casa do leme tem que aparecer inteira
		if k % 6 == 0:
			cb.alternar()
		if k % 6 == 5:
			root.get_viewport().get_texture().get_image().save_png("/tmp/cabine_fotos/z_fora.png")
			print("foto z_fora cabine=%s casca=%s" % [cb.cabine, cb._casca_escondida])
		return false
	if p_i > PONTOS.size():
		print("FIM fotos=%d em %d s" % [PONTOS.size() + 1, (Time.get_ticks_msec() - t0) / 1000])
		return true
	var p: Array = PONTOS[p_i]
	if cb._andar == null:
		print("ERRO: não está andando")
		return true
	cb._andar.pos = Vector2(p[1], p[2])
	cb.cab_giro = p[3]
	cb.cab_incl = p[4]
	if k % 6 == 5:
		root.get_viewport().get_texture().get_image().save_png("/tmp/cabine_fotos/%s.png" % p[0])
		print("foto %s pos=%s olho=%.2f casca=%s" % [p[0], cb._andar.pos, cb._andar.olho, cb._casca_escondida])
	return false
