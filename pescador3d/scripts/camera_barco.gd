extends Camera3D
const Teclas = preload("res://scripts/teclas.gd")
## Câmera atrás da popa. Gira em volta do barco mexendo o mouse (v0.7.4: navegando, o mouse fica preso e não precisa
## segurar botão; ver scripts/cursor.gd), com o botão direito arrastando ou com as teclas Z e X,
## aproxima com a roda do mouse, alterna dois enquadramentos com C e volta para trás da popa com V.
## TESTE (15/12): segurar o botão do meio do mouse dá um zoom pequeno (fecha o campo de visão), na cabine e fora;
## soltando, volta. O mouse fica mais lento no zoom, na mesma proporção. (O meio recentralizava; isso ficou no V.)
const ZOOM_FOV := 0.58               # o campo de visão vai a 58% (~1,7x)
var _fov_base: float = 65.0
var _zoom_f: float = 0.0
var alvo: Node3D
var aproximada: bool = false
var distancia: float = 15.5
var altura: float = 7.1
var giro: float = 0.0                 # radianos em volta do barco (0 = atrás da popa)
var elevacao: float = 1.0             # multiplica a altura: menos = rente à água, mais = de cima

const SENSIBILIDADE := 0.006          # radianos por pixel arrastado
const GIRO_TECLA := 1.6               # radianos por segundo com Z e X
const ELEVACAO_MIN := 0.22
const ELEVACAO_MAX := 2.6

var _arrastando: bool = false
# TESTE: pilotar de dentro da cabine (scripts/cabine.gd). C alterna: longe -> perto -> cabine -> longe.
# TESTE (14/12): o jogo começa na cabine (primeira pessoa); resetar() volta para ela.
const Cabine = preload("res://scripts/cabine.gd")
const AndarBarco = preload("res://scripts/andar_barco.gd")
## TESTE (16/12): andar dentro do barco. [T] solta o timão (e pega de volta, perto dele). Andando, W/S/A/D movem o
## pescador e o barco segue na manete, em linha reta. A porta da cabine passa com um piscar escuro.
var andando := false
var _andar = null
var _porta_t := -1.0                   # passando pela porta: 0 a PORTA_TEMPO (−1 = não)
const PORTA_TEMPO := 0.5
var _fade: ColorRect = null
var cabine: bool = true
var cab_giro: float = 0.0             # olhar para os lados (rad, ±100°)
var cab_incl: float = -0.17           # olhar para cima e para baixo (um pouco para baixo: painel e proa no quadro)
const CAB_GIRO_MAX := 2.6              # ±150°: dá para olhar a porta e o fundo da cabine
const CAB_BALANCO := 0.45             # quanto do jogo do barco chega aos olhos (o resto o corpo absorve: não enjoa)
var _cabine_no: Node3D = null
var _estava_dentro: bool = false
var _near_fora: float = 0.2
var mouse_livre: bool = false          # v0.7.4: mouse preso na janela: só mexer já gira a câmera
var _mexeu: float = 0.0
const SENSIBILIDADE_LIVRE := 0.0032

func _ready() -> void:
    alvo = get_node("../Barco")
    _near_fora = near
    _fov_base = fov
    resetar()
    _preparar_cabine.call_deferred()

