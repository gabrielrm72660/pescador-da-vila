extends Node3D
## Estrela d'Alva (antes PE-3476): navegação com inércia lateral, resposta ao swell e amortecimento do casco.
## O modelo GLB original veio com Z para cima e eixo longitudinal X.
## A cena o gira para Y-cima e proa voltada a -Z.

@export var velocidade_maxima: float = 5.7  # m/s ≈ 11 nós
@export var velocidade_re: float = 1.65
@export var aceleracao: float = 1.15
@export var desaceleracao: float = 0.90
@export var giro_maximo: float = 0.38  # radianos por segundo
@export var estabilidade: float = 1.0     # 1.0 original; diminui com estabilizadores
@export var tanque: float = 60.0               # litros de diesel
@export var consumo_maximo: float = 0.085      # litros por segundo a todo o motor (60 L = ~12 min)
@export var consumo_parado: float = 0.004      # motor em marcha lenta
@export var velocidade_reserva: float = 1.0    # m/s (~2 nós) sem combustível: só o resto de embalo e a corrente

signal encalhou                                # bateu na costa ou no cais
signal bateu_em_barco(intensidade: float)      # outro barco bateu no seu (0..1)
signal bateu_em_boia(intensidade: float)       # v0.5.12: o casco bateu numa boia (0..1)
signal combustivel_baixo                       # passou para menos de 20%
signal combustivel_acabou
const Teclas = preload("res://scripts/teclas.gd")
const VELOCIDADE_PORTO: float = 2.57          # m/s = 5 nós: o mínimo que o raso do porto deixa andar
signal casco_avariado(perda: float, motivo: String)   # motivo: "tempestade", "costa" ou "barco"; perda em pontos de 0..100

## Saúde do casco (0 a 100). Tempestade desgasta devagar; batidas na costa e em outros barcos tiram mais.
## Abaixo de 50 o barco perde força; em 0 ele faz água e só se arrasta, até ser consertado no cais.
const DANO_TEMPESTADE := 0.085         # pontos por segundo no auge do temporal em mar aberto (2 min de temporal: ~6 perto das ilhas, ~10 longe)
var saude: float = 100.0
var _dano_acumulado: float = 0.0

var combustivel: float = 60.0
var _avisou_baixo: bool = false
var _recarga_batida: float = 0.0

var ativo: bool = false
var velocidade: float = 0.0
var distancia_percorrida: float = 0.0
var tempo_animacao: float = 0.0
var leme: float = 0.0
var _giro_atual: float = 0.0
var _velocidade_vertical: float = 0.0
var _velocidade_arfagem: float = 0.0
var _velocidade_adernamento: float = 0.0
var _ultimo_nivel_onda: float = 0.0
var _deriva_lateral: float = 0.0
var _impacto_proa: float = 0.0
var _acelerador_suave: float = 0.0
var impacto_proa: float = 0.0 # 0..1; usado na espuma da proa e nos respingos
var puxao_leme: float = 0.0   # v0.8.7: o canto da Mãe-d'água puxa o leme (-1..1), somado ao do jogador
var engasgo: float = 1.0      # v0.8.7: o motor engasga (multiplica a força; 1 = normal)

@onready var balanceio: Node3D = $Balanceio
@onready var oceano: Node = get_node_or_null("../Oceano")
@onready var respingo: CPUParticles3D = get_node_or_null("Respingo")
var _respingo_boreste: CPUParticles3D
var _respingo_bombordo: CPUParticles3D

const MEIO_COMPRIMENTO: float = 3.2   # m do centro até onde se mede a onda na proa e na popa
const MEIA_BOCA: float = 1.2          # m do centro até cada bordo

var obstaculo: Node = null                     # quem sabe onde há terra (a ilha); precisa de bloqueado(pos)
var helice: Node3D
var pa_leme: Node3D

