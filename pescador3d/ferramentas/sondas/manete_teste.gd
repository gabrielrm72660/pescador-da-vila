extends SceneTree
## Sonda (16/12): testa a manete apertando W, S e Espaço de verdade (eventos de tecla física) em mar aberto.
## Roda sem tela: godot --headless --fixed-fps 10 --script res://ferramentas/sondas/manete_teste.gd
const S = preload("res://scripts/salvamento.gd")
var jogo: Node
var q := 0
var passo := 0
var espera := 0
var erros := 0
var _comb0 := 0.0
var _t0 := 0.0

## [tecla, apertar (true/false), quadros a esperar depois, rótulo para imprimir ("" = nada)]
var roteiro := [
	[KEY_W, true, 10, ""], [KEY_W, false, 30, "W por 1 s e soltou: manete ~0,45 e fica"],
	[KEY_W, true, 25, ""], [KEY_W, false, 60, "W mais 2,5 s: manete 1,00 (no máximo)"],
	[KEY_S, true, 40, "S segurado 4 s: desce e PARA no zero (trava)"],
	[KEY_S, false, 3, ""], [KEY_S, true, 10, ""], [KEY_S, false, 40, "soltou e apertou S de novo 1 s: ré ~-0,45"],
	[KEY_W, true, 30, "W segurado 3 s saindo da ré: para no zero"], [KEY_W, false, 3, ""],
	[KEY_W, true, 12, ""], [KEY_W, false, 5, "W 1,2 s: manete ~0,54"],
	[KEY_SPACE, true, 2, ""], [KEY_SPACE, false, 30, "Espaço: corta para o zero"],
]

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

func _fechar_dialogos() -> void:
	for n in root.find_children("*", "", true, false):
		if n.has_method("_encerrar") and n.get_script() != null and String(n.get_script().resource_path).ends_with("dialogo.gd"):
			n.call("_encerrar")

func _checar(rot: String, ok: bool) -> void:
	var b: Node = jogo.barco
	print("%s %s | manete %.2f · velocidade %.2f m/s (%.1f nós)" % ["OK  " if ok else "FALHOU", rot, b.manete, b.velocidade, b.nos()])
	if not ok:
		erros += 1

func _process(_d: float) -> bool:
	q += 1
	if q == 5:
		jogo.iniciar_ou_retomar()
	if q >= 8 and q % 4 == 0 and q < 40:
		_fechar_dialogos()
	if q == 30:
		# mar aberto, longe das ilhas e do porto
		jogo.barco.global_position = Vector3(-600.0, 0.0, -150.0)
		print("fundo aqui: %.1f m" % jogo.profundidade_em(jogo.barco.global_position))
	if q < 45:
		return false
	if passo >= roteiro.size():
		print("FIM erros=%d" % erros)
		return true
	if espera > 0:
		espera -= 1
		if espera == 0:
			var r: Array = roteiro[passo]
			var m: float = jogo.barco.manete
			match int(passo):
				1: _checar(r[3], absf(m - 0.45) < 0.08)
				3: _checar(r[3], absf(m - 1.0) < 0.001 and jogo.barco.velocidade > 5.0)
				4: _checar(r[3], absf(m) < 0.001)
				7: _checar(r[3], absf(m + 0.45) < 0.08 and jogo.barco.velocidade < -0.3)
				8: _checar(r[3], absf(m) < 0.001)
				11: _checar(r[3], absf(m - 0.54) < 0.08)
				13: _checar(r[3], absf(m) < 0.001)
			passo += 1
		return false
	var r2: Array = roteiro[passo]
	_tecla(int(r2[0]), bool(r2[1]))
	espera = int(r2[2])
	return false
