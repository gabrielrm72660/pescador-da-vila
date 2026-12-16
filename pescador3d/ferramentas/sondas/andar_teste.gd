extends SceneTree
## Sonda (16/12): testa o andar no barco (T, W/A/S/D, porta, convés e volta ao timão) com teclas de verdade.
## Sem tela: godot --headless --fixed-fps 10 --script res://ferramentas/sondas/andar_teste.gd
## Com SO_FOTOS=1 e tela (xvfb), grava fotos em /tmp/andar/.
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var cb: Node
var q := 0
var passo := 0
var espera := 0
var erros := 0
var fotos := false

func _initialize() -> void:
	S.apagar()
	fotos = OS.get_environment("SO_FOTOS") != ""
	DirAccess.make_dir_recursive_absolute("/tmp/andar")
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _tecla(k: int, apertada: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = apertada
	Input.parse_input_event(ev)

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _ok(rot: String, cond: bool) -> void:
	var a = cb._andar
	print("%s %s | andando=%s no_timao=%s pos=%s olho=%.2f manete=%.2f vel=%.2f leme=%.2f" % ["OK  " if cond else "FALHOU", rot,
		cb.andando, jogo.barco.no_timao, (a.pos if a != null else Vector2.INF), (a.olho if a != null else 0.0),
		jogo.barco.manete, jogo.barco.velocidade, jogo.barco.leme])
	if not cond:
		erros += 1

func _foto(nome: String) -> void:
	if fotos:
		root.get_viewport().get_texture().get_image().save_png("/tmp/andar/%s.png" % nome)

## Cada passo: [função que faz algo, quadros a esperar depois]
func _roteiro(n: int) -> int:
	var a = cb._andar
	match n:
		0:
			jogo.barco.manete = 0.5
			_tecla(KEY_T, true)
			return 1
		1:
			_tecla(KEY_T, false)
			return 20
		2:
			_ok("T: largou o timão", cb.andando and not jogo.barco.no_timao)
			_foto("1_levantou")
			cb.cab_giro = 0.0
			_tecla(KEY_W, true)                # anda para a proa até o painel
			return 30
		3:
			_tecla(KEY_W, false)
			_ok("W para a frente: para no painel (z > -1,25) e a manete não mexe", a.pos.y > -1.25 and absf(jogo.barco.manete - 0.5) < 0.01)
			_foto("2_no_painel")
			a.pos = Vector2(-0.36, 0.05)       # perto da porta, olhando para a popa
			cb.cab_giro = PI
			_tecla(KEY_W, true)
			return 25
		4:
			_tecla(KEY_W, false)
			_ok("passou pela porta: está no convés", not a.dentro_cabine() and a.pos.y > 0.29)
			return 10
		5:
			_foto("3_saiu_porta")
			a.pos = Vector2(0.6, 0.7)
			cb.cab_giro = PI
			_tecla(KEY_W, true)                # pelo lado de boreste até o meio do convés
			return 14
		6:
			_tecla(KEY_W, false)
			_ok("andou pelo convés (z > 1,9), olho no alto", a.pos.y > 1.9 and a.olho > 1.9)
			_foto("4_conves_popa")
			cb.cab_giro = 0.0
			return 10
		7:
			_foto("5_conves_olhando_cabine")
			_tecla(KEY_T, true)
			return 1
		8:
			_tecla(KEY_T, false)
			_ok("T longe do timão: continua andando", cb.andando)
			a.pos = Vector2(0.05, -0.80)
			return 3
		9:
			_tecla(KEY_T, true)
			return 1
		10:
			_tecla(KEY_T, false)
			return 5
		11:
			_ok("T perto do timão: volta a pilotar", not cb.andando and jogo.barco.no_timao)
			_tecla(KEY_A, true)
			return 10
		12:
			_tecla(KEY_A, false)
			_ok("A no timão volta a virar o leme", true)
			return 2
	return -1

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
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
	if q < 45:
		return false
	if espera > 0:
		espera -= 1
		return false
	var e: int = _roteiro(passo)
	if e < 0:
		print("FIM erros=%d" % erros)
		return true
	passo += 1
	espera = e
	return false