func _ready() -> void:
    # v0.9.14: o barco roda antes de todo mundo, para que o mar (espuma, esteira), o jogo e a câmera leiam, no mesmo
    # quadro, a posição já desenhada (interpolada) e não a do passo da física — senão a espuma tremia fora do casco
    process_priority = -100
    process_physics_priority = -100
    var casco := find_child("Casco", true, false) as MeshInstance3D      # v0.7.8: Pesqueiro de Alto-Mar
    if casco != null:
        BarcoVisual.reformar(casco)
    _refinar_materiais(self)
    BarcoVisual.equipar(balanceio)
    _radar = balanceio.find_child("Radar", true, false) as Node3D
    for n in balanceio.find_children("Holofote", "SpotLight3D", true, false):
        _holofotes.append(n)
    helice = find_child("Helice", true, false) as Node3D      # peças soltas do modelo
    pa_leme = find_child("Leme", true, false) as Node3D
    if respingo != null:
        # As emissões nascem na altura e inclinação efetivas do casco, não no pivô de navegação.
        respingo.reparent(balanceio, false)
        # Espuma separada nos bordos: acompanha o balanço da proa e não fica presa no centro.
        _respingo_boreste = _criar_respingos_bordo("RespingoBoreste", 1.0)
        _respingo_bombordo = _criar_respingos_bordo("RespingoBombordo", -1.0)

var _radar: Node3D
var _holofotes: Array = []

## v0.7.9: os dois holofotes do teto acendem junto com a lanterna do barco (forca 0 a 1; jogo.gd).
func definir_holofotes(forca: float) -> void:
    for h in _holofotes:
        (h as SpotLight3D).light_energy = 7.0 * forca
        (h as SpotLight3D).visible = forca > 0.01
    if not _holofotes.is_empty():
        var lente: StandardMaterial3D = _holofotes[0].get_meta("lente")
        lente.emission_energy_multiplier = 3.0 * forca

## v0.9.13: o barco anda na física (60 por segundo) e a tela desenha 90-140 quadros no PC bom: sem misturar, o
## casco andava aos saltos e, com a câmera de lado, a imagem "tremia" (vídeo do Gabriel, 05/12). Agora, entre dois
## passos da física, o barco é desenhado no meio do caminho (fração do Engine); a simulação continua exata.
var _tf_antes := Transform3D()
var _tf_sim := Transform3D()
var _tf_mostrado := Transform3D()
var _suave_ok := false

func _process(delta: float) -> void:
    if _suave_ok:
        if not global_transform.is_equal_approx(_tf_mostrado):
            # alguém de fora moveu o barco (atracar, carregar, sonda): aceita na hora, sem arrastar
            _tf_sim = global_transform
            _tf_antes = global_transform
        global_transform = _tf_antes.interpolate_with(_tf_sim, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))
        _tf_mostrado = global_transform
    if _radar != null:
        _radar.rotate_y(delta * 2.4)            # uma volta a cada ~2,6 s, como um radar de pesqueiro

func _criar_respingos_bordo(nome: String, sinal: float) -> CPUParticles3D:
    var efeito := respingo.duplicate() as CPUParticles3D
    efeito.name = nome
    efeito.position = Vector3(sinal * 1.0, 0.0, -3.1)
    efeito.amount = 24
    efeito.lifetime = 0.55
    efeito.emitting = false
    efeito.emission_box_extents = Vector3(0.22, 0.07, 0.65)
    efeito.direction = Vector3(sinal * 0.9, 0.65, 0.22).normalized()
    efeito.spread = 28.0
    efeito.initial_velocity_min = 0.95
    efeito.initial_velocity_max = 2.7
    balanceio.add_child(efeito)
    return efeito

## v0.5.7: o barco do jogador é um pesqueiro USADO. As peças com textura ganham shaders/barco_usado.gdshader por cima da
## pintura do modelo (desbotado, lascas, ferrugem escorrendo, limo na linha d'água, sal). Vidro, luzes e bandeira ficam
## como estão (só o vidro escurece um pouco). A placa de nome vira "Estrela d'Alva".
const SHADER_USADO := preload("res://shaders/barco_usado.gdshader")
const BarcoVisual := preload("res://scripts/barco_visual.gd")
const PLACA_NOME := "res://assets/barco/altomar/nome_claro.png"
const TIPO_DESGASTE := {
    "casco_vermelho": 0, "casco_branco": 0, "pintura_azul": 0, "pintura_creme": 0, "pintura_laranja": 0, "pintura_amarela": 0,
    "pintura_vermelha": 0, "madeira_escura": 1, "conves": 1, "metal": 2, "preto": 2, "corda": 3, "rede": 3, "lona": 3,
    "plastico_branco": 4, "plastico_azul": 4, "boia_laranja": 4}
