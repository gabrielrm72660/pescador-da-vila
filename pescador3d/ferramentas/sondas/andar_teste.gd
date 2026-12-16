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

## Segura uma tecla de andar com o olhar num rumo até "cond" valer (ou estourar o tempo).
var _seg_t := 0
func _andar_ate(giro: float, cond: Callable, max_q: int) -> int:
	cb.cab_giro = giro
	if _seg_t == 1:                      # o olhar vira um quadro antes de apertar o W
		_tecla(KEY_W, true)
	_seg_t += 1
	if cond.call() or _seg_t >= max_q:
		_tecla(KEY_W, false)
		var ok: bool = cond.call()
		_seg_t = 0
		return 1 if ok else -2
	return 0

## Cada passo: devolve quadros a esperar (0 = repetir o passo no próximo quadro, -1 = fim, -2 = falhou o trecho).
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
			_ok("T: largou o timão, de pé num ponto livre, olho na janela (1,26-1,78)", cb.andando and not jogo.barco.no_timao and a.livre(a.pos) and a.olho > 1.40 and a.olho < 1.75)
			_foto("1_levantou")
			return 1
		3:   # vira para bombordo e anda até o corredor da porta
			return _checar_trecho("anda até x <= -0,36 (bombordo)", _andar_ate(PI * 0.5, func(): return a.pos.x <= -0.34, 80))
		4:   # vira para a popa e anda até passar a porta
			return _checar_trecho("anda para a popa e passa a porta", _andar_ate(PI, func(): return not a.dentro_cabine() and a.pos.y > 0.45, 120))
		5:
			_foto("2_saiu_porta")
			_ok("no convés, olho na altura certa (~1,52)", absf(a.olho - 1.52) < 0.08)
			return 1
		6:   # v0.9.24: a rede e o rolo saíram da frente da porta: dali dá para ir reto até o meio do convés
			return _checar_trecho("sai da porta e anda RETO até o meio do convés (z > 2,0)", _andar_ate(PI, func(): return a.pos.y > 2.0, 120))
		7:   # volta reto até a frente da porta
			return _checar_trecho("volta reto até a frente da porta", _andar_ate(0.0, func(): return a.pos.y < 0.78, 120))
		8:   # encosta na borda de bombordo
			return _checar_trecho("vai para a borda de bombordo", _andar_ate(PI * 0.5, func(): return a.pos.x <= -0.66, 60))
		9:   # desce pela borda até o meio do convés
			return _checar_trecho("anda pela borda até o meio do convés (z > 2,0)", _andar_ate(PI, func(): return a.pos.y > 2.0, 120))
		10:
			_foto("3_conves")
			return 1
		11:  # volta pela borda até a altura da porta
			return _checar_trecho("volta pela borda", _andar_ate(0.0, func(): return a.pos.y < 0.62, 120))
		12:  # para o meio da porta
			return _checar_trecho("chega na frente da porta", _andar_ate(-PI * 0.5, func(): return a.pos.x >= -0.40, 60))
		13:  # passa a porta e entra na cabine
			return _checar_trecho("volta e entra na cabine", _andar_ate(0.0, func(): return a.dentro_cabine() and a.pos.y < -0.6, 200))
		14:  # vira para boreste até perto do timão
			return _checar_trecho("chega perto do timão", _andar_ate(-PI * 0.5, func(): return a.perto_do_timao(), 60))
		15:
			_tecla(KEY_T, true)
			return 1
		16:
			_tecla(KEY_T, false)
			return 5
		17:
			_ok("T perto do timão: volta a pilotar; manete intacta", not cb.andando and jogo.barco.no_timao and absf(jogo.barco.manete - 0.5) < 0.01)
			return 2
	return -1

func _checar_trecho(rot: String, r: int) -> int:
	if r == 0:
		return 0
	_ok(rot, r == 1)
	return 3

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
	if e == 0:
		return false
	passo += 1
	espera = e
	return false
