extends CanvasLayer
## v0.9.7: os primeiros 10 minutos. Enquanto as duas primeiras missões não terminam (pescar 3 peixes e vender),
## um cartão no alto da tela ensina um passo por vez e só avança quando o jogador faz o que ele pede:
## sair do cais, achar o cardume no radar, reduzir, lançar, acertar o anel, pegar os 3, voltar, atracar e vender.
## As teclas aparecem como o jogador escolheu em Opções > Controles (scripts/teclas.gd).
## Some sozinho depois da venda e não volta (fica marcado em user://pescador.cfg).

const T = preload("res://scripts/idioma.gd")
const Teclas = preload("res://scripts/teclas.gd")
const ARQ := "user://pescador.cfg"

enum { SAIR, ACHAR, REDUZIR, LANCAR, ANEL, MAIS, VOLTAR, ATRACAR, VENDER, FIM }

var jogo: Node
var passo: int = SAIR
var _inicio: Vector3 = Vector3.ZERO
var _cartao: PanelContainer
var _texto: Label
var _contador: Label
var _alfa: float = 0.0
var _desligado: bool = false
var _pegou_um: bool = false
var _manual: bool = false            # TESTE (15/12): religado pelo F1 depois das missões: conta os próprios peixes
var _manual_peixes: int = 0

func construir(jogo_: Node) -> void:
	jogo = jogo_
	name = "Tutorial"
	layer = 8
	var cfg := ConfigFile.new()
	if cfg.load(ARQ) == OK and bool(cfg.get_value("geral", "tutorial_feito", false)):
		_desligado = true
	_cartao = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.02, 0.07, 0.10, 0.82)
	st.border_color = Color(0.93, 0.80, 0.45, 0.85)
	st.border_width_bottom = 2
	st.corner_radius_top_left = 10
	st.corner_radius_top_right = 10
	st.corner_radius_bottom_left = 10
	st.corner_radius_bottom_right = 10
	st.content_margin_left = 22.0
	st.content_margin_right = 22.0
	st.content_margin_top = 10.0
	st.content_margin_bottom = 12.0
	_cartao.add_theme_stylebox_override("panel", st)
	_cartao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartao.anchor_left = 0.5
	_cartao.anchor_right = 0.5
	_cartao.offset_left = -330.0
	_cartao.offset_right = 330.0
	_cartao.offset_top = 92.0
	_cartao.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_cartao)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_cartao.add_child(col)
	_contador = Label.new()
	_contador.add_theme_font_size_override("font_size", 14)
	_contador.add_theme_color_override("font_color", Color(0.93, 0.80, 0.45))
	col.add_child(_contador)
	_texto = Label.new()
	_texto.add_theme_font_size_override("font_size", 21)
	_texto.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.custom_minimum_size = Vector2(616, 0)
	col.add_child(_texto)
	_cartao.modulate.a = 0.0

## Começo de um jogo novo: volta ao primeiro passo (se o tutorial ainda não foi feito).
func comecar() -> void:
	passo = SAIR
	_pegou_um = false
	_inicio = jogo.barco.global_position

func _k(id: String) -> String:
	return "[" + Teclas.rotulo(id) + "]"        # v0.9.13: com o controle, o botão

func _frase() -> String:
	match passo:
		SAIR:
			return T.t("Saia do cais: %s sobe a manete (ela fica onde você soltar), %s e %s viram, %s desce a manete.") % [_k("acelerar"), _k("esquerda"), _k("direita"), _k("re")]
		ACHAR:
			return T.t("No radar, no canto da tela, os peixinhos são cardumes. Vá até o mais perto.")
		REDUZIR:
			return T.t("Chegou no cardume. Reduza: acima de 2 nós o peixe foge. Desça a manete com %s ou corte com %s.") % [_k("re"), _k("frear")]
		LANCAR:
			return T.t("Aperte %s para lançar a linha.") % _k("pescar")
		ANEL:
			return T.t("Um ponteiro gira no anel: aperte %s quando ele passar na faixa verde. O miolo dourado vale o dobro.") % _k("pescar")
		MAIS:
			return T.t("Fisgou! O Jacinto pediu três peixes: pesque mais (%d/3).") % mini(_manual_peixes if _manual else int(jogo.missoes.progresso), 3)
		VOLTAR:
			return T.t("Hora de vender. Siga a âncora no radar até a ponta do cais, devagar.")
		ATRACAR:
			return T.t("Na ponta do cais, abaixo de 5 nós, aperte %s para atracar.") % _k("pescar")
		VENDER:
			return T.t("Aperte [1] ou clique em Vender para vender os peixes. Depois é com você!")
	return ""