## A cabine por fora tem as paredes visíveis dos dois lados (barco_usado.gdshader, cull_disabled) e molduras,
## porta e vidros pintados por cima das janelas: de dentro, isso tudo tampava a vista. Pilotando de dentro, o que é
## do barco a menos de 1,75 m dos olhos some (o interior da cabine.gd fica no lugar): no shader do barco por um
## parâmetro global, e nos materiais comuns pelo "distance fade" do Godot.
const RAIO_CASCA := 1.75
var _casca_escondida: bool = false
## TESTE (14/12): a troca de câmera travava (vídeo/relato do Gabriel). Medido (sondas/camera_troca.gd): ligar e
## desligar o "distance fade" muda o shader de cada material do barco e o Godot recompilava tudo a CADA troca
## (entrar ~9x um quadro normal, sair ~2,5x, sempre). Agora o modo fica ligado desde o começo e só as distâncias
## (parâmetros, sem recompilar) mudam: fora, 0 a 1 cm = não some nada.
func _esconder_casca(sim: bool) -> void:
    if sim == _casca_escondida:
        return
    _casca_escondida = sim
    var casca: Array = alvo.get("casca_cabine") if alvo != null and alvo.get("casca_cabine") != null else []
    if not casca.is_empty():
        # v0.9.24 (barco refeito): a casa do leme de fora é uma peça à parte; de dentro ela só faz sombra. O raio de
        # 1,75 m deixava a parede de fora tampar o para-brisa de trás da cabine e apagava a amurada da proa de perto.
        for g in casca:
            if is_instance_valid(g):
                (g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if sim \
                        else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        return
    RenderingServer.global_shader_parameter_set("cabine_raio", RAIO_CASCA if sim else 0.0)
    for mat in _materiais_do_barco(alvo.balanceio):
        _preparar_fade(mat)
        mat.distance_fade_min_distance = RAIO_CASCA if sim else 0.0
        mat.distance_fade_max_distance = RAIO_CASCA + 0.05 if sim else 0.01

func _preparar_fade(mat: BaseMaterial3D) -> void:
    if mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER:
        mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
        mat.distance_fade_min_distance = 0.0
        mat.distance_fade_max_distance = 0.01

## A cabine é montada e os materiais do barco preparados logo ao carregar (na tela inicial), e não na primeira
## troca: montar os modelos e compilar os shaders na hora era a outra metade da travada da 1ª vez.
func _preparar_cabine() -> void:
    if alvo == null or _cabine_no != null:
        return
    _cabine_no = Cabine.new()
    _cabine_no.montar(alvo)
    _cabine_no.position = Cabine.DESLOCAMENTO
    alvo.balanceio.add_child(_cabine_no)
    _cabine_no.visible = true            # visível na tela inicial: os shaders compilam ali, sem ninguém pilotando
    if alvo.get("casca_cabine") != null and not (alvo.casca_cabine as Array).is_empty():
        return                           # v0.9.24: o barco refeito esconde a casa do leme inteira, sem "distance fade"
    for mat in _materiais_do_barco(alvo.balanceio):
        _preparar_fade(mat)

func _materiais_do_barco(no: Node, lista: Array = []) -> Array:
    if no == _cabine_no:
        return lista
    var mi := no as MeshInstance3D
    if mi != null and mi.mesh != null:
        if mi.material_override is BaseMaterial3D and not lista.has(mi.material_override):
            lista.append(mi.material_override)
        for i in mi.mesh.get_surface_count():
            var m = mi.get_surface_override_material(i)
            if m == null:
                m = mi.mesh.surface_get_material(i)
            if m is BaseMaterial3D and not lista.has(m):
                lista.append(m)
    for f in no.get_children():
        _materiais_do_barco(f, lista)
    return lista

func nome_modo() -> String:
    if cabine:
        return "Câmera: dentro da cabine"
    return "Câmera: perto" if aproximada else "Câmera: longe"

## Pescando ou atracado a câmera sai da cabine sozinha (precisa ver a linha e o cais) e volta depois.
func _forcar_fora() -> bool:
    var j = get_parent()
    if j == null or not ("atracado" in j):
        return false
    if j.atracado:
        return true
    return j.pesca != null and j.pesca.estado != j.pesca.Estado.PRONTO

func _processar_cabine(delta: float) -> void:
    if _cabine_no == null:
        _preparar_cabine()
    _cabine_no.visible = true
    _esconder_casca(not andando or _andar.dentro_cabine())      # no convés o casco aparece inteiro
    if Teclas.segurando("camera_esq"):
        cab_giro = _limitar_giro(cab_giro + GIRO_TECLA * delta)
    if Teclas.segurando("camera_dir"):
        cab_giro = _limitar_giro(cab_giro - GIRO_TECLA * delta)
    var olho_local: Vector3 = Cabine.OLHO + Cabine.DESLOCAMENTO
    if andando:
        var jp = get_parent()
        var parado: bool = bool(alvo.get("congelado")) or (jp != null and bool(jp.get("em_pausa")))
        if not parado:                          # v0.9.24: pausado, o pescador também fica parado
            _andar_passo(delta)
        olho_local = _andar.olho_local()
    var bal: Transform3D = alvo.balanceio.global_transform
    var so_rumo := Basis(Vector3.UP, alvo.global_rotation.y)
    var corpo: Basis = so_rumo.slerp(bal.basis.orthonormalized(), CAB_BALANCO)
    global_transform = Transform3D(corpo * Basis(Vector3.UP, cab_giro) * Basis(Vector3.RIGHT, cab_incl), bal * olho_local)
    near = 0.03
    var j = get_parent()
    var noite: float = j.clima.noite() if j != null and j.clima != null else 0.0
    _cabine_no.atualizar(delta, alvo.nos(), alvo.combustivel / maxf(alvo.tanque, 0.01), -alvo.rotation.y,
            clampf(-alvo._giro_atual / 0.6, -1.0, 1.0), noite, (bool(j.luz_interna) and (j.assombro == null or j.assombro.lanterna_acesa())) if j != null else false,
            j.clima.chuva_intensidade() if j != null and j.clima != null and j.clima.has_method("chuva_intensidade") else 0.0,
            bool(j.luz_painel) if j != null else true)
    _cabine_no.manete(float(alvo.get("manete")) if alvo.get("manete") != null else 0.0, delta)   # TESTE (16/12)
    if j != null and j.has_method("profundidade_em"):        # TESTE (15/12): a sonda do painel
        var peixe := 0.0
        if j.cardumes != null and not j.cardumes.ao_alcance(alvo.global_position).is_empty():
            var t: float = Time.get_ticks_msec() * 0.001
            peixe = 0.5 + 0.18 * sin(t * 0.9) + 0.08 * sin(t * 2.3) if fmod(t, 1.7) < 1.2 else 0.0
        _cabine_no.sonda(delta, j.profundidade_em(alvo.global_position), peixe)
    if j != null and j.clima != null:
        j.clima.fator_camera = 1.35

## v0.9.13: a câmera anda em volta do barco pelo ÂNGULO (giro e rumo suavizados), à distância certa. Antes ela
## ia em linha reta até o ponto novo: num giro rápido do mouse cortava por cima/por dentro do barco e a imagem
## pulava entre de lado, de frente e de perto (vídeo do Gabriel, 05/12).
var _rumo_vis: float = 0.0
var _giro_vis: float = 0.0
var _elev_vis: float = 1.0
var _d_vis: float = 15.5
var _centro_vis := Vector3.ZERO

func _rumo_barco() -> float:
    var atras: Vector3 = alvo.global_transform.basis.z
    return atan2(atras.x, atras.z)

func _posicao_desejada() -> Vector3:
    var d := distancia
    var h := altura
    if aproximada:
        d *= 0.63
        h *= 0.74
    var atras := Vector3(sin(_rumo_barco() + giro), 0.0, cos(_rumo_barco() + giro))
    return alvo.global_position + atras * d + Vector3.UP * h * elevacao

func _process(delta: float) -> void:
    if alvo == null:
        return
    # o zoom do botão do meio (lido direto do mouse: se soltar fora da janela não fica preso)
    var quer_zoom: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) and DisplayServer.window_is_focused()
    _zoom_f = lerpf(_zoom_f, 1.0 if quer_zoom else 0.0, 1.0 - exp(-12.0 * delta))
    if _zoom_f < 0.001:
        _zoom_f = 0.0
    fov = _fov_base * lerpf(1.0, ZOOM_FOV, smoothstep(0.0, 1.0, _zoom_f))
    var dentro: bool = cabine and not _forcar_fora()
    if dentro:
        _processar_cabine(delta)
        _estava_dentro = true
        return
    if andando:
        parar_de_andar()
    if _estava_dentro:
        _estava_dentro = false
        near = _near_fora
        if _cabine_no != null:
            _cabine_no.visible = false
        _esconder_casca(false)
        var jj = get_parent()
        if jj != null and jj.clima != null:
            jj.clima.fator_camera = 1.0
        _encaixar()
    elif _cabine_no != null and _cabine_no.visible:
        _cabine_no.visible = false                # vinha da tela inicial (visível só para compilar)
    if Teclas.segurando("camera_esq"):            # v0.9.6: teclas trocáveis
        giro += GIRO_TECLA * delta
    if Teclas.segurando("camera_dir"):
        giro -= GIRO_TECLA * delta
    giro = wrapf(giro, -PI, PI)
    _mexeu = maxf(0.0, _mexeu - delta)
    var fator := 1.0 - exp(-(9.0 if (_arrastando or _mexeu > 0.0) else 3.3) * delta)      # mexendo o mouse, a câmera responde na hora
    var d := distancia * (0.63 if aproximada else 1.0)
    var h := altura * (0.74 if aproximada else 1.0)
    _giro_vis = lerp_angle(_giro_vis, giro, fator)
    _rumo_vis = lerp_angle(_rumo_vis, _rumo_barco(), 1.0 - exp(-3.3 * delta))       # o barco vira: a câmera vem atrás
    _elev_vis = lerpf(_elev_vis, elevacao, fator)
    _d_vis = lerpf(_d_vis, d, 1.0 - exp(-6.0 * delta))
    if _centro_vis.distance_to(alvo.global_position) > 40.0:
        _encaixar()                                # o barco pulou de lugar (atracou, carregou): sem voo de câmera
    _centro_vis = _centro_vis.lerp(alvo.global_position, 1.0 - exp(-12.0 * delta))
    var ang: float = _rumo_vis + _giro_vis
    global_position = _centro_vis + Vector3(sin(ang), 0.0, cos(ang)) * _d_vis + Vector3.UP * h * _elev_vis
    look_at(_centro_vis + Vector3(0.0, 1.35, 0.0), Vector3.UP)

