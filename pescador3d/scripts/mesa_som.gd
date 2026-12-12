extends CanvasLayer
## Mesa de som (F8, ou o botão no painel de gráficos F10): ajuste da mixagem de ouvido, com o jogo rodando.
## v0.9.16: só no modo de teste (scripts/modo_dev.gd): no jogo lançado, nem a tecla nem o botão aparecem.
##
## Cada controle mexe num número que antes estava fixo no scripts/som.gd (ver MIX_PADRAO lá). Os padrões do painel são
## a mixagem da versão: abrir e não mexer em nada não muda som nenhum. À esquerda ficam os medidores de pico de cada
## canal (mar, vento, chuva, motor e casco, efeitos, música), que é o que diz se algo está estourando ou sumindo.
##
## Botões: ouvir cada efeito avulso na hora, deixar um canal sozinho (Só), calar (Mudo), voltar ao padrão,
## Salvar (user://pescador_mesa.json, o jogo carrega sozinho na próxima vez) e Copiar (manda a mixagem para a conversa,
## para virar o padrão da próxima versão).

const ARQUIVO := "user://pescador_mesa.json"
const LARGURA := 452.0
## Canais com medidor, na ordem em que aparecem.
const CANAIS := ["mar", "vento", "chuva", "barco", "efeitos", "musica"]
## Efeitos que o botão "ouvir" toca. nome do arquivo -> rótulo e dB de referência (o mesmo que o jogo usa).
const PROVAS := [
    ["pesca_lancar", "Lançar a linha", -6.0], ["acerto", "Acerto", -9.0], ["perfeito", "Acerto perfeito", -7.0],
    ["tensao", "Linha tensa", -8.0], ["captura", "Peixe no porão", -8.0], ["estalo", "Linha rompida", -4.0],
    ["aviso", "Aviso (diesel)", -6.0], ["buzina", "Buzina", -3.0], ["sino_bordo", "Sino de bordo", -8.0],
    ["onda", "Onda quebrando", -24.0], ["trovao", "Trovão", -18.0], ["sussurro", "Sussurro", -12.0],
    ["canto", "Canto da Mãe-d'água", -12.0], ["batida", "Batida no casco", -8.0], ["grave", "Grave da Coisa", -12.0],
    ["peixe", "Peixe fisgado", -8.0],
]

