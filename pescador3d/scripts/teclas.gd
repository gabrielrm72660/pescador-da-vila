extends RefCounted
## v0.9.6: teclas que o jogador pode trocar (Opções > Controles) e a sensibilidade do mouse.
## O jogo continua escrito com as teclas padrão (KEY_F para pescar etc.): Teclas.traduzir() converte a tecla
## apertada na tecla padrão da ação que o jogador escolheu. Assim o resto do código não muda.
## Fica em user://pescador_controles.json. Teclas fixas (não trocam): Esc, F1–F12, as do cais (1–0, Q, U, R, T).

const ARQUIVO := "user://pescador_controles.json"

## [id, nome mostrado, tecla padrão, grupo]
const ACOES := [
	["acelerar", "Acelerar", KEY_W, "Navegar"],
	["re", "Ré", KEY_S, "Navegar"],
	["esquerda", "Virar à esquerda", KEY_A, "Navegar"],
	["direita", "Virar à direita", KEY_D, "Navegar"],
	["frear", "Frear", KEY_SPACE, "Navegar"],
	["pescar", "Pescar / atracar na ponta do cais", KEY_F, "Pescar"],
	["atracar", "Atracar", KEY_E, "Pescar"],
	["isca", "Trocar isca", KEY_B, "Pescar"],
	["profundidade", "Profundidade", KEY_N, "Pescar"],
	["tecnica", "Técnica de luta", KEY_J, "Pescar"],
	["porao", "Porão", KEY_I, "Painéis"],
	["livro", "Livro do pescador", KEY_TAB, "Painéis"],
	["peixes", "Fichas dos peixes", KEY_P, "Painéis"],
	["mapa", "Carta náutica", KEY_M, "Painéis"],
	["luz", "Luzes de fora (holofotes e convés)", KEY_L, "Barco"],
	["luz_interna", "Luz da cabine", KEY_K, "Barco"],
	["luz_painel", "Luz do painel", KEY_Y, "Barco"],
	["buzina", "Buzina", KEY_H, "Barco"],
	["ancora", "Âncora (lançar / recolher)", KEY_O, "Barco"],
	["timao", "Soltar / pegar o timão (andar no barco)", KEY_T, "Barco"],
	["camera", "Câmera longe / perto / cabine", KEY_C, "Câmera"],
	["camera_esq", "Girar câmera à esquerda", KEY_Z, "Câmera"],
	["camera_dir", "Girar câmera à direita", KEY_X, "Câmera"],
	["camera_centro", "Centralizar câmera", KEY_V, "Câmera"],
]
const PROIBIDAS := [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12,
		KEY_ENTER, KEY_KP_ENTER, KEY_SEMICOLON]

static var _atual: Dictionary = {}       # id -> tecla física escolhida
static var _carregado: bool = false
static var sensibilidade: float = 1.0    # multiplica o giro da câmera com o mouse (0,3 a 3)
static var inverter_y: bool = false      # mouse para cima abaixa a câmera

static func padrao(id: String) -> int:
	for a in ACOES:
		if a[0] == id:
			return int(a[2])
	return KEY_NONE

static func _carregar() -> void:
	if _carregado:
		return
	_carregado = true
	_atual.clear()
	for a in ACOES:
		_atual[a[0]] = int(a[2])
	_botoes = BOTOES_PADRAO.duplicate()
	if not FileAccess.file_exists(ARQUIVO):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO))
	if typeof(d) != TYPE_DICTIONARY:
		return
	var t = d.get("teclas", {})
	if typeof(t) == TYPE_DICTIONARY:
		for id in t:
			if _atual.has(String(id)) and int(t[id]) not in PROIBIDAS and int(t[id]) != KEY_NONE:
				_atual[String(id)] = int(t[id])
	sensibilidade = clampf(float(d.get("sensibilidade", 1.0)), 0.3, 3.0)
	inverter_y = bool(d.get("inverter_y", false))
	var bt = d.get("botoes", {})
	if typeof(bt) == TYPE_DICTIONARY:
		for id in bt:
			var v: int = int(bt[id])
			if _botoes.has(String(id)) and v not in BOTOES_FIXOS:
				_botoes[String(id)] = v

static func salvar() -> void:
	_carregar()
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"teclas": _atual, "botoes": _botoes, "sensibilidade": sensibilidade, "inverter_y": inverter_y}, "  "))

## A tecla que o jogador escolheu para a ação.
static func tecla(id: String) -> int:
	_carregar()
	return int(_atual.get(id, KEY_NONE))

## Troca a tecla de uma ação. Se outra ação já usava essa tecla, as duas trocam entre si. Falso se a tecla é fixa.
static func definir(id: String, k: int) -> bool:
	_carregar()
	if k in PROIBIDAS or k == KEY_NONE or not _atual.has(id):
		return false
	var antiga: int = int(_atual[id])
	for outro in _atual:
		if outro != id and int(_atual[outro]) == k:
			_atual[outro] = antiga
	_atual[id] = k
	salvar()
	_trocas_ok = false
	return true