func _input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_RIGHT:
            _arrastando = event.pressed
        elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            var sobre := get_viewport().gui_get_hovered_control()
            if sobre is Range or sobre is BaseButton:                   # roda em cima do menu não mexe na câmera
                return
            var sinal := -1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
            distancia = clampf(distancia + 1.5 * sinal, 8.0, 27.0)
            altura = clampf(altura + 0.5 * sinal, 4.0, 12.5)
    elif event is InputEventMouseMotion and mouse_livre and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        girar(-event.relative.x * SENSIBILIDADE_LIVRE * Teclas.sensibilidade, event.relative.y * 0.0028 * Teclas.sensibilidade * (-1.0 if Teclas.inverter_y else 1.0))
        _mexeu = 0.3
    elif event is InputEventMouseMotion and _arrastando:
        girar(-event.relative.x * SENSIBILIDADE * Teclas.sensibilidade, event.relative.y * 0.006 * Teclas.sensibilidade * (-1.0 if Teclas.inverter_y else 1.0))
    elif event is InputEventKey and event.pressed and not event.echo and Teclas.traduzir(event.physical_keycode) == KEY_V:
        recentrar()

## Gira em volta do barco (radianos) e sobe ou desce a câmera.
func girar(d_giro: float, d_elevacao: float) -> void:
    var lento: float = fov / maxf(_fov_base, 1.0)         # no zoom o mouse anda menos
    d_giro *= lento
    d_elevacao *= lento
    if cabine and not _forcar_fora():
        cab_giro = _limitar_giro(cab_giro + d_giro * 0.8)
        cab_incl = clampf(cab_incl - d_elevacao * 0.9, -0.65, 0.45)
        return
    giro = wrapf(giro + d_giro, -PI, PI)
    elevacao = clampf(elevacao + d_elevacao, ELEVACAO_MIN, ELEVACAO_MAX)