@export var desgaste: float = BarcoVisual.DESGASTE   # 0 = barco novo, 1 = usado (v0.7.8: Alto-Mar, bem cuidado)

func _refinar_materiais(no: Node) -> void:
    for filho in no.get_children():
        _refinar_materiais(filho)
    var malha := no as MeshInstance3D
    if malha == null or malha.mesh == null:
        return
    for i in malha.mesh.get_surface_count():
        var original := malha.mesh.surface_get_material(i) as BaseMaterial3D
        if original == null:
            continue
        var nome: String = original.resource_name
        if TIPO_DESGASTE.has(nome) and desgaste > 0.0:
            var sm := ShaderMaterial.new()
            sm.shader = SHADER_USADO
            sm.set_shader_parameter("cor", original.albedo_color)
            sm.set_shader_parameter("tem_textura", original.albedo_texture != null)
            if original.albedo_texture != null:
                sm.set_shader_parameter("tex_albedo", original.albedo_texture)
            sm.set_shader_parameter("tem_normal", original.normal_enabled and original.normal_texture != null)
            if original.normal_texture != null:
                sm.set_shader_parameter("tex_normal", original.normal_texture)
            var nova: Array = BarcoVisual.pintura(nome)
            if not nova.is_empty():                                   # v0.7.8: texturas do Alto-Mar
                sm.set_shader_parameter("cor", nova[2])
                sm.set_shader_parameter("tem_textura", true)
                sm.set_shader_parameter("tex_albedo", nova[0])
                sm.set_shader_parameter("tem_normal", nova[1] != null)
                if nova[1] != null:
                    sm.set_shader_parameter("tex_normal", nova[1])
            sm.set_shader_parameter("tipo", float(TIPO_DESGASTE[nome]))
            sm.set_shader_parameter("desgaste", desgaste)
            sm.set_shader_parameter("semente", float(i) * 1.37)
            malha.set_surface_override_material(i, sm)
            continue
        var mat: BaseMaterial3D = original.duplicate()
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED      # v0.7.6: peças de face única (ver barco_usado.gdshader)
        mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
        mat.roughness = 0.96                       # tinta fosca, como pintura
        mat.metallic_specular = 0.12
        mat.normal_scale = 0.6
        mat.rim_enabled = true
        mat.rim = 0.12
        mat.rim_tint = 0.55
        if nome == "matricula" and ResourceLoader.exists(PLACA_NOME):
            mat.albedo_texture = load(PLACA_NOME)
        elif nome == "vidro":
            mat.albedo_color = mat.albedo_color.darkened(0.25 * desgaste)      # vidro encardido de sal
            mat.roughness = 0.6
        malha.set_surface_override_material(i, mat)

func _physics_process(delta: float) -> void:
    # volta ao estado simulado (o _process desenhou no meio do caminho); se alguém mudou o barco de lugar por fora
    # (atracar, carregar, vulto da bruma), vale a posição nova, sem arrastar do lugar antigo
    if _suave_ok:
        if not global_transform.is_equal_approx(_tf_mostrado):
            _tf_sim = global_transform
            _tf_antes = global_transform
        global_transform = _tf_sim
    _tf_antes = global_transform
    _fisica_passo(delta)
    _tf_sim = global_transform
    _tf_mostrado = global_transform
    _suave_ok = true

