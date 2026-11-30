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
	["luz", "Lanterna", KEY_L, "Barco"],
	["buzina", "Buzina", KEY_H, "Barco"],
	["camera", "Câmera perto / longe", KEY_C, "Câmera"],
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

static func salvar() -> void:
	_carregar()
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"teclas": _atual, "sensibilidade": sensibilidade, "inverter_y": inverter_y}, "  "))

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
	return true

static func restaurar() -> void:
	_carregar()
	for a in ACOES:
		_atual[a[0]] = int(a[2])
	sensibilidade = 1.0
	inverter_y = false
	salvar()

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