func _process(delta: float) -> void:
	if jogo == null or _desligado:
		_cartao.visible = false
		return
	var mostrar: bool = bool(jogo.iniciado) and not bool(jogo.em_pausa) and not jogo.interface.dialogo_ativo() \
			and not jogo.interface.caderno_aberto() and not jogo.interface.final_ativo
	if not _manual and int(jogo.missoes.indice) >= 2:        # já vendeu: acabou o tutorial
		_concluir()
		return
	if _manual and passo == VENDER and jogo.porao != null and float(jogo.porao.peso_total()) <= 0.01:
		_concluir()                                          # religado: vendeu de novo, acabou
		return
	_avancar()
	_alfa = move_toward(_alfa, 1.0 if mostrar and passo != FIM else 0.0, delta * 3.0)
	_cartao.modulate.a = _alfa
	_cartao.visible = _alfa > 0.01
	if _cartao.visible:
		_texto.text = _frase()
		_contador.text = T.t("Primeiros passos  ·  %d de %d") % [passo + 1, FIM]

func _avancar() -> void:
	var b: Node3D = jogo.barco
	var pesca: Node = jogo.pesca
	var cardumes: Node = jogo.cardumes
	var indice: int = int(jogo.missoes.indice)
	# a primeira missão (3 peixes) já terminou: o resto é voltar e vender
	if (not _manual and (indice >= 1 or int(jogo.missoes.progresso) >= 3)) or (_manual and _manual_peixes >= 3):
		if bool(jogo.atracado):
			passo = VENDER
		elif jogo.ilha != null and jogo.ilha.pode_atracar(b.global_position):
			passo = ATRACAR
		else:
			passo = VOLTAR
		return
	if bool(jogo.atracado):
		passo = SAIR
		return
	if pesca.estado == pesca.Estado.PUXANDO:
		passo = ANEL
		return
	if _pegou_um or (not _manual and int(jogo.missoes.progresso) > 0):
		passo = MAIS
		return
	if passo == SAIR:
		if _inicio == Vector3.ZERO:
			_inicio = b.global_position
		if b.global_position.distance_to(_inicio) > 35.0 or float(b.nos()) > 4.0:
			passo = ACHAR
		return
	var perto: bool = cardumes != null and not cardumes.ao_alcance(b.global_position).is_empty()
	if not perto:
		passo = ACHAR
	elif absf(float(b.velocidade)) > float(pesca.VELOCIDADE_MAXIMA_PESCA):
		passo = REDUZIR
	else:
		passo = LANCAR

## Chamado por jogo.gd quando um peixe sobe.
func pescou() -> void:
	_pegou_um = true
	_manual_peixes += 1

## TESTE (15/12): F1 dispensa o tutorial ou o traz de volta (do começo: sair do cais, pescar 3, vender).
func alternar() -> String:
	if not _desligado:
		_concluir()
		return T.t("Tutorial dispensado. [F1] traz de volta.")
	_desligado = false
	_manual = int(jogo.missoes.indice) >= 2
	_manual_peixes = 0
	comecar()
	var cfg := ConfigFile.new()
	cfg.load(ARQ)
	cfg.set_value("geral", "tutorial_feito", false)
	cfg.save(ARQ)
	return T.t("Tutorial ligado de novo. [F1] dispensa.")

func _concluir() -> void:
	if _desligado:
		return
	_desligado = true
	_cartao.visible = false
	var cfg := ConfigFile.new()
	cfg.load(ARQ)
	cfg.set_value("geral", "tutorial_feito", true)
	cfg.save(ARQ)

## Novo jogo depois de reiniciar: o tutorial só volta se nunca foi concluído.
func reiniciar() -> void:
	comecar()