static func restaurar() -> void:
	_carregar()
	for a in ACOES:
		_atual[a[0]] = int(a[2])
	sensibilidade = 1.0
	inverter_y = false
	salvar()
	_trocas_ok = false

## Tecla apertada -> tecla padrão da ação que ela faz agora. Tecla padrão que o jogador tirou de uma ação (e não
## pôs em outra) não faz mais nada (KEY_NONE). Teclas que não são de ação nenhuma passam como estão.
static func traduzir(k: int) -> int:
	_carregar()
	for a in ACOES:
		if int(_atual[a[0]]) == k:
			return int(a[2])
	for a in ACOES:
		if int(a[2]) == k:
			return KEY_NONE
	return k

## A tecla que hoje faz o que a tecla padrão k fazia (o controle de videogame "aperta" essa).
static func atual_do_padrao(k: int) -> int:
	_carregar()
	for a in ACOES:
		if int(a[2]) == k:
			return int(_atual[a[0]])
	return k

static func segurando(id: String) -> bool:
	return Input.is_physical_key_pressed(tecla(id))

## Nome da tecla no teclado do jogador (ABNT2, US...).
static func nome(k: int) -> String:
	var no_layout: int = DisplayServer.keyboard_get_keycode_from_physical(k)
	var s: String = OS.get_keycode_string(no_layout if no_layout != KEY_NONE else k)
	match k:
		KEY_SPACE: return "Espaço"
		KEY_TAB: return "Tab"
	return s if s != "" else "?"

## v0.9.8: os textos do jogo foram escritos com as teclas padrão ("[F]", "(L)", "aperte F", "W A S D"...). Se o jogador
## trocou alguma, ajustar() troca a letra no texto já traduzido (idioma.gd chama em todo T.t). Sem troca, nada muda.
static var _trocas: Array = []          # [padrão (texto), atual (texto)] das ações trocadas
static var _trocas_ok: bool = false

## v0.9.13: controle de videogame.
## - Com o controle em uso (scripts/controle.gd avisa), as dicas mostram os botões no lugar das teclas.
## - Opções > Controles > Controle de videogame: o jogador escolhe o botão de cada ação (como as teclas).
## Analógicos e gatilhos (leme, motor, girar a câmera) são fixos; B (voltar/fechar) e Start (menu) também.
## Nomes no padrão Xbox (o mapeamento padrão do Godot); -1 = sem botão.
const BOTOES_PADRAO := {"frear": JOY_BUTTON_RIGHT_SHOULDER, "pescar": JOY_BUTTON_A, "atracar": -1,
		"isca": JOY_BUTTON_DPAD_LEFT, "profundidade": JOY_BUTTON_DPAD_RIGHT, "tecnica": JOY_BUTTON_DPAD_DOWN,
		"porao": JOY_BUTTON_X, "livro": JOY_BUTTON_BACK, "peixes": JOY_BUTTON_Y, "mapa": JOY_BUTTON_DPAD_UP,
		"luz": JOY_BUTTON_LEFT_SHOULDER, "buzina": -1, "camera": JOY_BUTTON_LEFT_STICK, "camera_centro": JOY_BUTTON_RIGHT_STICK}
## ações nos analógicos e gatilhos: não se trocam
const EIXOS := {"acelerar": "RT", "re": "LT", "esquerda": "LS ←", "direita": "LS →", "camera_esq": "RS ←", "camera_dir": "RS →"}
const BOTOES_FIXOS := [JOY_BUTTON_B, JOY_BUTTON_START]
const NOMES_BOTAO := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_DPAD_UP: "D-pad ↑", JOY_BUTTON_DPAD_DOWN: "D-pad ↓", JOY_BUTTON_DPAD_LEFT: "D-pad ←", JOY_BUTTON_DPAD_RIGHT: "D-pad →",
		JOY_BUTTON_MISC1: "Share", JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2", JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4"}
static var _botoes: Dictionary = {}       # id -> botão do controle escolhido
static var controle: bool = false

static func nome_botao(b: int) -> String:
	return "—" if b < 0 else String(NOMES_BOTAO.get(b, "#%d" % b))

## O botão que o jogador escolheu para a ação (-1 = nenhum).
static func botao(id: String) -> int:
	_carregar()
	return int(_botoes.get(id, -1))

## A ação ligada a um botão ("" = nenhuma).
static func acao_do_botao(b: int) -> String:
	_carregar()
	for id in _botoes:
		if int(_botoes[id]) == b:
			return String(id)
	return ""

