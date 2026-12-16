extends SceneTree
## Sonda (v0.9.24): o ESC só congela o jogo. Com a manete em 60%, pausa por 3 s: velocidade, posição, manete e
## diesel não mudam; ao voltar o barco segue na mesma marcha. Andando na cabine, pausado o pescador não anda.
## Sem tela: godot --headless --fixed-fps 10 --script res://ferramentas/sondas/pausa_teste.gd
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var erros := 0
var v0 := 0.0
var p0 := Vector3.ZERO
var d0 := 0.0
var a0 := Vector2.ZERO

func _initialize() -> void:
	S.apagar()
	jogo = (load("res://cenas/Jogo.tscn") as PackedScene).instantiate()
	root.add_child(jogo)

func _tecla(k: int, apertada: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.keycode = k
	ev.pressed = apertada
	Input.parse_input_event(ev)

func _ok(rot: String, cond: bool, info: String) -> void:
	print("%s %s | %s" % ["OK  " if cond else "FALHOU", rot, info])
	if not cond:
		erros += 1

func _process(_d: float) -> bool:
	q += 1
	var b = jogo.barco
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		for n in root.find_children("*", "", true, false):
			if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
				n.call("_encerrar")
	if q == 30:
		b.global_position = Vector3(-600.0, 0.0, -150.0)
	if q == 45:
		b.manete = 0.6
	if q == 120:                                   # 7,5 s depois: embalado
		v0 = b.velocidade
		p0 = b.global_position
		d0 = b.combustivel
		_ok("embalado antes da pausa", v0 > 2.0, "vel=%.2f m/s" % v0)
		_tecla(KEY_ESCAPE, true)
	if q == 121:
		_tecla(KEY_ESCAPE, false)
	if q == 150:                                   # 3 s pausado
		_ok("ESC pausou", jogo.em_pausa and b.congelado, "em_pausa=%s congelado=%s" % [jogo.em_pausa, b.congelado])
		_ok("pausado: velocidade igual", absf(b.velocidade - v0) < 0.01, "vel %.3f -> %.3f" % [v0, b.velocidade])
		_ok("pausado: barco no mesmo lugar", b.global_position.distance_to(p0) < 0.05, "andou %.3f m" % b.global_position.distance_to(p0))
		_ok("pausado: manete e diesel iguais", absf(b.manete - 0.6) < 0.001 and absf(b.combustivel - d0) < 0.001, "manete=%.2f diesel %.3f -> %.3f" % [b.manete, d0, b.combustivel])
		_tecla(KEY_ESCAPE, true)
	if q == 151:
		_tecla(KEY_ESCAPE, false)
	if q == 165:                                   # 1,5 s depois de voltar
		_ok("voltou: segue na mesma marcha", not jogo.em_pausa and not b.congelado and b.velocidade > v0 - 0.3 and b.global_position.distance_to(p0) > 1.5,
				"vel=%.2f andou %.2f m" % [b.velocidade, b.global_position.distance_to(p0)])
		_tecla(KEY_T, true)                        # solta o timão e anda
	if q == 166:
		_tecla(KEY_T, false)
	if q == 180:
		_tecla(KEY_ESCAPE, true)
	if q == 181:
		_tecla(KEY_ESCAPE, false)
	if q == 185:
		var cb = jogo.camera_barco
		_ok("andando antes da pausa", cb.andando, "andando=%s" % cb.andando)
		if cb._andar != null:
			a0 = cb._andar.pos
		cb.cab_giro = PI * 0.5
		_tecla(KEY_W, true)
	if q == 205:
		_tecla(KEY_W, false)
		var cb2 = jogo.camera_barco
		_ok("pausado: W não anda", cb2._andar != null and cb2._andar.pos.distance_to(a0) < 0.01, "pos %s -> %s" % [a0, cb2._andar.pos if cb2._andar != null else Vector2.INF])
		_tecla(KEY_ESCAPE, true)
	if q == 206:
		_tecla(KEY_ESCAPE, false)
	if q == 215:
		print("FIM erros=%d" % erros)
		return true
	return false