func recentrar() -> void:
    cab_giro = 0.0
    cab_incl = -0.17
    giro = 0.0
    elevacao = 1.0

## Pilotando, o olhar vai até ±150°; andando, gira inteiro.
func _limitar_giro(g: float) -> float:
    return wrapf(g, -PI, PI) if andando else clampf(g, -CAB_GIRO_MAX, CAB_GIRO_MAX)

## [T]: no timão, levanta e anda; andando e perto do timão, volta a pilotar. Devolve um aviso para a tela ("" = nada).
func alternar_timao() -> String:
    if not cabine or _forcar_fora():
        return ""
    if andando:
        if _andar.perto_do_timao():
            parar_de_andar()
            return "Você pegou o timão."
        return "O timão fica na frente da cabine: chegue perto e aperte [T]."
    if _andar == null:
        _andar = AndarBarco.new()
    _andar.levantar()
    andando = true
    _porta_t = -1.0
    alvo.no_timao = false
    return "Você largou o timão: o barco segue na manete, em linha reta. [T] perto do timão volta a pilotar."

func parar_de_andar() -> void:
    andando = false
    _porta_t = -1.0
    if _fade != null:
        _fade.color.a = 0.0
    if alvo != null:
        alvo.no_timao = true
    cab_giro = clampf(wrapf(cab_giro, -PI, PI), -CAB_GIRO_MAX, CAB_GIRO_MAX)