## t = tipo (titulo, nota, slider) · k = chave do som.mix · r = rótulo · min/max/p = faixa e passo
## Faixas largas de propósito: a ideia é poder exagerar para ouvir o que cada número faz.
const ESQUEMA := [
    {"t": "titulo", "r": "MAR"},
    {"k": "mar_calmo_db", "t": "slider", "r": "Mar calmo", "min": -40.0, "max": 0.0, "p": 0.5},
    {"k": "mar_agitado_db", "t": "slider", "r": "Mar agitado", "min": -40.0, "max": 0.0, "p": 0.5},
    {"k": "mar_costa_db", "t": "slider", "r": "Acréscimo junto da costa", "min": 0.0, "max": 10.0, "p": 0.1},
    {"k": "mar_respiro_db", "t": "slider", "r": "Respiro (sobe e desce lento)", "min": 0.0, "max": 4.0, "p": 0.1},
    {"k": "mar_bruma_db", "t": "slider", "r": "Abafa na bruma", "min": -12.0, "max": 0.0, "p": 0.5},
    {"k": "bruma_corte_hz", "t": "slider", "r": "Bruma: corte dos agudos (Hz)", "min": 700.0, "max": 8000.0, "p": 100.0},
    {"t": "titulo", "r": "ONDAS NA COSTA"},
    {"k": "onda_longe_db", "t": "slider", "r": "Onda longe", "min": -50.0, "max": -5.0, "p": 0.5},
    {"k": "onda_perto_db", "t": "slider", "r": "Onda perto", "min": -50.0, "max": -5.0, "p": 0.5},
    {"k": "onda_mar_db", "t": "slider", "r": "Acréscimo com o mar grosso", "min": 0.0, "max": 8.0, "p": 0.1},
    {"k": "onda_pausa_min", "t": "slider", "r": "Espera entre ondas: mínima (s)", "min": 2.0, "max": 40.0, "p": 0.5},
    {"k": "onda_pausa_max", "t": "slider", "r": "Espera entre ondas: máxima (s)", "min": 2.0, "max": 60.0, "p": 0.5},
    {"t": "titulo", "r": "MOTOR E CASCO"},
    {"k": "motor_lento_db", "t": "slider", "r": "Motor em marcha lenta", "min": -40.0, "max": 0.0, "p": 0.5},
    {"k": "motor_cheio_db", "t": "slider", "r": "Motor a toda", "min": -40.0, "max": 0.0, "p": 0.5},
    {"k": "motor_tom_lento", "t": "slider", "r": "Tom do motor em lenta", "min": 0.60, "max": 1.20, "p": 0.01},
    {"k": "motor_tom_cheio", "t": "slider", "r": "Tom do motor a toda", "min": 0.80, "max": 1.80, "p": 0.01},
    {"k": "agua_minima_db", "t": "slider", "r": "Água no casco: devagar", "min": -45.0, "max": -5.0, "p": 0.5},
    {"k": "agua_cheia_db", "t": "slider", "r": "Água no casco: a toda", "min": -45.0, "max": -5.0, "p": 0.5},
    {"k": "agua_mar_db", "t": "slider", "r": "Acréscimo com o mar grosso", "min": 0.0, "max": 8.0, "p": 0.1},
    {"t": "titulo", "r": "VENTO (rajadas)"},
    {"k": "vento_calmo_db", "t": "slider", "r": "Rajada com mar calmo", "min": -55.0, "max": -10.0, "p": 0.5},
    {"k": "vento_agitado_db", "t": "slider", "r": "Rajada com mar grosso", "min": -55.0, "max": -10.0, "p": 0.5},
    {"k": "vento_rajada_min", "t": "slider", "r": "Rajada dura: mínimo (s)", "min": 2.0, "max": 20.0, "p": 0.5},
    {"k": "vento_rajada_max", "t": "slider", "r": "Rajada dura: máximo (s)", "min": 2.0, "max": 30.0, "p": 0.5},
    {"k": "vento_pausa_min", "t": "slider", "r": "Descanso: mínimo (s)", "min": 3.0, "max": 90.0, "p": 1.0},
    {"k": "vento_pausa_max", "t": "slider", "r": "Descanso: máximo (s)", "min": 3.0, "max": 120.0, "p": 1.0},
    {"t": "titulo", "r": "CHUVA E TROVÕES"},
    {"k": "chuva_db", "t": "slider", "r": "Chuva no temporal", "min": -45.0, "max": -2.0, "p": 0.5},
    {"k": "trovao_fraco_db", "t": "slider", "r": "Trovão longe", "min": -40.0, "max": -2.0, "p": 0.5},
    {"k": "trovao_forte_db", "t": "slider", "r": "Trovão perto", "min": -40.0, "max": -2.0, "p": 0.5},
    {"k": "trovao_pausa_min", "t": "slider", "r": "Espera: mínima (s)", "min": 5.0, "max": 60.0, "p": 1.0},
    {"k": "trovao_pausa_max", "t": "slider", "r": "Espera: máxima (s)", "min": 5.0, "max": 120.0, "p": 1.0},
    {"t": "titulo", "r": "SINO DA BRUMA"},
    {"k": "sino_fraco_db", "t": "slider", "r": "Sino na bruma fina", "min": -50.0, "max": -8.0, "p": 0.5},
    {"k": "sino_forte_db", "t": "slider", "r": "Sino na bruma fechada", "min": -50.0, "max": -8.0, "p": 0.5},
    {"k": "sino_pausa_min", "t": "slider", "r": "Espera: mínima (s)", "min": 6.0, "max": 90.0, "p": 1.0},
    {"k": "sino_pausa_max", "t": "slider", "r": "Espera: máxima (s)", "min": 6.0, "max": 150.0, "p": 1.0},
    {"t": "titulo", "r": "TRILHA DE FUNDO"},
    {"t": "nota", "r": "A trilha é de propósito baixa e espaçada: entra uns 25 s depois de começar e descansa entre uma vez e outra."},
    {"k": "musica_db", "t": "slider", "r": "Volume da trilha", "min": -40.0, "max": -4.0, "p": 0.5},
    {"k": "musica_pausa_min", "t": "slider", "r": "Descanso: mínimo (s)", "min": 10.0, "max": 300.0, "p": 5.0},
    {"k": "musica_pausa_max", "t": "slider", "r": "Descanso: máximo (s)", "min": 10.0, "max": 480.0, "p": 5.0},
]

var som: Node = null
var _opcoes = null
var _painel: PanelContainer
var _estado: Label
var _ctl: Dictionary = {}
var _medidores: Dictionary = {}       # grupo -> {barra: ProgressBar, valor: Label}
var _so: String = ""                  # canal em "Só" (os outros ficam calados)
var _mudos: Dictionary = {}           # grupo -> bool
var _guardados: Dictionary = {}       # volumes de antes do "Só", para devolver
var _relogio: float = 0.0