## Troca o botão de uma ação; se outra ação usava esse botão, as duas trocam entre si. Falso se o botão é fixo.
static func definir_botao(id: String, b: int) -> bool:
	_carregar()
	if b in BOTOES_FIXOS or b < 0 or not _botoes.has(id):
		return false
	var antigo: int = int(_botoes[id])
	for outro in _botoes:
		if outro != id and int(_botoes[outro]) == b:
			_botoes[outro] = antigo
	_botoes[id] = b
	salvar()
	_trocas_ok = false
	return true

static func restaurar_botoes() -> void:
	_carregar()
	_botoes = BOTOES_PADRAO.duplicate()
	salvar()
	_trocas_ok = false

static func usar_controle(sim: bool) -> void:
	if controle != sim:
		controle = sim
		_trocas_ok = false

## O nome que a dica mostra para a ação: a tecla escolhida ou, com o controle em uso, o botão.
static func rotulo(id: String) -> String:
	if controle:
		if EIXOS.has(id):
			return String(EIXOS[id])
		if botao(id) >= 0:
			return nome_botao(botao(id))
	return nome(tecla(id))
const _ROTULO_PADRAO := {KEY_SPACE: "ESPAÇO", KEY_TAB: "TAB"}
const _LINHA_INICIO := ["F", "B", "N", "J"]      # "- F lança a linha", "F: atracar": só estas, para não pegar "- A linha"

static func _rotulo_padrao(k: int) -> String:
	return String(_ROTULO_PADRAO.get(k, OS.get_keycode_string(k)))

static func _montar_trocas() -> void:
	_carregar()
	_trocas.clear()
	for a in ACOES:
		var atual: int = int(_atual[a[0]])
		if controle and (EIXOS.has(a[0]) or botao(a[0]) >= 0):
			_trocas.append([_rotulo_padrao(int(a[2])), rotulo(a[0])])
		elif atual != int(a[2]):
			_trocas.append([_rotulo_padrao(int(a[2])), nome(atual)])
	_trocas_ok = true

static var _cache: Dictionary = {}

static func ajustar(texto: String) -> String:
	if not _trocas_ok:
		_montar_trocas()
		_cache.clear()
	if _trocas.is_empty() or texto == "":
		return texto
	if _cache.has(texto):
		return _cache[texto]
	if _cache.size() > 2000:
		_cache.clear()
	var saida: String = _ajustar_sem_cache(texto)
	_cache[texto] = saida
	return saida

static func _ajustar_sem_cache(texto: String) -> String:
	var saida: String = texto
	var mapa: Dictionary = {}
	for t in _trocas:
		mapa[String(t[0]).to_upper()] = String(t[1])
	# W A S D juntos (menu inicial)
	if controle and saida.contains("W A S D"):
		saida = saida.replace("W A S D", "LS RT LT")
	elif saida.contains("W A S D"):
		saida = saida.replace("W A S D", "%s %s %s %s" % [mapa.get("W", "W"), mapa.get("A", "A"), mapa.get("S", "S"), mapa.get("D", "D")])
	var re := RegEx.new()
	# [F]  (L)  [TAB]
	re.compile("([\\[(])([A-Z]{1,6})([\\])])")
	saida = _trocar(re, saida, mapa, 2)
	# (B e N) / (B and N)
	re.compile("\\(([A-Z]) (e|and|y) ([A-Z])\\)")
	for m in re.search_all(saida):
		var a: String = String(mapa.get(m.get_string(1), m.get_string(1)))
		var b: String = String(mapa.get(m.get_string(3), m.get_string(3)))
		saida = saida.replace(m.get_string(), "(%s %s %s)" % [a, m.get_string(2), b])
	# aperte F / aperta F / press F / pulsa F
	re.compile("(?i)\\b(aperte|aperta|apertar|press|pulsa|presiona|aprieta) ([A-Z])\\b")
	for m in re.search_all(saida):
		var k: String = m.get_string(2)
		if mapa.has(k):
			saida = saida.replace(m.get_string(), "%s %s" % [m.get_string(1), mapa[k]])
	# começo de linha: "F: atracar", "- F lança"
	re.compile("(^|\\n|- )([FBNJ])(:| )")
	for m in re.search_all(saida):
		var k2: String = m.get_string(2)
		if mapa.has(k2) and k2 in _LINHA_INICIO:
			saida = saida.replace(m.get_string(), m.get_string(1) + String(mapa[k2]) + m.get_string(3))
	# ESPAÇO / SPACE
	if mapa.has("ESPAÇO"):
		for palavra in ["ESPAÇO", "SPACE", "ESPACIO"]:
			saida = saida.replace(palavra, String(mapa["ESPAÇO"]).to_upper())
	return saida

static func _trocar(re: RegEx, texto: String, mapa: Dictionary, grupo: int) -> String:
	var saida := ""
	var pos := 0
	for m in re.search_all(texto):
		saida += texto.substr(pos, m.get_start() - pos)
		var k: String = m.get_string(grupo)
		saida += m.get_string(1) + String(mapa.get(k, k)) + m.get_string(3)
		pos = m.get_end()
	return saida + texto.substr(pos)