## Um passo do pescador: W/S/A/D (ou o analógico esquerdo) e a porta com o piscar escuro.
func _andar_passo(delta: float) -> void:
    if _porta_t >= 0.0:
        var antes: float = _porta_t
        _porta_t += delta
        if antes < PORTA_TEMPO * 0.5 and _porta_t >= PORTA_TEMPO * 0.5:
            _andar.atravessar_porta()
        var a: float = 1.0 - absf(_porta_t / (PORTA_TEMPO * 0.5) - 1.0)
        _escurecer(clampf(a, 0.0, 1.0))
        if _porta_t >= PORTA_TEMPO:
            _porta_t = -1.0
            _escurecer(0.0)
        _andar.mover(Vector2.ZERO, cab_giro, delta)
        return
    var e := Vector2.ZERO
    if Teclas.segurando("direita"):
        e.x += 1.0
    if Teclas.segurando("esquerda"):
        e.x -= 1.0
    if Teclas.segurando("acelerar"):
        e.y += 1.0
    if Teclas.segurando("re"):
        e.y -= 1.0
    var jx: float = Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
    var jy: float = -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
    if absf(jx) > 0.2:
        e.x += jx
    if absf(jy) > 0.2:
        e.y += jy
    if _andar.mover(e, cab_giro, delta):
        _porta_t = 0.0

func _escurecer(a: float) -> void:
    if _fade == null:
        var camada := CanvasLayer.new()
        camada.layer = 90
        add_child(camada)
        _fade = ColorRect.new()
        _fade.color = Color(0.0, 0.0, 0.0, 0.0)
        _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _fade.set_anchors_preset(Control.PRESET_FULL_RECT)
        camada.add_child(_fade)
    _fade.color.a = a

func alternar() -> void:
    if andando:
        parar_de_andar()
    if cabine:
        cabine = false
        aproximada = false
    elif aproximada:
        cabine = true
        cab_giro = 0.0
        cab_incl = -0.17
    else:
        aproximada = true

func resetar() -> void:
    if andando:
        parar_de_andar()
    cabine = true
    cab_giro = 0.0
    cab_incl = -0.17
    aproximada = false
    distancia = 15.5
    altura = 7.1
    giro = 0.0
    elevacao = 1.0
    _arrastando = false
    _encaixar()

## põe a câmera direto no lugar certo (sem suavizar), mantendo o giro e o zoom escolhidos
func _encaixar() -> void:
    if alvo != null:
        _rumo_vis = _rumo_barco()
        _giro_vis = giro
        _elev_vis = elevacao
        _d_vis = distancia
        _centro_vis = alvo.global_position
        global_position = _posicao_desejada()
        look_at(alvo.global_position + Vector3(0.0, 1.35, 0.0), Vector3.UP)