func _ready() -> void:
    layer = 27                        # acima do Cinema (26): os dois podem ficar abertos juntos
    _construir()

func preparar(opcoes) -> void:
    _opcoes = opcoes

## Chamado quando o jogo já tem o nó Som.
func configurar(no_som: Node) -> void:
    som = no_som

func esta_aberto() -> bool:
    return _painel != null and _painel.visible

func alternar() -> void:
    if som == null:
        som = get_node_or_null("../../Som")
    _painel.visible = not _painel.visible
    if _painel.visible:
        _sincronizar()
    else:
        _desfazer_so()
        if som != null:
            som.salvar_mix()

func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8 \
            and preload("res://scripts/modo_dev.gd").ligado():       # v0.9.16: só no modo de teste
        alternar()
        get_viewport().set_input_as_handled()

# ------------------------------------------------------------------------------------------------------- medidores

func _process(delta: float) -> void:
    if not esta_aberto() or som == null:
        return
    _relogio += delta
    if _relogio < 0.06:                              # ~16 vezes por segundo: o olho acompanha e não custa nada
        return
    _relogio = 0.0
    for grupo in CANAIS:
        var m: Dictionary = _medidores.get(grupo, {})
        if m.is_empty():
            continue
        var db: float = som.pico_db(grupo)
        var barra: ProgressBar = m["barra"]
        # Queda lenta (como um VU de verdade), subida na hora.
        var mostrar: float = maxf(db, barra.value - 2.5)
        barra.value = clampf(mostrar, -60.0, 6.0)
        var cor := Color(0.55, 0.82, 0.70)
        if mostrar > -3.0:
            cor = Color(0.93, 0.42, 0.35)            # estourando
        elif mostrar > -9.0:
            cor = Color(0.95, 0.80, 0.45)
        barra.modulate = cor
        (m["valor"] as Label).text = ("%.0f" % mostrar) if mostrar > -59.0 else "—"

# ----------------------------------------------------------------------------------------------------- só / mudo

func _aplicar_so() -> void:
    if som == null:
        return
    for grupo in som.GRUPOS:
        if grupo == "geral":
            continue
        var calar: bool = bool(_mudos.get(grupo, false)) or (_so != "" and grupo != _so)
        var i: int = AudioServer.get_bus_index(som.CANAL[grupo])
        if i >= 0:
            AudioServer.set_bus_mute(i, calar or float(som.volumes.get(grupo, 1.0)) <= 0.0)

func _desfazer_so() -> void:
    _so = ""
    _mudos.clear()
    _aplicar_so()
    for k in _ctl:
        if _ctl[k].get("tipo") == "canal":
            (_ctl[k]["so"] as BaseButton).set_pressed_no_signal(false)
            (_ctl[k]["mudo"] as BaseButton).set_pressed_no_signal(false)

# ----------------------------------------------------------------------------------------------------- painel

func _estilo(cor: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = cor
    s.set_corner_radius_all(8)
    return s

func _botao(texto: String) -> Button:
    var b := Button.new()
    b.text = texto
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 13)
    return b

func _dizer(texto: String) -> void:
    if _estado != null:
        _estado.text = texto

static func _formatar(v: float, passo: float) -> String:
    if passo >= 1.0:
        return "%d" % roundi(v)
    if passo >= 0.1:
        return "%.1f" % v
    return "%.2f" % v