func _fisica_passo(delta: float) -> void:
    tempo_animacao += delta
    _recarga_batida = maxf(0.0, _recarga_batida - delta)
    if ativo:
        # v0.7.0: ações próprias (setas, analógico esquerdo e gatilhos do controle; ver scripts/controle.gd)
        var acelerador: float = Input.get_action_strength("barco_acelerar") if InputMap.has_action("barco_acelerar") else Input.get_action_strength("ui_up")
        var re: float = Input.get_action_strength("barco_re") if InputMap.has_action("barco_re") else Input.get_action_strength("ui_down")
        # Teclas físicas são independentes do layout do teclado (W/S).
        if Teclas.segurando("acelerar"):           # v0.9.6: teclas trocáveis (scripts/teclas.gd)
            acelerador = 1.0
        if Teclas.segurando("re"):
            re = 1.0

        var meta_velocidade: float = 0.0
        if acelerador > 0.0:
            meta_velocidade = velocidade_maxima
        elif re > 0.0:
            meta_velocidade = -velocidade_re
        # combustível: gasta conforme o motor trabalha; vazio, o barco só se arrasta
        var esforco: float = absf(meta_velocidade) / velocidade_maxima
        if combustivel > 0.0:
            combustivel = maxf(0.0, combustivel - (consumo_parado + consumo_maximo * pow(esforco, 1.4)) * delta)
            if combustivel <= 0.0:
                combustivel_acabou.emit()
            elif not _avisou_baixo and combustivel < tanque * 0.2:
                _avisou_baixo = true
                combustivel_baixo.emit()
        else:
            meta_velocidade = clampf(meta_velocidade, -velocidade_reserva * 0.6, velocidade_reserva)
        # casco avariado: perde força abaixo de 50; arrombado (0), só se arrasta
        if saude <= 0.0:
            meta_velocidade = clampf(meta_velocidade, -velocidade_reserva * 0.6, velocidade_reserva)
        else:
            meta_velocidade *= fator_avaria()
        meta_velocidade *= engasgo
        # tempestade: as ondas castigam o casco aos poucos (menos com estabilizadores e em águas abrigadas)
        if oceano != null and float(oceano.tempestade_nivel) > 0.05:
            var exposto: float = lerpf(0.45, 1.0, clampf(oceano.intensidade_em(global_position) / 0.6, 0.0, 1.0))
            _dano_acumulado += DANO_TEMPESTADE * pow(float(oceano.tempestade_nivel), 1.5) * exposto * lerpf(1.0, estabilidade, 0.7) * delta
            if _dano_acumulado >= 1.0:
                danificar(_dano_acumulado, "tempestade")
                _dano_acumulado = 0.0
        # Aproximação de recifes e praias reduz a velocidade admissível para evitar encalhe.
        if obstaculo != null and obstaculo.has_method("altura_terra"):
            var fundo: float = float(obstaculo.altura_terra(global_position))
            var profundidade_atual: float = maxf(0.0, -fundo)
            if profundidade_atual < 5.0 and meta_velocidade > 0.0:
                # v0.5.8: no raso do porto (depois da boia) o barco ainda anda a 5 nós; antes caía para ~3
                var teto: float = lerpf(VELOCIDADE_PORTO, velocidade_maxima, clampf(inverse_lerp(0.9, 5.0, profundidade_atual), 0.0, 1.0))
                meta_velocidade = minf(meta_velocidade, teto)
        var taxa: float = aceleracao if meta_velocidade != 0.0 else desaceleracao
        if Teclas.segurando("frear"):
            meta_velocidade = 0.0
            taxa = 4.2
        # Um motor diesel ganha torque progressivamente. Evita que o barco
        # salte de 0 para 12-14 nós em poucos segundos após a partida.
        var comando_motor: float = 1.0 if (acelerador > 0.0 or re > 0.0) else 0.0
        _acelerador_suave = move_toward(_acelerador_suave, comando_motor, (0.85 if comando_motor > 0.0 else 1.8) * delta)
        if meta_velocidade != 0.0 and not Teclas.segurando("frear"):
            taxa *= lerpf(0.35, 1.0, _acelerador_suave)
        # A água impõe resistência gradativa (maior com mar de proa/agitado).
        var resistencia_mar: float = 0.0
        if oceano != null and oceano.has_method("intensidade_em"):
            resistencia_mar = oceano.intensidade_em(global_position)
        # Velejar contra as ondas consome parte do impulso de avanço; com mar de popa, menos.
        if oceano != null and meta_velocidade > 0.0:
            var rumo_proa: Vector3 = -global_transform.basis.z
            var contra_mar: float = maxf(0.0, -Vector2(rumo_proa.x, rumo_proa.z).dot(oceano.direcao_vento))
            meta_velocidade *= 1.0 - 0.11 * contra_mar * resistencia_mar
        velocidade = move_toward(velocidade, meta_velocidade, taxa * delta * (1.0 - resistencia_mar * 0.18))
        velocidade *= exp(-0.018 * resistencia_mar * delta)
        # v0.9.0: a ladeira da onda: subindo de frente o barco perde marcha, descendo ele surfa e ganha.
        # É um embalo à parte (o motor não "corrige" na hora): soma na marcha e some devagar.
        surfe += -GRAVIDADE * 0.6 * inclinacao_onda.x * delta
        surfe *= exp(-0.55 * delta)
        surfe = clampf(surfe, -2.6, 3.2)

        leme = 0.0
        var esq: String = "barco_esquerda" if InputMap.has_action("barco_esquerda") else "ui_left"
        var dir: String = "barco_direita" if InputMap.has_action("barco_direita") else "ui_right"
        if Teclas.segurando("esquerda"):
            leme += 1.0
        if Teclas.segurando("direita"):
            leme -= 1.0
        leme += Input.get_action_strength(esq) - Input.get_action_strength(dir)
        leme = clampf(leme + puxao_leme, -1.0, 1.0)
        var fator_giro: float = clampf(absf(velocidade) / 2.3, 0.0, 1.0)
        var giro_desejado: float = leme * giro_maximo * fator_giro * signf(velocidade)
        _giro_atual = lerpf(_giro_atual, giro_desejado, 1.0 - exp(-2.9 * delta))
        rotate_y(_giro_atual * delta)

        var frente: Vector3 = -global_transform.basis.z
        var direita: Vector3 = global_transform.basis.x
        # A água não permite mudanças instantâneas de rumo. A popa escorrega suavemente
        # em curvas fechadas e o vento produz uma deriva lateral limitada.
        var vento_lateral: float = 0.0
        if oceano != null and oceano.has_method("intensidade_em"):
            vento_lateral = oceano.direcao_vento.dot(Vector2(direita.x, direita.z)) * resistencia_mar
        var alvo_deriva: float = clampf(-_giro_atual * velocidade * 0.37 + vento_lateral * 0.17, -0.95, 0.95)
        _deriva_lateral = lerpf(_deriva_lateral, alvo_deriva, 1.0 - exp(-1.55 * delta))
        var movimento: Vector3 = (frente * (velocidade + surfe) + direita * _deriva_lateral) * delta
        # Uma corrente fraca desloca o casco mesmo sem motor; a colisao com a costa
        # tambem e checada quando a corrente e a unica fonte de movimento.
        if oceano != null and oceano.has_method("corrente_em"):
            movimento += oceano.corrente_em(global_position) * delta
        # v0.9.0: a água da onda vai e vem e leva o casco junto; a onda de través empurra o barco ladeira abaixo
        if oceano != null and oceano.has_method("velocidade_agua_em"):
            movimento += oceano.velocidade_agua_em(global_position) * 0.55 * delta
            _escorrega += -GRAVIDADE * 0.28 * inclinacao_onda.y * delta
            _escorrega *= exp(-0.85 * delta)
            movimento += direita * _escorrega * delta
        # Colisão com quatro extremidades do casco, não só com a proa.
        # A posição já encalhada pode ser abandonada de ré: só impedimos novos contatos.
        var bloqueou: bool = false
        var proximo: Vector3 = global_position + movimento
        if obstaculo != null and movimento.length_squared() > 0.00000001:
            for offset in [Vector3.ZERO, frente * 3.6 + direita * 1.1,
                    frente * 3.6 - direita * 1.1, -frente * 2.8 + direita * 1.1,
                    -frente * 2.8 - direita * 1.1]:
                var atual: Vector3 = global_position + offset
                var candidato: Vector3 = proximo + offset
                if obstaculo.bloqueado(candidato) and not obstaculo.bloqueado(atual):
                    bloqueou = true
                    break
        if bloqueou:
            if absf(velocidade) > 1.2:
                danificar(2.0 + 6.0 * clampf((absf(velocidade) - 1.2) / 4.5, 0.0, 1.0), "costa")
                encalhou.emit()
            # Para o avanço mas não projeta a embarcação para dentro da margem.
            velocidade *= -0.08
            _deriva_lateral *= 0.15
        else:
            global_position = proximo
            distancia_percorrida += movimento.length()
    else:
        velocidade = move_toward(velocidade, 0.0, desaceleracao * delta)
        leme = 0.0
        _giro_atual = lerpf(_giro_atual, 0.0, 1.0 - exp(-4.0 * delta))
        _deriva_lateral = lerpf(_deriva_lateral, 0.0, 1.0 - exp(-3.0 * delta))
        _acelerador_suave = move_toward(_acelerador_suave, 0.0, delta * 1.8)

    _seguir_ondas(delta)
    if helice != null:                                        # a hélice gira com o motor
        helice.rotate_object_local(Vector3.BACK, velocidade / velocidade_maxima * 28.0 * delta)
    if pa_leme != null:                                       # a pá do leme acompanha o comando
        pa_leme.rotation.y = lerp_angle(pa_leme.rotation.y, deg_to_rad(-leme * 32.0), 1.0 - exp(-8.0 * delta))
    if respingo != null:
        var fracao_motor: float = clampf(absf(velocidade) / maxf(velocidade_maxima, 0.1), 0.0, 1.0)
        var borrifo: bool = ativo and velocidade > 1.60 and (fracao_motor > 0.38 or impacto_proa > 0.50)
        respingo.emitting = borrifo
        respingo.initial_velocity_max = lerpf(2.0, 3.25, impacto_proa)
        if _respingo_boreste != null:
            _respingo_boreste.emitting = borrifo and (impacto_proa > 0.17 or fracao_motor > 0.51)
        if _respingo_bombordo != null:
            _respingo_bombordo.emitting = borrifo and (impacto_proa > 0.17 or fracao_motor > 0.51)

