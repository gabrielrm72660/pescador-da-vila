extends SceneTree
## Sonda: mede quanto cada parte da troca de câmera (fora <-> cabine) custa em tempo de quadro.
## MODO=partes: separa montar a cabine, desenhar a cabine e esconder a casca. MODO=jogo: só alterna como o jogador.
const S = preload("res://scripts/salvamento.gd")
const Cabine = preload("res://scripts/cabine.gd")
var jogo: Node
var q := 0
var t_ant := 0
var marcas := {}
var tempos: Array = []
var cam

func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _marca(nome: String) -> void:
	marcas[q] = nome

func _process(_d: float) -> bool:
	var agora := Time.get_ticks_usec()
	var dt := (agora - t_ant) / 1000.0
	t_ant = agora
	q += 1
	if q > 40:
		tempos.append([q, dt, marcas.get(q - 1, "")])
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 12:
		jogo.barco.global_position = Vector3(-150.0, 0.0, -80.0)
		cam = jogo.camera_barco
	var modo := OS.get_environment("MODO")
	if modo == "partes":
		match q:
			60:
				var t0 := Time.get_ticks_usec()
				cam._cabine_no = Cabine.new()
				cam._cabine_no.montar(jogo.barco)
				cam._cabine_no.position = Cabine.DESLOCAMENTO
				cam._cabine_no.visible = false
				jogo.barco.balanceio.add_child(cam._cabine_no)
				print("montar cabine (CPU): %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
				_marca("montou cabine")
			75:
				cam._cabine_no.visible = true
				_marca("cabine visivel (fora)")
			90:
				var t0 := Time.get_ticks_usec()
				cam._esconder_casca(true)
				print("esconder casca (CPU): %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
				_marca("casca escondida 1")
			105:
				cam._esconder_casca(false)
				_marca("casca mostrada 1")
			120:
				cam._esconder_casca(true)
				_marca("casca escondida 2")
			135:
				cam._esconder_casca(false)
				_marca("casca mostrada 2")
			150:
				cam.cabine = true
				_marca("entrou cabine")
			165:
				cam.cabine = false
				_marca("saiu cabine")
	else:
		if q == 41:
			print("começou na cabine: ", cam.cabine)
		if q >= 60 and q <= 160 and q % 20 == 0:
			cam.cabine = not cam.cabine
			_marca("entrou" if cam.cabine else "saiu")
	if q >= 180:
		for t in tempos:
			if t[1] > 150.0 or t[2] != "":
				print("q%d %7.1f ms %s" % [t[0], t[1], t[2]])
		var soma := 0.0
		for t in tempos:
			soma += t[1]
		print("media: %.1f ms" % (soma / tempos.size()))
		return true
	return false
