extends MeshInstance3D
const ModelosTripo = preload("res://scripts/modelos_tripo.gd")
## Mar v0.3.14. Ondas GPU/CPU sincronizadas, deriva, impacto de proa e esteira adaptativa.
## ATENCAO: onda() e a mesma funcao do shader oceano_pintado.gdshader.
## Malha mais densa (~6,7 m): ondas geometricas com comprimentos de ~43 a 85 m.
## As marolas muito pequenas sao normais animadas no shader, sem vertices extras.

## A malha do mar e um "clipmap": um bloco fino em volta do barco e aneis cada vez mais largos e grossos.
## O bloco inteiro anda de PASSO em PASSO (8 celulas finas) acompanhando o barco.
const SAIA: float = 3.0  # parede sob cada emenda entre aneis: esconde fendas entre celulas de tamanhos diferentes
const CELULA_FINA = [10.0, 8.0, 5.0, 3.5]   # metros, por qualidade (Baixa, Media, Alta, Ultra)
const ANEIS = [2, 3, 4, 4]                  # aneis alem do bloco fino
const PONTOS_RASTRO: int = 64
const INTERVALO_RASTRO: float = 0.22
const VIDA_RASTRO: float = 14.0
const POPA: float = 3.7
const CALMA_COSTEIRA: float = 0.27
const FORCA_ALTO_MAR: float = 1.27
const INICIO_ALTO_MAR: float = 25.0
const FIM_ALTO_MAR: float = 250.0

signal tempestade_comecou
signal tempestade_terminou

# 0 = automatico, 1 = calmo, 2 = moderado, 3 = agitado, 4 = temporal.
# F6 alterna os perfis para testes; o automatico varia devagar, independentemente da hora.
const ESTADOS = ["Automático", "Calmaria", "Mar moderado", "Mar agitado", "Temporal"]
const VALORES = [0.0, 0.09, 0.42, 0.74, 0.98]

@onready var barco: Node3D = get_node("../Barco")

var tempo: float = 0.0
var passo: float = 40.0
var _malha_q: int = -1
var modo_mar: int = 0
var agitacao: float = 0.48
var direcao_vento: Vector2 = Vector2(0.84, -0.54).normalized()
var _material: ShaderMaterial
var _rastro: PackedVector4Array = PackedVector4Array()
var _proximo: int = 0
var _relogio_rastro: float = 0.0
var _ultima_pos_espuma: Vector2 = Vector2.ZERO
var _tem_ultima_espuma: bool = false
var _altura: float = 0.40
var _velocidade: float = 0.80
# v0.5.8: fase das ondas acumulada (fase += delta * velocidade). Antes era tempo * velocidade: quando o clima mudava,
# a velocidade mudava e, com o tempo de jogo já grande, a fase disparava (ondas 8x mais rápidas na troca de clima).
var fase_ondas: float = 0.0
var _desl_larga := Vector2.ZERO
var _desl_media := Vector2.ZERO
var _desl_fina := Vector2.ZERO
var _fase_vaga: float = 0.0
var _costas: Array = []  # [{"centro": Vector2, "raio": float}]
var simulando: bool = false
var tempestade_nivel: float = 0.0
var _em_tempestade: bool = false
var _tempestade_teste: bool = false
var _clima_manual: int = 0  # 0 automatico, 1 sol, 2 nublado, 3 chuva, 4 tempestade
var _espera_tempestade: float = 0.0
var _duracao_tempestade: float = 0.0

func _ready() -> void:
    # Deslocamento vertical do shader: evita descarte visual (frustum culling) nas cristas.
    custom_aabb = AABB(Vector3(-5300.0, -6.0, -5300.0), Vector3(10600.0, 12.0, 10600.0))
    # O mar não projeta sombra: sem isso a malha inteira era redesenhada em cada faixa da sombra do sol.
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _material = mesh.surface_get_material(0) as ShaderMaterial
    definir_qualidade(2)
    _rastro.resize(PONTOS_RASTRO)
    limpar_rastro()
    _espera_tempestade = randf_range(165.0, 270.0)
    if _material != null:
        for nome in ["ondas", "marolas", "espuma", "pigmento"]:
            var arquivo: String = "res://assets/texturas/mar/%s.png" % (nome + "_normal" if nome in ["ondas", "marolas"] else nome)
            if ResourceLoader.exists(arquivo):
                _material.set_shader_parameter("tex_" + nome, load(arquivo))
            else:
                push_warning("Textura do mar não encontrada: " + arquivo)
        _atualizar_uniformes()