## v0.9.0: o casco com peso. Nove pontos do casco (proa, bordos, popa, centro) sentem a água: cada um afundado
## empurra para cima (empuxo) e freia a diferença de velocidade com a água (amortecimento). A soma vira a força
## vertical, o caturro e o balanço, com massa e inércia: o barco não copia a onda, ele reage a ela. Ondas curtas se
## anulam no casco; ondas longas levantam o barco inteiro; a proa que entra rápido numa onda leva uma pancada e sobe.
## O balanço é mais lento e menos amortecido que o caturro (como num barco de verdade).
const PONTOS_CASCO := [                       # (x: boreste +, z: popa +) em metros, no casco
    Vector2(0.0, -3.6), Vector2(-0.85, -2.3), Vector2(0.85, -2.3), Vector2(-1.2, 0.0), Vector2(1.2, 0.0),
    Vector2(-1.1, 2.5), Vector2(1.1, 2.5), Vector2(0.0, 3.3), Vector2(0.0, 0.0)]
const CALADO := 0.55                          # quanto cada ponto fica afundado em repouso (m)
const GRAVIDADE := 9.8
const INERCIA_CATURRO := 5.5                  # (m² por unidade de massa) proa e popa pesadas: caturra sem pressa
const INERCIA_BALANCO := 5.0                  # balanço lento (~3,5 s)
const AMORTECE_PONTO := 0.55                  # freio vertical de cada ponto contra a água
const AMORTECE_BALANCO := 0.9                 # o balanço some devagar
var _h_pontos: Array = []                     # altura da água em cada ponto no quadro anterior (para a velocidade)
var _escorrega: float = 0.0
var surfe: float = 0.0                        # m/s a mais (descendo a onda) ou a menos (subindo), por cima do motor                   # m/s de lado: a onda de través empurra o casco ladeira abaixo
var inclinacao_onda: Vector2 = Vector2.ZERO   # (ao longo da proa, de lado): a ladeira da onda sob o barco