func _construir() -> void:
    _painel = PanelContainer.new()
    _painel.anchor_left = 0.0
    _painel.anchor_right = 0.0
    _painel.anchor_top = 0.0
    _painel.anchor_bottom = 1.0
    _painel.offset_left = 12.0
    _painel.offset_right = 12.0 + LARGURA
    _painel.offset_top = 12.0
    _painel.offset_bottom = -12.0
    _painel.mouse_filter = Control.MOUSE_FILTER_STOP
    _painel.add_theme_stylebox_override("panel", _estilo(Color(0.035, 0.09, 0.13, 0.93)))
    _painel.visible = false
    add_child(_painel)
    var margem := MarginContainer.new()
    for lado in ["left", "right", "top", "bottom"]:
        margem.add_theme_constant_override("margin_" + lado, 10)
    _painel.add_child(margem)
    var coluna := VBoxContainer.new()
    coluna.add_theme_constant_override("separation", 6)
    margem.add_child(coluna)
    var titulo := Label.new()
    titulo.text = "MESA DE SOM  [F8]"
    titulo.add_theme_font_size_override("font_size", 20)
    coluna.add_child(titulo)
    var dica := Label.new()
    dica.text = "Ajuste de ouvido, com o jogo rodando. Os padrões são a mixagem desta versão. \"Só\" deixa um canal sozinho; os medidores mostram o pico em dB (vermelho = estourando)."
    dica.add_theme_font_size_override("font_size", 12)
    dica.add_theme_color_override("font_color", Color(0.60, 0.81, 0.82))
    dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    coluna.add_child(dica)
    _construir_medidores(coluna)
    var rolagem := ScrollContainer.new()
    rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
    rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    coluna.add_child(rolagem)
    var lista := VBoxContainer.new()
    lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    lista.add_theme_constant_override("separation", 3)
    rolagem.add_child(lista)
    for it in ESQUEMA:
        _linha(lista, it)
    _construir_provas(lista)
    var acoes := HBoxContainer.new()
    acoes.add_theme_constant_override("separation", 4)
    coluna.add_child(acoes)
    var copiar := _botao("Copiar")
    copiar.tooltip_text = "Copia a mixagem para a área de transferência: cole na conversa para virar o padrão da próxima versão."
    copiar.pressed.connect(func():
        DisplayServer.clipboard_set(_texto_config())
        _dizer("Mixagem copiada: cole (Ctrl+V) na conversa."))
    var salvar := _botao("Salvar")
    salvar.pressed.connect(func():
        if som != null:
            som.salvar_mix()
        _dizer("Salvo em " + ProjectSettings.globalize_path(ARQUIVO)))
    var padrao := _botao("Padrão")
    padrao.tooltip_text = "Volta à mixagem da versão (o arquivo salvo continua até você salvar de novo)."
    padrao.pressed.connect(func():
        if som != null:
            som.mix_padrao()
        _sincronizar()
        _dizer("Mixagem da versão de volta."))
    var fechar := _botao("Fechar")
    fechar.pressed.connect(alternar)
    for b in [copiar, salvar, padrao, fechar]:
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        acoes.add_child(b)
    _estado = Label.new()
    _estado.add_theme_font_size_override("font_size", 12)
    _estado.add_theme_color_override("font_color", Color(0.60, 0.81, 0.82))
    _estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    coluna.add_child(_estado)

func _construir_medidores(pai: Control) -> void:
    var grade := GridContainer.new()
    grade.columns = 4
    grade.add_theme_constant_override("h_separation", 6)
    grade.add_theme_constant_override("v_separation", 2)
    pai.add_child(grade)
    for grupo in CANAIS:
        var rot := Label.new()
        rot.text = String(grupo).capitalize()
        rot.custom_minimum_size = Vector2(74, 0)
        rot.add_theme_font_size_override("font_size", 12)
        grade.add_child(rot)
        var caixa := HBoxContainer.new()
        caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        caixa.add_theme_constant_override("separation", 4)
        grade.add_child(caixa)
        var barra := ProgressBar.new()
        barra.min_value = -60.0
        barra.max_value = 6.0
        barra.value = -60.0
        barra.show_percentage = false
        barra.custom_minimum_size = Vector2(150, 12)
        barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        caixa.add_child(barra)
        var valor := Label.new()
        valor.text = "—"
        valor.custom_minimum_size = Vector2(28, 0)
        valor.add_theme_font_size_override("font_size", 11)
        caixa.add_child(valor)
        _medidores[grupo] = {"barra": barra, "valor": valor}
        var g: String = grupo
        var bso := Button.new()
        bso.text = "Só"
        bso.toggle_mode = true
        bso.focus_mode = Control.FOCUS_NONE
        bso.add_theme_font_size_override("font_size", 11)
        bso.toggled.connect(func(v: bool):
            _so = g if v else ""
            if v:
                for k in _ctl:                        # "Só" é de um canal por vez
                    if _ctl[k].get("tipo") == "canal" and k != "canal_" + g:
                        (_ctl[k]["so"] as BaseButton).set_pressed_no_signal(false)
            _aplicar_so())
        grade.add_child(bso)
        var bmudo := Button.new()
        bmudo.text = "Mudo"
        bmudo.toggle_mode = true
        bmudo.focus_mode = Control.FOCUS_NONE
        bmudo.add_theme_font_size_override("font_size", 11)
        bmudo.toggled.connect(func(v: bool):
            _mudos[g] = v
            _aplicar_so())
        grade.add_child(bmudo)
        _ctl["canal_" + g] = {"tipo": "canal", "so": bso, "mudo": bmudo}