## Reconstroi a malha do mar para a qualidade 0 (Baixa), 1 (Media), 2 (Alta) ou 3 (Ultra: celulas de 3,5 m perto do barco).
## Triangulos: ~33 mil nas tres; muda so o tamanho das celulas (e ate onde o mar chega).
func definir_qualidade(q: int) -> void:
    q = clampi(q, 0, CELULA_FINA.size() - 1)
    if _material != null:
        _material.set_shader_parameter("chuva_detalhe", 0.0 if q == 0 else 1.0)    # v0.9.11
        _material.set_shader_parameter("transparencia", 1.0 if q >= 2 else 0.0)  # TESTE: água clara no raso (Alta, Ultra)
    # TESTE: o que fica embaixo d'água (placas e corais do Tripo) só se vê com a água clara: nas outras, não desenha
    ModelosTripo.agua_clara = q >= 2
    if is_inside_tree():
        get_tree().call_group(ModelosTripo.GRUPO_SUBMERSO, "set_visible", q >= 2)
    if _malha_q == q and mesh is ArrayMesh:
        return
    _malha_q = q
    var c0: float = CELULA_FINA[q]
    passo = c0 * 8.0
    var meio: float = c0 * 32.0
    var vertices := PackedVector3Array()
    var indices := PackedInt32Array()
    _grade(vertices, indices, -meio, -meio, meio, meio, c0)
    _saia(vertices, indices, meio, c0)
    var interno: float = meio
    var celula: float = c0
    for k in ANEIS[q]:
        celula *= 2.0
        var externo: float = interno * 2.0
        _grade(vertices, indices, -externo, -externo, externo, -interno, celula)   # topo
        _grade(vertices, indices, -externo, interno, externo, externo, celula)     # base
        _grade(vertices, indices, -externo, -interno, -interno, interno, celula)   # esquerda
        _grade(vertices, indices, interno, -interno, externo, interno, celula)     # direita
        _saia(vertices, indices, interno, celula)
        _saia(vertices, indices, externo, celula)
        interno = externo
    var matriz: Array = []
    matriz.resize(Mesh.ARRAY_MAX)
    matriz[Mesh.ARRAY_VERTEX] = vertices
    matriz[Mesh.ARRAY_INDEX] = indices
    var malha := ArrayMesh.new()
    malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, matriz)
    if _material != null:
        malha.surface_set_material(0, _material)
    mesh = malha

func _grade(vertices: PackedVector3Array, indices: PackedInt32Array, x0: float, z0: float, x1: float, z1: float, celula: float) -> void:
    var nx: int = roundi((x1 - x0) / celula)
    var nz: int = roundi((z1 - z0) / celula)
    var base: int = vertices.size()
    for j in nz + 1:
        for i in nx + 1:
            vertices.append(Vector3(x0 + i * celula, 0.0, z0 + j * celula))
    for j in nz:
        for i in nx:
            var a: int = base + j * (nx + 1) + i
            var d: int = a + nx + 1
            indices.append_array([a, a + 1, d + 1, a, d + 1, d])

## Parede vertical (dupla face) ao longo do quadrado de meia-largura "meio".
func _saia(vertices: PackedVector3Array, indices: PackedInt32Array, meio: float, celula: float) -> void:
    var n: int = roundi(2.0 * meio / celula)
    for lado in 4:
        for i in n:
            var t0: float = -meio + i * celula
            var t1: float = t0 + celula
            var p0: Vector3
            var p1: Vector3
            match lado:
                0: p0 = Vector3(t0, 0.0, -meio); p1 = Vector3(t1, 0.0, -meio)
                1: p0 = Vector3(t0, 0.0, meio); p1 = Vector3(t1, 0.0, meio)
                2: p0 = Vector3(-meio, 0.0, t0); p1 = Vector3(-meio, 0.0, t1)
                _: p0 = Vector3(meio, 0.0, t0); p1 = Vector3(meio, 0.0, t1)
            var b: int = vertices.size()
            vertices.append(p0)
            vertices.append(p1)
            vertices.append(p1 + Vector3(0.0, -SAIA, 0.0))
            vertices.append(p0 + Vector3(0.0, -SAIA, 0.0))
            indices.append_array([b, b + 1, b + 2, b, b + 2, b + 3, b, b + 2, b + 1, b, b + 3, b + 2])

## v0.9.7: a vaga da tempestade (6º trem): onda longa (~115 m) que só existe no temporal. 0 fora dele.
## Amplitude relativa (como a1..a5); quem atualiza é _process (vem de tempestade_nivel). Igual a "vaga_tempestade" do shader.
const K_VAGA := 0.055                 # número de onda: comprimento 2π/0,055 ≈ 114 m
const A_VAGA := 0.55                  # amplitude relativa no auge do temporal
static var vaga: float = 0.0