func _seguir_ondas(delta: float) -> void:
    var intensidade_mar: float = 0.0
    var frente: Vector3 = -global_transform.basis.z
    var lado: Vector3 = global_transform.basis.x
    if oceano == null or not oceano.has_method("altura_em"):
        balanceio.position.y = sin(tempo_animacao * 1.22) * 0.09
        return
    if oceano.has_method("intensidade_em"):
        intensidade_mar = oceano.intensidade_em(global_position)
    # ---- a água sob cada ponto (e quanto ela subiu desde o quadro anterior)
    var y: float = balanceio.position.y
    var caturro: float = balanceio.rotation.x              # + = proa para cima
    var balanco: float = balanceio.rotation.z              # + = boreste para cima
    var forca_total: float = 0.0
    var torque_caturro: float = 0.0
    var torque_balanco: float = 0.0
    var n: int = PONTOS_CASCO.size()
    if _h_pontos.size() != n:
        _h_pontos.resize(n)
        _h_pontos.fill(INF)
    var k: float = GRAVIDADE / (n * CALADO)                # empuxo por metro afundado: em repouso equilibra o peso
    var forca_proa: float = 0.0
    var h_proa: float = 0.0
    var h_popa: float = 0.0
    var h_bor: float = 0.0
    var h_bom: float = 0.0
    for i in n:
        var c: Vector2 = PONTOS_CASCO[i]
        var mundo: Vector3 = global_position + lado * c.x - frente * c.y
        var h: float = oceano.altura_em(mundo)
        var vh: float = 0.0 if is_inf(float(_h_pontos[i])) else clampf((h - float(_h_pontos[i])) / maxf(delta, 0.0001), -6.0, 6.0)
        _h_pontos[i] = h
        # altura do casco nesse ponto (ângulos pequenos) e a velocidade dele
        var y_ponto: float = y - c.y * sin(caturro) + c.x * sin(balanco)
        var v_ponto: float = _velocidade_vertical - c.y * _velocidade_arfagem + c.x * _velocidade_adernamento
        var afundado: float = h - y_ponto + CALADO
        var f: float = 0.0
        if afundado > 0.0:
            f = k * minf(afundado, CALADO * 3.2) + AMORTECE_PONTO * (vh - v_ponto) * clampf(afundado / CALADO, 0.0, 1.0)
        forca_total += f
        torque_caturro += f * -c.y
        torque_balanco += f * c.x
        if i == 0:
            forca_proa = f
            h_proa = h
        elif i == 7:
            h_popa = h
        elif i == 4:
            h_bor = h
        elif i == 3:
            h_bom = h
    inclinacao_onda = Vector2((h_proa - h_popa) / 6.9, (h_bor - h_bom) / 2.4)
    # ---- o que o próprio barco faz: a proa sobe com velocidade; aderna na curva e com o vento
    var fracao: float = clampf(absf(velocidade) / maxf(velocidade_maxima, 0.1), 0.0, 1.0)
    torque_caturro += 6.0 * deg_to_rad(2.2) * fracao * signf(velocidade)
    var vento_lado: float = oceano.direcao_vento.dot(Vector2(lado.x, lado.z)) * intensidade_mar
    torque_balanco += 4.0 * (deg_to_rad(leme * minf(absf(velocidade), 5.0) * 0.8) + deg_to_rad(2.5) * vento_lado + deg_to_rad(clampf(_deriva_lateral * 1.8, -1.5, 1.5)))
    # estabilizadores (melhoria): mais firme no balanço e no caturro
    var firme: float = clampf(2.0 - estabilidade, 1.0, 1.8)
    # ---- integra: força vertical (menos o peso), caturro e balanço
    _velocidade_vertical += (forca_total - GRAVIDADE) * delta
    _velocidade_vertical = clampf(_velocidade_vertical, -8.0, 8.0)
    balanceio.position.y += _velocidade_vertical * delta
    _velocidade_arfagem += (torque_caturro / INERCIA_CATURRO) * delta
    _velocidade_arfagem *= exp(-0.6 * firme * delta)
    _velocidade_adernamento += (torque_balanco / INERCIA_BALANCO) * delta
    _velocidade_adernamento *= exp(-AMORTECE_BALANCO * firme * delta)
    balanceio.rotation.x = clampf(balanceio.rotation.x + _velocidade_arfagem * delta, deg_to_rad(-22.0), deg_to_rad(22.0))
    balanceio.rotation.z = clampf(balanceio.rotation.z + _velocidade_adernamento * delta, deg_to_rad(-28.0), deg_to_rad(28.0))
    # nunca deixa o casco afundar de vez sob uma crista alta (reserva de flutuação)
    var nivel_agua: float = oceano.altura_em(global_position)
    if balanceio.position.y < nivel_agua - 0.9:
        balanceio.position.y = nivel_agua - 0.9
        _velocidade_vertical = maxf(_velocidade_vertical, 0.0)
    # ---- pancada na proa: força brusca no ponto da proa = espuma, respingo (e o barco sente)
    _impacto_proa = clampf((forca_proa - k * CALADO * 1.3) / (k * CALADO * 2.4) + maxf(velocidade, 0.0) * 0.02, 0.0, 1.0)
    impacto_proa = lerpf(impacto_proa, _impacto_proa, 1.0 - exp(-6.0 * delta))
    _ultimo_nivel_onda = nivel_agua