## Botões para ouvir os efeitos avulsos sem precisar provocar a situação no jogo.
func _construir_provas(pai: Control) -> void:
    var t := Label.new()
    t.text = "OUVIR OS EFEITOS"
    t.add_theme_font_size_override("font_size", 13)
    t.add_theme_color_override("font_color", Color(0.95, 0.80, 0.45))
    pai.add_child(t)
    var nota := Label.new()
    nota.text = "Toca no dB que o jogo usa. Aparece em vermelho nos medidores se estourar."
    nota.add_theme_font_size_override("font_size", 11)
    nota.add_theme_color_override("font_color", Color(0.60, 0.81, 0.82))
    nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    pai.add_child(nota)
    var grade := GridContainer.new()
    grade.columns = 2
    grade.add_theme_constant_override("h_separation", 4)
    grade.add_theme_constant_override("v_separation", 3)
    pai.add_child(grade)
    for prova in PROVAS:
        var nome: String = prova[0]
        var db: float = float(prova[2])
        var b := _botao(String(prova[1]))
        b.add_theme_font_size_override("font_size", 11)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(func():
            if som == null:
                return
            som.tocar(nome, db)
            _dizer("%s · %s a %.0f dB" % [prova[1], nome, db]))
        grade.add_child(b)

func _linha(pai: Control, it: Dictionary) -> void:
    var tipo: String = it["t"]
    if tipo == "titulo" or tipo == "nota":
        var t := Label.new()
        t.text = it["r"]
        t.add_theme_font_size_override("font_size", 13 if tipo == "titulo" else 11)
        t.add_theme_color_override("font_color", Color(0.95, 0.80, 0.45) if tipo == "titulo" else Color(0.60, 0.81, 0.82))
        t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        pai.add_child(t)
        return
    var k: String = it["k"]
    var caixa := HBoxContainer.new()
    caixa.add_theme_constant_override("separation", 6)
    pai.add_child(caixa)
    var rot := Label.new()
    rot.text = it["r"]
    rot.custom_minimum_size = Vector2(196, 0)
    rot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    rot.add_theme_font_size_override("font_size", 12)
    caixa.add_child(rot)
    var passo: float = float(it["p"])
    var s := HSlider.new()
    s.min_value = float(it["min"])
    s.max_value = float(it["max"])
    s.step = passo
    s.value = _valor(k)
    s.focus_mode = Control.FOCUS_NONE
    s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    s.custom_minimum_size = Vector2(100, 16)
    caixa.add_child(s)
    var val := Label.new()
    val.custom_minimum_size = Vector2(44, 0)
    val.add_theme_font_size_override("font_size", 12)
    val.text = _formatar(_valor(k), passo)
    caixa.add_child(val)
    s.value_changed.connect(func(v: float):
        val.text = _formatar(v, passo)
        _definir(k, v))
    _ctl[k] = {"no": s, "tipo": "slider", "rotulo": val, "passo": passo}

func _valor(k: String) -> float:
    if som != null and som.mix.has(k):
        return float(som.mix[k])
    if som != null and som.MIX_PADRAO.has(k):
        return float(som.MIX_PADRAO[k])
    return 0.0

## Mexeu num controle: o som.gd lê o dicionário no quadro seguinte, então basta escrever nele.
func _definir(k: String, v: float) -> void:
    if som == null:
        som = get_node_or_null("../../Som")
    if som == null:
        _dizer("O som ainda não está pronto (só funciona dentro do jogo).")
        return
    som.mix[k] = v
    # Pares mínimo/máximo: não deixa o mínimo passar o máximo.
    var pares := {"onda_pausa_min": "onda_pausa_max", "vento_rajada_min": "vento_rajada_max",
            "vento_pausa_min": "vento_pausa_max", "trovao_pausa_min": "trovao_pausa_max",
            "sino_pausa_min": "sino_pausa_max", "musica_pausa_min": "musica_pausa_max"}
    for minimo in pares:
        var maximo: String = pares[minimo]
        if float(som.mix[minimo]) > float(som.mix[maximo]):
            if k == minimo:
                som.mix[maximo] = som.mix[minimo]
                _mostrar(maximo)
            elif k == maximo:
                som.mix[minimo] = som.mix[maximo]
                _mostrar(minimo)

func _mostrar(k: String) -> void:
    if not _ctl.has(k):
        return
    var c: Dictionary = _ctl[k]
    (c["no"] as HSlider).set_value_no_signal(_valor(k))
    (c["rotulo"] as Label).text = _formatar(_valor(k), float(c["passo"]))

func _sincronizar() -> void:
    for k in _ctl:
        if _ctl[k].get("tipo") == "slider":
            _mostrar(k)

func _texto_config() -> String:
    var dados := {"mixagem": som.mix if som != null else {}, "versao_jogo": ProjectSettings.get_setting("application/config/version", "?")}
    return JSON.stringify(dados, "  ")