## Cinco trens de onda. As duas primeiras sao ondas longas; as outras respondem
## mais ao vento. Grupo de ondas modula a amplitude, como series de marulhos reais.
static func onda(p: Vector2, t: float, vento: Vector2, forca: float) -> float:
    var w: Vector2 = vento.normalized()
    var cruz: Vector2 = Vector2(-w.y, w.x)
    var rumo_swell: Vector2 = (w * 0.75 + cruz * 0.25).normalized()
    var grupo: float = 0.78 + 0.22 * sin(p.dot(w * 0.012) - t * 0.060)
    var longo: float = 0.60 * sin(p.dot(rumo_swell * 0.100) - t * 0.9905) \
                     + 0.32 * sin(p.dot(Vector2(-0.047, 0.076)) - t * 0.9363 + 1.7)
    var marola: float = (0.08 + 0.18 * forca) * sin(p.dot(w * 0.145) - t * 1.1927)
    var cruzada: float = 0.13 * sin(p.dot(cruz * 0.11 + w * 0.05) - t * 1.0887 + 0.8)
    var swell_transversal: float = 0.12 * forca * sin(p.dot(cruz * 0.062 + w * 0.014) - t * 0.7897 + 2.3)
    var tormenta: float = vaga * sin(p.dot(w * K_VAGA) - t * 0.7346 + 0.4)
    return grupo * longo + marola + cruzada + swell_transversal + tormenta

## Mesmo envelope usado no shader; a diferença é calculada no ponto do mundo,
## e não apenas na posição do barco, evitando a malha mover toda por igual.
func configurar_costas(ilhas: Array) -> void:
    _costas.clear()
    _portos.clear()
    for i in ilhas:
        _costas.append({"centro": Vector2(i.centro.x, i.centro.z), "raio": float(i.raio)})
        # TESTE: porto abrigado em volta do cais (ondas e correntes fracas para atracar sem bater nem ir para o raso)
        if i.tem_cais and i.cais_inicio.distance_squared_to(i.cais_ponta) > 0.01:
            var a := Vector2(i.cais_inicio.x, i.cais_inicio.z)
            var b := Vector2(i.cais_ponta.x, i.cais_ponta.z)
            _portos.append(Vector3(b.x, b.y, 0.0) + Vector3((a - b).x, (a - b).y, 0.0) * 0.25 + Vector3(0.0, 0.0, 70.0))
    if _material != null:
        var pp: Array = []
        for j in 6:
            pp.append(_portos[j] if j < _portos.size() else Vector3(1000000.0, 1000000.0, 1.0))
        _material.set_shader_parameter("portos", pp)
        _material.set_shader_parameter("n_portos", mini(6, _portos.size()))
    if _material != null:
        var arr := PackedVector3Array()                      # v0.5.8: até 12 ilhas (x, z, raio); antes eram 3
        for j in 12:
            if j < _costas.size():
                arr.append(Vector3(_costas[j].centro.x, _costas[j].centro.y, _costas[j].raio))
            else:
                arr.append(Vector3(1000000.0, 1000000.0, 0.0))
        _material.set_shader_parameter("ilhas_mar", arr)
        _material.set_shader_parameter("n_ilhas_mar", mini(12, _costas.size()))
    # TESTE: canais de corrente de retorno (sempre os mesmos para cada ilha)
    _retornos.clear()
    var sorteio := RandomNumberGenerator.new()
    for j in mini(12, _costas.size()):
        sorteio.seed = 7919 * (j + 1) + 13
        var quantos: int = 2 if sorteio.randf() < 0.5 else 3
        var a0: float = sorteio.randf() * TAU
        for m in quantos:
            if _retornos.size() >= 24:
                break
            var ang: float = a0 + TAU * float(m) / float(quantos) + sorteio.randf_range(-0.5, 0.5)
            var c: Vector2 = _costas[j].centro
            _retornos.append(Vector4(c.x, c.y, cos(ang), sin(ang)))
    if _material != null:
        var rr: Array = []
        for j in 24:
            rr.append(_retornos[j] if j < _retornos.size() else Vector4(1000000.0, 1000000.0, 1.0, 0.0))
        _material.set_shader_parameter("retornos", rr)
        _material.set_shader_parameter("n_retornos", _retornos.size())

## v0.9.11: recifes e bancos (scripts/recifes.gd LOCAIS) clareiam a água por cima, no próprio shader do mar.
func configurar_recifes(locais: Array) -> void:
    if _material == null:
        return
    var arr: Array = []
    for j in 8:
        if j < locais.size():
            var l: Dictionary = locais[j]
            var forca: float = 0.40 if String(l.zona) == "recife" else 0.22
            arr.append(Vector4(l.centro.x, l.centro.y, float(l.raio), forca))
        else:
            arr.append(Vector4(1000000.0, 1000000.0, 1.0, 0.0))
    _material.set_shader_parameter("recifes_mar", arr)
    _material.set_shader_parameter("n_recifes", mini(8, locais.size()))

# ===== TESTE do estudo "Física da Superfície do Mar" (dez/2026): gêmeo das funções novas do shader =====
const GRAV := 9.81
const K_COSTA := 0.08
const DECLIVE := 0.06
const D_MIN := 15.0
const AMP_COSTA := 0.38
var _fundo := PackedByteArray()
var _fundo_n: int = 0
var _fundo_centro := Vector2.ZERO
var _fundo_lado: float = 0.0
var _faixa := Vector2(-12.0, 4.0)
var _retornos: Array = []      # Vector4(x, z do centro da ilha, dx, dz rumo ao mar)
var _portos: Array = []        # Vector3(x, z, raio): porto abrigado (igual a portos[] do shader)