## Velocidade no mundo (m/s): proa + deriva lateral. É o que os barcos NPC usam para prever a aproximação.
func velocidade_mundo() -> Vector3:
    return -global_transform.basis.z * (velocidade + surfe) + global_transform.basis.x * _deriva_lateral

## Outro barco bateu: a variação de velocidade dv (m/s, no plano) aplicada no ponto de contato (mundo) muda sua
## marcha, sua deriva e o giro (pelo braço do impulso), e o casco adernará com o tranco.
func receber_batida(dv: Vector3, ponto: Vector3, intensidade: float, motivo: String = "barco") -> void:
    var frente: Vector3 = -global_transform.basis.z
    var direita: Vector3 = global_transform.basis.x
    velocidade += dv.dot(frente)
    _deriva_lateral = clampf(_deriva_lateral + dv.dot(direita), -2.2, 2.2)
    var braco: Vector3 = ponto - global_position
    var torque: float = braco.z * dv.x - braco.x * dv.z          # componente Y de braço x impulso
    _giro_atual = clampf(_giro_atual + torque / 6.0, -0.9, 0.9)
    _velocidade_adernamento += dv.dot(direita) * 0.30
    _velocidade_arfagem += dv.dot(frente) * 0.08
    if intensidade > 0.12 and _recarga_batida <= 0.0:
        _recarga_batida = 0.6
        if motivo == "boia":
            danificar(1.0 + 5.0 * clampf(intensidade, 0.0, 1.0), "boia")
            bateu_em_boia.emit(intensidade)
        else:
            danificar(1.5 + 7.0 * clampf(intensidade, 0.0, 1.0), "barco")
            bateu_em_barco.emit(intensidade)