## 1 = mar aberto; perto do cais cai para 0 (igual a abrigo_porto() do shader)
func abrigo_porto(p: Vector2) -> float:
    var a: float = 1.0
    for i in mini(6, _portos.size()):
        var r: float = _portos[i].z
        a = minf(a, smoothstep(r * 0.55, r, p.distance_to(Vector2(_portos[i].x, _portos[i].y))))
    return a

## Recebe de Ilha.ligar_todas_ao_mar o mesmo mapa de fundo que vai para o shader (tex_costa).
func definir_fundo(dados: PackedByteArray, n: int, centro: Vector2, lado: float, faixa: Vector2) -> void:
    _fundo = dados
    _fundo_n = n
    _fundo_centro = centro
    _fundo_lado = lado
    _faixa = faixa

## Fundo em metros (positivo = água). Leitura bilinear igual à da placa de vídeo (filter_linear, borda presa).
func profundidade(p: Vector2, d: float) -> float:
    if _fundo_n > 0 and _fundo_lado > 0.0:
        var uv: Vector2 = (p - _fundo_centro) / _fundo_lado + Vector2(0.5, 0.5)
        if uv.x > 0.0 and uv.x < 1.0 and uv.y > 0.0 and uv.y < 1.0:
            var x: float = uv.x * _fundo_n - 0.5
            var y: float = uv.y * _fundo_n - 0.5
            var fx: float = x - floorf(x)
            var fy: float = y - floorf(y)
            var i0: int = clampi(floori(x), 0, _fundo_n - 1)
            var i1: int = clampi(floori(x) + 1, 0, _fundo_n - 1)
            var j0: int = clampi(floori(y), 0, _fundo_n - 1)
            var j1: int = clampi(floori(y) + 1, 0, _fundo_n - 1)
            var a: float = lerpf(_fundo[j0 * _fundo_n + i0], _fundo[j0 * _fundo_n + i1], fx)
            var b: float = lerpf(_fundo[j1 * _fundo_n + i0], _fundo[j1 * _fundo_n + i1], fx)
            var v: float = lerpf(a, b, fy) / 255.0
            if v > 0.0005:
                return -lerpf(_faixa.x, _faixa.y, v)
    return 12.0 + 0.25 * maxf(d - 40.0, 0.0)

static func fase_costa(d: float) -> float:
    var om: float = sqrt(GRAV * K_COSTA)
    var st: float = 1.0 / (DECLIVE * K_COSTA)
    var dd: float = maxf(d, D_MIN)
    var phi: float
    if dd < st:
        phi = 2.0 * om * sqrt(dd / (GRAV * DECLIVE))
    else:
        phi = 2.0 * om * sqrt(st / (GRAV * DECLIVE)) + K_COSTA * (dd - st)
    if d < D_MIN:
        phi -= (D_MIN - d) * om / sqrt(GRAV * DECLIVE * D_MIN)
    return phi

## (distância até a costa aproximada, direção x e z da ilha para o ponto) — igual a ilha_perto() do shader.
func ilha_perto(p: Vector2) -> Vector3:
    var d: float = 99999.0
    var r := Vector2(1.0, 0.0)
    for i in mini(12, _costas.size()):
        var v: Vector2 = p - _costas[i].centro
        var l: float = v.length()
        var di: float = l - float(_costas[i].raio)
        if di < d:
            d = di
            r = v / maxf(l, 0.001)
    return Vector3(d, r.x, r.y)

func corrente_retorno(p: Vector2, d: float) -> float:
    var banda: float = (1.0 - smoothstep(70.0, 150.0, d)) * smoothstep(-25.0, -5.0, d)
    if banda <= 0.0:
        return 0.0
    var w: float = 0.0
    for rr in _retornos:
        var v: Vector2 = p - Vector2(rr.x, rr.y)
        var lateral: float = absf(v.x * rr.w - v.y * rr.z)
        var abre: float = 9.0 + 0.08 * maxf(d, 0.0)
        if v.x * rr.z + v.y * rr.w >= 0.0:
            w = maxf(w, exp(-(lateral * lateral) / (abre * abre)))
    return w * banda

## Lado exposto à ondulação recebe as ondas; o de trás fica abrigado (igual ao shader).
func _exposicao(r: Vector2) -> float:
    var vw: Vector2 = direcao_vento.normalized()
    var sw: Vector2 = (vw * 0.75 + Vector2(-vw.y, vw.x) * 0.25).normalized()
    return (0.30 + 0.70 * smoothstep(-0.3, 0.8, -sw.dot(r))) * (0.75 + 0.25 * sin(atan2(r.y, r.x) * 2.0 + 0.9))

## Onda costeira (igual a trem_costeiro() do shader). Devolve (dx, dz, y, Q·sen); quebra = arrebentação 0..1.
func trem_costeiro(p: Vector2, t: float, ip: Vector3, hr: float, abr: float = 1.0) -> Vector4:
    var d: float = ip.x
    var r := Vector2(ip.y, ip.z)
    var wc: float = 1.0 - smoothstep(90.0, 240.0, d)
    if wc <= 0.0:
        return Vector4.ZERO
    var exposto: float = _exposicao(r)
    var rip: float = corrente_retorno(p, d)
    var om: float = sqrt(GRAV * K_COSTA)
    var dd: float = maxf(d, D_MIN)
    var st: float = 1.0 / (DECLIVE * K_COSTA)
    var k: float = om / sqrt(GRAV * DECLIVE * dd) if dd < st else K_COSTA
    var fase: float = fase_costa(d) + om * t + 1.3 * sin(atan2(r.y, r.x) * 3.0)
    var shoal: float = clampf(pow(maxf(tanh(k * DECLIVE * dd), 0.01), -0.25), 1.0, 1.35)
    var A0: float = _altura * AMP_COSTA * wc * exposto * shoal * (1.0 - 0.55 * rip) * lerpf(0.2, 1.0, abr)
    var limite: float = 0.39 * maxf(hr, 0.0)
    var A: float = minf(A0, limite) * smoothstep(0.25, 3.2, hr)
    var s: float = minf(picos * A * k, 0.8)
    var ph: float = -fase
    var dxz: Vector2 = -r * (s / k) * cos(ph)
    return Vector4(dxz.x, dxz.y, A * sin(ph), s * sin(ph))

## A água inteira num ponto de repouso p0: (dx, dz, altura, compressão). Igual ao vertex() do shader.
func amostra(p0: Vector2, t: float) -> Vector4:
    var ip: Vector3 = ilha_perto(p0)
    var hr: float = profundidade(p0, ip.x)
    var calma: float = smoothstep(0.25, 3.2, hr)
    var abr: float = abrigo_porto(p0)
    var A: float = _altura * fator_onda_em(Vector3(p0.x, 0.0, p0.y)) * calma * lerpf(0.5, 1.0, abr)
    var g: Vector3 = gerstner(p0, t, direcao_vento, agitacao, A, picos)
    var c: Vector4 = trem_costeiro(p0, t, ip, hr, abr)
    var y: float = onda(p0, t, direcao_vento, agitacao) * A + c.z
    return Vector4(g.x + c.x, g.y + c.y, y, g.z - c.w)

## Arrebentação no ponto (0 a 1) — para sons ou efeitos de praia.
func arrebentacao_em(pos: Vector3) -> float:
    var p0: Vector2 = _repouso(Vector2(pos.x, pos.z), fase_ondas)
    var ip: Vector3 = ilha_perto(p0)
    var hr: float = profundidade(p0, ip.x)
    var wc: float = 1.0 - smoothstep(90.0, 240.0, ip.x)
    if wc <= 0.0 or hr < 0.05:
        return 0.0
    var dd: float = maxf(ip.x, D_MIN)
    var k: float = sqrt(GRAV * K_COSTA) / sqrt(GRAV * DECLIVE * dd) if dd < 1.0 / (DECLIVE * K_COSTA) else K_COSTA
    var shoal: float = clampf(pow(maxf(tanh(k * DECLIVE * dd), 0.01), -0.25), 1.0, 1.35)
    var A0: float = _altura * AMP_COSTA * wc * _exposicao(Vector2(ip.y, ip.z)) * shoal * (1.0 - 0.55 * corrente_retorno(p0, ip.x)) * lerpf(0.2, 1.0, abrigo_porto(p0))
    return clampf((A0 - 0.39 * hr) / maxf(A0, 0.001), 0.0, 1.0) * wc

func distancia_costeira(pos: Vector3) -> float:
    var menor: float = 99999.0
    for costa in _costas:
        menor = minf(menor, Vector2(pos.x, pos.z).distance_to(costa.centro) - float(costa.raio))
    return menor

func fator_onda_em(pos: Vector3) -> float:
    var distancia: float = distancia_costeira(pos)
    return lerpf(CALMA_COSTEIRA, FORCA_ALTO_MAR, smoothstep(INICIO_ALTO_MAR, FIM_ALTO_MAR, distancia))