## Correção de posição da batida (separação dos cascos); não deixa a batida empurrar o barco para a terra.
func afastar(corrigir: Vector3) -> void:
    corrigir.y = 0.0
    if obstaculo != null:
        for offset in [Vector3.ZERO, -global_transform.basis.z * 3.6, global_transform.basis.z * 2.8]:
            if obstaculo.bloqueado(global_position + corrigir + offset):
                return
    global_position += corrigir

func nos() -> float:
    return abs(velocidade + surfe) * 1.943844

func rumo() -> int:
    # 0° aponta para o norte (-Z), como em cartas de navegação.
    return posmod(int(round(-rad_to_deg(rotation.y))), 360)

## v0.8.7: um empurrão de baixo (a coisa que mora na bruma, as batidas no casco): o barco sobe e aderna.
func sacudir(forca: float) -> void:
    _velocidade_vertical += forca * 0.9
    _velocidade_adernamento += forca * 0.35 * (1.0 if randf() < 0.5 else -1.0)
    _velocidade_arfagem += forca * 0.12

## Tira pontos do casco (0..100).
func danificar(perda: float, motivo: String) -> void:
    if perda <= 0.0 or saude <= 0.0:
        return
    var antes := saude
    saude = maxf(0.0, saude - perda)
    casco_avariado.emit(antes - saude, motivo)

## Conserta até "pontos"; devolve quantos entraram.
func consertar(pontos: float) -> float:
    var entra: float = clampf(pontos, 0.0, 100.0 - saude)
    saude += entra
    return entra

## Força que sobra no motor: 100% até metade da saúde, caindo para 60% perto de zero.
func fator_avaria() -> float:
    return 1.0 if saude >= 50.0 else lerpf(0.6, 1.0, saude / 50.0)

func zerar() -> void:
    saude = 100.0
    _dano_acumulado = 0.0
    combustivel = tanque
    _avisou_baixo = false
    ativo = false
    velocidade = 0.0
    distancia_percorrida = 0.0
    leme = 0.0
    _giro_atual = 0.0
    _acelerador_suave = 0.0
    _velocidade_vertical = 0.0
    _deriva_lateral = 0.0
    _escorrega = 0.0
    surfe = 0.0
    _h_pontos.clear()
    _impacto_proa = 0.0
    impacto_proa = 0.0
    _velocidade_arfagem = 0.0
    _velocidade_adernamento = 0.0
    tempo_animacao = 0.0
    global_position = Vector3.ZERO
    rotation = Vector3.ZERO
    balanceio.position = Vector3.ZERO
    balanceio.rotation = Vector3.ZERO


## Põe combustível no tanque; devolve quantos litros entraram.
func abastecer(litros: float) -> float:
    var entra: float = clampf(litros, 0.0, tanque - combustivel)
    combustivel += entra
    if combustivel >= tanque * 0.2:
        _avisou_baixo = false
    return entra