## v0.9.0: ondas de Gerstner — a mesma soma de onda(), mas a água anda para os lados: cristas pontudas, cavas largas.
## Igual a gerstner() de shaders/oceano_pintado.gdshader. p0 é o ponto "de repouso" da água; devolve
## (deslocamento x, deslocamento z, compressão) — compressão perto de 0 = crista apertada, quase quebrando.
var picos: float = 1.0
static func gerstner(p: Vector2, t: float, vento: Vector2, forca: float, A: float, q_base: float) -> Vector3:
    # (desenrolado, sem listas: é chamada muitas vezes por quadro)
    var w: Vector2 = vento.normalized()
    var cruz: Vector2 = Vector2(-w.y, w.x)
    var swell: Vector2 = (w * 0.75 + cruz * 0.25).normalized()
    var grupo: float = 0.78 + 0.22 * sin(p.dot(w * 0.012) - t * 0.060)
    var v1: Vector2 = swell * 0.100
    var v2: Vector2 = Vector2(-0.047, 0.076)
    var v3: Vector2 = w * 0.145
    var v4: Vector2 = cruz * 0.11 + w * 0.05
    var v5: Vector2 = cruz * 0.062 + w * 0.014
    var a1: float = 0.60 * grupo
    var a2: float = 0.32 * grupo
    var a3: float = 0.08 + 0.18 * forca
    var a4: float = 0.13
    var a5: float = 0.12 * forca
    var l1: float = 0.100
    var l2: float = v2.length()
    var l3: float = 0.145
    var l4: float = v4.length()
    var l5: float = v5.length()
    var f1: float = p.dot(v1) - t * 0.9905
    var f2: float = p.dot(v2) - t * 0.9363 + 1.7
    var f3: float = p.dot(v3) - t * 1.1927
    var f4: float = p.dot(v4) - t * 1.0887 + 0.8
    var f5: float = p.dot(v5) - t * 0.7897 + 2.3
    var a6: float = vaga
    var f6: float = p.dot(w * K_VAGA) - t * 0.7346 + 0.4
    var ingreme: float = A * (a1 * l1 + a2 * l2 + a3 * l3 + a4 * l4 + a5 * l5 + a6 * K_VAGA)
    var q: float = q_base * minf(1.0, 0.85 / maxf(q_base * ingreme, 0.0001))
    var d: Vector2 = a1 * swell * cos(f1) + a2 * (v2 / l2) * cos(f2) + a3 * w * cos(f3) + a4 * (v4 / l4) * cos(f4) + a5 * (v5 / l5) * cos(f5) + a6 * w * cos(f6)
    var c: float = a1 * l1 * sin(f1) + a2 * l2 * sin(f2) + a3 * l3 * sin(f3) + a4 * l4 * sin(f4) + a5 * l5 * sin(f5) + a6 * K_VAGA * sin(f6)
    return Vector3(d.x * q * A, d.y * q * A, 1.0 - q * A * c)

## O ponto de repouso p0 da água que, deslocado, cai em xz (o inverso do deslocamento, por 3 aproximações).
func _repouso(xz: Vector2, t: float) -> Vector2:
    var p0: Vector2 = xz
    for i in 3:
        var g: Vector4 = amostra(p0, t)
        p0 = xz - Vector2(g.x, g.y)
    return p0

func altura_em(pos: Vector3) -> float:
    var p0: Vector2 = _repouso(Vector2(pos.x, pos.z), fase_ondas)
    return amostra(p0, fase_ondas).z

## Compressão da crista no ponto (1 = calmo; < 0,3 = crista apertada, quase quebrando). Usada pelo barco e pela tempestade.
func compressao_em(pos: Vector3) -> float:
    var p0: Vector2 = _repouso(Vector2(pos.x, pos.z), fase_ondas)
    return amostra(p0, fase_ondas).w

## Velocidade horizontal da água na superfície (m/s): o vai e vem da onda. Na crista ela anda com a onda, na cava contra.
func velocidade_agua_em(pos: Vector3) -> Vector3:
    var p0: Vector2 = _repouso(Vector2(pos.x, pos.z), fase_ondas)
    var intervalo: float = 0.09
    var g1: Vector4 = amostra(p0, fase_ondas + intervalo * _velocidade)
    var g0: Vector4 = amostra(p0, fase_ondas - intervalo * _velocidade)
    return Vector3(g1.x - g0.x, 0.0, g1.y - g0.y) / (intervalo * 2.0)

## Taxa vertical da superfície em metros/s. Mesmo campo temporal do shader.
## Evita estimar o impacto do casco apenas pela inclinação da onda.
func velocidade_vertical_em(pos: Vector3) -> float:
    var xz := Vector2(pos.x, pos.z)
    var intervalo: float = 0.09
    var futura: float = altura_no_tempo(xz, fase_ondas + intervalo * _velocidade)
    var passada: float = altura_no_tempo(xz, fase_ondas - intervalo * _velocidade)
    return (futura - passada) / (intervalo * 2.0)

func altura_no_tempo(xz: Vector2, t: float) -> float:
    var p0: Vector2 = _repouso(xz, t)
    return amostra(p0, t).z

func intensidade_em(pos: Vector3) -> float:
    return clampf(agitacao * fator_onda_em(pos) / FORCA_ALTO_MAR, 0.0, 1.0)

## Corrente suave: age no deslocamento, nao aumenta os nos mostrados no velocimetro.
## TESTE: correntes do estudo — deriva de Stokes (na direção da ondulação) + Ekman (45° à esquerda do vento, Hemisfério
## Sul) + litorânea (paralela à praia onde a onda chega torta) + retorno (jato estreito da praia para o mar).
## Igual a corrente_mar() do shader, que faz as marolas andarem com ela.
func corrente_em(pos: Vector3) -> Vector3:
    var p := Vector2(pos.x, pos.z)
    var w: Vector2 = direcao_vento.normalized()
    var cruz := Vector2(-w.y, w.x)
    var swell: Vector2 = (w * 0.75 + cruz * 0.25).normalized()
    var v: Vector2 = swell * (0.03 + 0.20 * pow(agitacao, 1.5))
    v += (w + Vector2(w.y, -w.x)).normalized() * (0.02 + 0.10 * agitacao)
    var ip: Vector3 = ilha_perto(p)
    var d: float = ip.x
    var r := Vector2(ip.y, ip.z)
    var tg := Vector2(-r.y, r.x)
    var cos_t: float = maxf(-swell.dot(r), 0.0)
    var sin_t: float = swell.dot(tg)
    var hr: float = profundidade(p, d)
    v += tg * 2.0 * sin_t * cos_t * (0.15 + 0.45 * agitacao) * (1.0 - smoothstep(2.5, 7.0, hr)) * smoothstep(0.0, 0.4, hr)   # zona de surfe
    v += r * corrente_retorno(p, d) * (0.45 + 0.90 * agitacao)
    v *= lerpf(0.1, 1.0, abrigo_porto(p))
    return Vector3(v.x, 0.0, v.y)

func intensidade() -> float:
    return intensidade_em(barco.global_position) if barco != null else agitacao

func testar_tempestade() -> String:
    _clima_manual = 0
    _tempestade_teste = not _tempestade_teste
    if _tempestade_teste:
        _em_tempestade = true
        _duracao_tempestade = 120.0
        tempestade_comecou.emit()
        return "Tempestade ativada (teste)"
    _em_tempestade = false
    _duracao_tempestade = 0.0
    _espera_tempestade = randf_range(210.0, 350.0)
    tempestade_terminou.emit()
    return "Tempestade desativada"

## Permite que K controle o tempo sem afetar os perfis de ondas testados por F6.
func definir_clima_manual(modo: int) -> void:
    _clima_manual = clampi(modo, 0, 4)
    _tempestade_teste = false
    var anterior: bool = _em_tempestade
    _em_tempestade = _clima_manual == 4
    if _clima_manual == 0:
        _espera_tempestade = randf_range(145.0, 280.0)
    if _em_tempestade and not anterior:
        tempestade_comecou.emit()
    elif anterior and not _em_tempestade:
        tempestade_terminou.emit()

func _atualizar_tempestade(delta: float) -> void:
    if not simulando or _clima_manual != 0:
        return
    if _em_tempestade:
        if not _tempestade_teste:
            _duracao_tempestade -= delta
            if _duracao_tempestade <= 0.0:
                _em_tempestade = false
                _espera_tempestade = randf_range(240.0, 430.0)
                tempestade_terminou.emit()
    else:
        _espera_tempestade -= delta
        if _espera_tempestade <= 0.0:
            _em_tempestade = true
            _duracao_tempestade = randf_range(65.0, 115.0)
            tempestade_comecou.emit()

func alternar_estado() -> String:
    modo_mar = (modo_mar + 1) % ESTADOS.size()
    return ESTADOS[modo_mar]

func resetar_mar() -> void:
    modo_mar = 0
    agitacao = 0.48
    tempestade_nivel = 0.0
    vaga = 0.0
    _em_tempestade = false
    _tempestade_teste = false
    _clima_manual = 0
    _espera_tempestade = randf_range(165.0, 270.0)
    _duracao_tempestade = 0.0
    tempo = 0.0
    fase_ondas = 0.0
    _relogio_rastro = 0.0
    limpar_rastro()
    _atualizar_uniformes()

func limpar_rastro() -> void:
    _proximo = 0
    _relogio_rastro = 0.0
    _tem_ultima_espuma = false
    for i in range(PONTOS_RASTRO):
        _rastro[i] = Vector4.ZERO

func _atualizar_uniformes() -> void:
    # v0.3.15F: altura física corrigida. O valor antigo, multiplicado pela
    # ressaca em alto-mar e por até cinco trens de onda, gerava paredes de
    # água de vários metros e encobria até a cabine do barco.
    # Mantemos o contraste entre costa e oceano, mas com swell navegável.
    _altura = 0.28 + 1.52 * pow(agitacao, 1.23)
    _velocidade = 1.0      # TESTE: dispersão física (fase_ondas em segundos)
    if _material == null:
        return
    picos = lerpf(0.85, 1.45, agitacao)          # v0.9.0: mar agitado = cristas mais pontudas
    _material.set_shader_parameter("altura_ondas", _altura)
    _material.set_shader_parameter("picos", picos)
    _material.set_shader_parameter("velocidade_ondas", _velocidade)
    _material.set_shader_parameter("agitacao_mar", agitacao)
    _material.set_shader_parameter("direcao_vento", direcao_vento)
    _material.set_shader_parameter("quantidade_espuma", lerpf(0.18, 0.49, agitacao))
    _material.set_shader_parameter("tempo_mar", tempo)
    _material.set_shader_parameter("fase_ondas", fase_ondas)
    _material.set_shader_parameter("desl_larga", _desl_larga)
    _material.set_shader_parameter("desl_media", _desl_media)
    _material.set_shader_parameter("desl_fina", _desl_fina)
    _material.set_shader_parameter("fase_vaga", _fase_vaga)
    _material.set_shader_parameter("tempestade_nivel", tempestade_nivel)
    _material.set_shader_parameter("vaga_tempestade", vaga)

func _process(delta: float) -> void:
    tempo += delta
    _atualizar_tempestade(delta)
    var alvo_tempestade: float = 1.0 if _em_tempestade else 0.0
    tempestade_nivel = move_toward(tempestade_nivel, alvo_tempestade, delta / 13.0)
    vaga = A_VAGA * smoothstep(0.15, 1.0, tempestade_nivel)     # v0.9.7: a vaga longa cresce com o temporal
    # Mudanças meteorológicas em centenas de segundos, sem saltos entre os perfis.
    var alvo: float = clampf(0.44 + 0.24 * sin(tempo * 0.0028) + 0.12 * sin(tempo * 0.0079 + 0.7), 0.10, 0.82)
    if modo_mar > 0:
        alvo = VALORES[modo_mar]
    if _clima_manual == 1:  # ensolarado: sem ressaca adicional
        alvo = minf(alvo, 0.35)
    elif _clima_manual == 2:
        alvo = maxf(alvo, 0.38)
    elif _clima_manual == 3:
        alvo = maxf(alvo, 0.62)
    # A tempestade sobrepõe-se ao perfil automático ou manual e decai suavemente.
    alvo = maxf(alvo, lerpf(alvo, 0.99, tempestade_nivel))
    agitacao = lerpf(agitacao, alvo, 1.0 - exp(-0.55 * delta))
    var passo: float = delta * lerpf(0.63, 1.05, agitacao)      # só para as texturas que deslizam
    fase_ondas += delta      # TESTE: ω = √(g·k) nas ondas: a fase anda no tempo real
    direcao_vento = Vector2(cos(-0.57 + tempo * 0.00042), sin(-0.57 + tempo * 0.00042))
    # v0.7.9: o relevo desliza com a velocidade de AGORA (somado aos poucos); as texturas repetem a cada 1,0 de UV
    var cruz := Vector2(-direcao_vento.y, direcao_vento.x)
    _desl_larga = (_desl_larga + direcao_vento * passo * 0.008).posmod(1.0)
    _desl_media = (_desl_media + direcao_vento * passo * (0.012 + agitacao * 0.012)).posmod(1.0)
    _desl_fina = (_desl_fina + (direcao_vento + cruz * 0.24) * passo * (0.045 + agitacao * 0.045)).posmod(1.0)
    _fase_vaga = fposmod(_fase_vaga + passo * (0.10 + agitacao * 0.07), 1.0)
    _atualizar_uniformes()

    if barco == null:
        return
    global_position = Vector3(snappedf(barco.global_position.x, passo), 0.0, snappedf(barco.global_position.z, passo))

    var frente: Vector3 = -barco.global_transform.basis.z
    var fracao: float = clampf(absf(barco.velocidade) / barco.velocidade_maxima, 0.0, 1.0)
    for i in range(PONTOS_RASTRO):
        var r: Vector4 = _rastro[i]
        if r.w > 0.0:
            r.z += delta
            if r.z >= VIDA_RASTRO:
                r = Vector4.ZERO
            _rastro[i] = r
    _relogio_rastro += delta
    # v0.7.0: com o motor de 30 nós a espuma saía em bolhas separadas; mais rápido, pontos mais próximos no tempo
    var intervalo: float = INTERVALO_RASTRO * clampf(7.5 / maxf(absf(barco.velocidade), 0.1), 0.5, 1.0)
    if _relogio_rastro >= intervalo:
        _relogio_rastro = fmod(_relogio_rastro, intervalo)
        if fracao > 0.12:
            var atras: Vector3 = barco.global_position - frente * POPA * signf(barco.velocidade)
            var xz := Vector2(atras.x, atras.z)
            # Só grava novo ponto após deslocamento suficiente: sem círculos de espuma sobrepostos.
            if not _tem_ultima_espuma or _ultima_pos_espuma.distance_to(xz) >= lerpf(0.55, 1.45, fracao):
                _rastro[_proximo] = Vector4(atras.x, atras.z, 0.0, 0.25 + 0.75 * fracao)
                _proximo = (_proximo + 1) % PONTOS_RASTRO
                _ultima_pos_espuma = xz
                _tem_ultima_espuma = true
        else:
            _tem_ultima_espuma = false
    if _material != null:
        _material.set_shader_parameter("barco_pos", Vector2(barco.global_position.x, barco.global_position.z))
        _material.set_shader_parameter("barco_frente", Vector2(frente.x, frente.z).normalized())
        _material.set_shader_parameter("barco_vel", fracao)
        _material.set_shader_parameter("barco_sentido", signf(barco.velocidade))
        _material.set_shader_parameter("impacto_proa", barco.impacto_proa)
        _material.set_shader_parameter("rastro", _rastro)
