extends Node3D
## TESTE (dez/2026): o interior da cabine para pilotar em primeira pessoa (camera_barco.gd, modo "cabine").
## Fica dentro do Balanceio do barco, nas coordenadas do modelo: proa em -Z, popa em +Z, convés em y = 0,5.
## A cabine por fora (barco_visual.gd) tem paredes em x = ±0,84, frente em z = 0,85, fundo em z = 3,05 e teto em
## y = 2,05; por fora as paredes só têm a face de fora, então por dentro elas somem e esta casca faz o lado de dentro,
## com os buracos das 8 janelas no mesmo lugar das molduras de fora.
## Dentro: o painel do leme (Tripo, assets/cabine/painel.glb), o timão (provisório, de peças simples até chegar o do
## Tripo), três mostradores com ponteiro (desenhados por ferramentas/mostradores.py), a telinha do radar e a luz
## da lanterna.

const BarcoVisual = preload("res://scripts/barco_visual.gd")
const DIR := "res://assets/cabine/"

# medidas por dentro (5 cm para dentro das paredes de fora)
const X_PAREDE := 0.80
const Z_FRENTE := 0.89
const Z_FUNDO := 3.01
const Y_CHAO := 0.53
const Y_TETO := 2.02
# janelas da frente por dentro: 45,5 cm de largura (colunas de 4,5 cm), de 1,26 a 1,78 m
const FRENTE_LARG := 0.455
const FRENTE_BAIXO := 1.26
const FRENTE_ALTO := 1.78
## Olho de quem pilota: mais alto e mais perto do vidro que na 1ª versão, para ver mais mar por cima da proa
const OLHO := Vector3(0.0, 1.58, 1.85)
## TESTE (dez/2026): no barco do Tripo a casa do leme fica na frente; o barco põe aqui o quanto a cabine anda.
static var DESLOCAMENTO := Vector3.ZERO

# painel do Tripo (2ª versão, de parede a parede): modelo com 1 m de largura, 0,441 de altura e 0,30 de fundo,
# frente em +Z. Veio com 588 mil triângulos e texturas 4K; foi reduzido para 60 mil e 2K (ferramentas/reduzir_glb.py).
const PAINEL_ESCALA := 1.60                              # 1,60 m de largura: preenche a frente da cabine
const PAINEL_POS := Vector3(0.0, Y_CHAO, Z_FRENTE + 0.15 * 1.60 + 0.005)
# TESTE (15/12): medidos de novo na malha do jogo (60 mil) pela cor da textura: os pontos de latão de cada aro dão o
# plano (PCA); a borda de dentro do latão (o menor raio em cada fatia de 7,5°) dá o círculo. Antes o mostrador tinha
# ~85% da abertura e o centro 1 a 2 mm fora: sobrava uma meia-lua cinza do fundo do copo ("relógios errados").
# Agora o fundo de cada copo é aplainado (o do meio tinha um calombo atrás) e o mostrador tem 95% do raio de dentro,
# 5,5 mm abaixo da borda: a beirada dele some por baixo da parede do aro em volta toda.
const AROS_CENTRO := [Vector3(-0.1274, 0.3785, 0.0204), Vector3(0.0585, 0.3819, 0.0156), Vector3(0.2479, 0.3770, 0.0220)]
const AROS_NORMAL := [Vector3(0.0011, 0.8043, 0.5943), Vector3(0.0040, 0.7955, 0.6060), Vector3(-0.0348, 0.7537, 0.6564)]
const AROS_RAIO := [0.0471, 0.0517, 0.0467]                 # raio por dentro do latão (unidades do modelo)
const MOSTRADOR_FUNDO := -0.0070                   # abaixo do plano do aro (o lábio fica em ~0, o topo em +0,007)
const BEIRA_PLACA := 0.0005                        # a placa passa 0,5 mm do começo do latão; o anel novo cobre a emenda
const COPO_FUNDO := -0.0085
# TESTE (15/12, 3ª): a bússola some "como uma onda" quando o barco balança. A rosa inclinava até 5° em volta da cuba
# e a beira dela (7,8 cm de raio) descia 7 mm, mas só tinha 2,2 mm até o fundo da cuba: o pedaço que afundava
# sumia. Agora a cuba da bússola fica 4 mm mais funda (e o copo do modelo, embaixo dela, também), a rosa gira em
# volta do próprio centro e inclina no máximo 2° (a beira anda ±2,7 mm, sempre entre a cuba e a linha de fé).
const COPO_FUNDO_BUSSOLA := -0.0115
const CUBA_BUSSOLA := MOSTRADOR_FUNDO - 0.0025
const ROSA_ALTURA := 0.0012                    # m acima da altura dos outros mostradores
const ROSA_INCL_MAX := 0.035                        # o fundo aplainado de cada copo
## O aro do Tripo não é redondo: onde começa o latão (os 2 pontos de latão mais perto do meio), em 24 fatias de 15°
## (a partir de -180°, eixos AROS_E1/E2 no plano do aro), de 0,83 a 1,07 do raio de dentro. O copo é aplainado até ali, e um fundo creme com esse contorno
## (2,5 mm por baixo do latão) fica atrás do mostrador redondo: não sobra fresta cinza em lugar nenhum.
const AROS_E1 := [Vector3(1.0000, -0.0009, -0.0007), Vector3(1.0000, -0.0032, -0.0024), Vector3(0.9994, 0.0262, 0.0229)]
const AROS_E2 := [Vector3(0.0000, 0.5943, -0.8043), Vector3(0.0000, 0.6060, -0.7955), Vector3(-0.0000, 0.6568, -0.7542)]
const AROS_PERFIL := [
	[0.0425, 0.0459, 0.0471, 0.0474, 0.0484, 0.0497, 0.0474, 0.0468, 0.0461, 0.0457, 0.0445, 0.0421, 0.0424, 0.0415, 0.0470, 0.0490, 0.0486, 0.0473, 0.0441, 0.0412, 0.0450, 0.0455, 0.0428, 0.0391],
	[0.0468, 0.0510, 0.0522, 0.0498, 0.0500, 0.0521, 0.0528, 0.0544, 0.0549, 0.0551, 0.0512, 0.0497, 0.0468, 0.0488, 0.0483, 0.0466, 0.0498, 0.0514, 0.0515, 0.0475, 0.0503, 0.0488, 0.0430, 0.0469],
	[0.0500, 0.0507, 0.0483, 0.0467, 0.0460, 0.0451, 0.0439, 0.0441, 0.0438, 0.0431, 0.0434, 0.0398, 0.0394, 0.0407, 0.0441, 0.0436, 0.0435, 0.0442, 0.0432, 0.0438, 0.0439, 0.0460, 0.0468, 0.0463]]
## Onde o latão que se vê começa (pontos de latão mais de 4 mm acima do fundo; o raio de 12% deles), 36 fatias de 10°:
## é até ali que o anel novo cobre (passa por cima da emenda papel/latão em volta toda).
const AROS_LABIO := [
	[0.0416, 0.0420, 0.0420, 0.0420, 0.0420, 0.0420, 0.0420, 0.0420, 0.0420, 0.0435, 0.0478, 0.0503, 0.0481, 0.0462, 0.0461, 0.0458, 0.0450, 0.0449, 0.0460, 0.0459, 0.0457, 0.0481, 0.0502, 0.0510, 0.0516, 0.0520, 0.0519, 0.0509, 0.0479, 0.0438, 0.0421, 0.0421, 0.0417, 0.0406, 0.0397, 0.0404],
	[0.0470, 0.0467, 0.0467, 0.0467, 0.0471, 0.0484, 0.0499, 0.0506, 0.0507, 0.0507, 0.0507, 0.0507, 0.0507, 0.0507, 0.0510, 0.0518, 0.0519, 0.0506, 0.0503, 0.0516, 0.0523, 0.0523, 0.0524, 0.0523, 0.0527, 0.0537, 0.0546, 0.0552, 0.0552, 0.0548, 0.0536, 0.0520, 0.0508, 0.0500, 0.0491, 0.0480],
	[0.0471, 0.0471, 0.0471, 0.0471, 0.0469, 0.0467, 0.0464, 0.0459, 0.0453, 0.0447, 0.0454, 0.0466, 0.0473, 0.0479, 0.0474, 0.0482, 0.0499, 0.0474, 0.0446, 0.0468, 0.0484, 0.0475, 0.0461, 0.0454, 0.0461, 0.0464, 0.0459, 0.0454, 0.0449, 0.0443, 0.0443, 0.0462, 0.0490, 0.0491, 0.0476, 0.0471]]
const TAMPO_NORMAL := Vector3(0.0, 0.84, 0.54)           # o tampo inclinado para o piloto

var barco: Node3D
var _timao: Node3D
var _ponteiro_nos: Node3D
var _ponteiro_diesel: Node3D
var _rosa: Node3D
var _rosa_pivo: Node3D              # TESTE (15/12): inclina a rosa (balanço) — a rosa gira dentro dele
var _rosa_ang: float = 0.0
var _rosa_vel: float = 0.0
var _rosa_pronta: bool = false
var _rosa_incl := Vector2.ZERO
var _luz: OmniLight3D
var _luz_painel: OmniLight3D
var _mat_mostrador: Array = []
var _textura_painel: Texture2D = null   # TESTE (15/12): o anel novo usa o latão pintado da textura do painel
var _mat_painel: BaseMaterial3D = null
var _tela_sonda: ShaderMaterial        # TESTE (15/12): o radar do painel virou ecobatímetro (profundidade)
## TESTE (16/12): a manete do motor, na faixa plana da frente do tampo, à direita (unidades do modelo do painel:
## medido na malha, a faixa entre o aro da frente e as caixinhas fica a 0,327-0,337 de altura).
const MANETE_BASE := Vector3(0.375, 0.331, 0.07)
const MANETE_FRENTE := 40.0             # graus para a frente (proa) com toda força
const MANETE_RE := 30.0                 # graus para trás com a ré toda
var _manete_eixo: Node3D
var _manete_ang := 0.0
var _sonda_img: Image
var _sonda_tex: ImageTexture
var _sonda_rotulo: Label3D
var _sonda_t: float = 0.0
var _sonda_escala: float = 30.0
var _sonda_dureza: float = 0.6         # o "duro" do fundo (engrossa a faixa do eco), passeia devagar
var _sonda_peixes: Array = [[0, 0, 0.0], [0, 0, 0.0]]   # dois arcos de peixe: [amostra atual, duração, altura]
const SONDA_AMOSTRAS := 96              # uma a cada 0,2 s: ~19 s de perfil na tela
# TESTE (15/12, 2ª): a sonda deitada como os relógios. A frente da caixinha escura do modelo fica a 38° da vertical
# e os relógios a 53°; a tela vai numa caixa em cunha presa no topo dessa frente (a "dobradiça"), girada até o ângulo
# dos relógios, com o aro de latão no mesmo material e corte dos aros dos relógios. Medidas na escala do modelo.
const SONDA_FACE_C := Vector3(-0.2943, 0.3814, 0.0078)   # centro da frente da caixinha (medido pela cor da textura)
const SONDA_FACE_N := Vector3(0.0130, 0.6186, 0.7856)    # normal dessa frente
const SONDA_DX := 0.003                 # o meio da caixa em cunha, de lado, a partir do centro da frente
const SONDA_DOBRA := 0.034              # a dobradiça: topo da frente da caixinha
const SONDA_LARG := 0.085
const SONDA_ALT := 0.066
const SONDA_ARO := 0.0065               # largura do aro de latão
const SONDA_CANTO := 0.009              # raio do canto (por fora)
const SONDA_FOLGA := 0.004              # a frente nova fica um pouco à frente da caixinha
const SONDA_TELA_H := -0.0012           # altura do vidro em relação à frente (abaixo do aro)

func montar(o_barco: Node3D) -> void:
	barco = o_barco
	name = "Cabine"
	_casca()
	_painel()
	_prateleira()
	_objetos()
	_luzes()

# ---------------------------------------------------------------------------------------------- casca

func _mat_tabuas(cor: Color, textura: String, escala: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(textura)
	m.albedo_color = cor
	m.roughness = 0.92
	m.uv1_scale = Vector3(escala, escala, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

## Um retângulo da parede: origem (canto), eixos u e v (unitários), largura e altura, normal para dentro.
func _quad(st: SurfaceTool, o: Vector3, u: Vector3, v: Vector3, w: float, h: float, n: Vector3) -> void:
	if w <= 0.001 or h <= 0.001:
		return
	var a := o
	var b := o + u * w
	var c := o + u * w + v * h
	var d := o + v * h
	var uv := func(p: Vector3) -> Vector2: return Vector2(p.dot(u), -p.dot(v))
	# a ordem dos vértices depende do lado da normal (Godot: anti-horário visto de frente)
	var frente: bool = u.cross(v).dot(n) > 0.0
	var tri := [a, b, c, a, c, d] if not frente else [a, c, b, a, d, c]
	for p in tri:
		st.set_normal(n)
		st.set_uv(uv.call(p))
		st.add_vertex(p)

## Parede com janelas que ficam todas na mesma faixa de altura (como no Pesqueiro): faixa de baixo, faixa de cima
## e, no meio, os pedaços entre as janelas. furos = [centro ao longo de u, largura]; v0..v1 = altura das janelas.
func _parede(st: SurfaceTool, o: Vector3, u: Vector3, v: Vector3, w: float, h: float, n: Vector3, furos: Array, v0: float, v1: float) -> void:
	if furos.is_empty():
		_quad(st, o, u, v, w, h, n)
		return
	_quad(st, o, u, v, w, v0, n)
	_quad(st, o + v * v1, u, v, w, h - v1, n)
	var ini := 0.0
	var lista := furos.duplicate()
	lista.sort_custom(func(a, b): return a[0] < b[0])
	for f in lista:
		var a: float = f[0] - f[1] * 0.5
		_quad(st, o + u * ini + v * v0, u, v, a - ini, v1 - v0, n)
		ini = f[0] + f[1] * 0.5
	_quad(st, o + u * ini + v * v0, u, v, w - ini, v1 - v0, n)

func _malha(st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	st.generate_tangents()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _casca() -> void:
	var y := func(v: float) -> float: return BarcoVisual.y_cabine(v)
	var alt: float = Y_TETO - Y_CHAO
	var paredes := SurfaceTool.new()
	paredes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var largura: float = X_PAREDE * 2.0
	var comp: float = Z_FUNDO - Z_FRENTE
	# frente (z = Z_FRENTE, olhando para a popa): 3 janelas em x = -0,5 / 0 / 0,5
	# Por dentro as janelas da frente são maiores que as de fora (a casca de fora some perto dos olhos, então não
	# aparece a diferença): colunas de 4,5 cm entre elas, em vez dos 14 cm de antes, e um pouco mais altas.
	var f0: float = FRENTE_BAIXO - Y_CHAO
	var f1: float = FRENTE_ALTO - Y_CHAO
	_parede(paredes, Vector3(-X_PAREDE, Y_CHAO, Z_FRENTE), Vector3.RIGHT, Vector3.UP, largura, alt, Vector3.BACK,
			[[X_PAREDE - 0.5, FRENTE_LARG], [X_PAREDE, FRENTE_LARG], [X_PAREDE + 0.5, FRENTE_LARG]], f0, f1)
	# lados: janelas em z = 1,47 e 2,37
	var s0: float = y.call(1.39) - Y_CHAO
	var s1: float = y.call(1.79) - Y_CHAO
	for lado in [-1.0, 1.0]:
		_parede(paredes, Vector3(X_PAREDE * lado, Y_CHAO, Z_FRENTE), Vector3.BACK, Vector3.UP, comp, alt, Vector3(-lado, 0, 0),
				[[1.47 - Z_FRENTE, 0.46], [2.37 - Z_FRENTE, 0.46]], s0, s1)
	# fundo (porta à esquerda, janela pequena à direita em x = 0,46)
	var t0: float = y.call(1.41) - Y_CHAO
	var t1: float = y.call(1.77) - Y_CHAO
	_parede(paredes, Vector3(-X_PAREDE, Y_CHAO, Z_FUNDO), Vector3.RIGHT, Vector3.UP, largura, alt, Vector3.FORWARD,
			[[0.46 + X_PAREDE, 0.30]], t0, t1)
	_malha(paredes, _mat_tabuas(Color(0.80, 0.72, 0.60), "res://assets/barco/altomar/cabine.png", 0.9))   # dentro é mais escuro que fora
	# teto e chão
	var teto := SurfaceTool.new()
	teto.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(teto, Vector3(-X_PAREDE, Y_TETO, Z_FRENTE), Vector3.RIGHT, Vector3.BACK, largura, comp, Vector3.DOWN)
	_malha(teto, _mat_tabuas(Color(0.66, 0.62, 0.56), "res://assets/barco/altomar/teto.png", 0.9))
	var chao := SurfaceTool.new()
	chao.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(chao, Vector3(-X_PAREDE, Y_CHAO, Z_FRENTE), Vector3.BACK, Vector3.RIGHT, comp, largura, Vector3.UP)
	_malha(chao, _mat_tabuas(Color(0.52, 0.36, 0.22), "res://assets/barco/altomar/cabine.png", 1.4))
	# porta por dentro (tábuas mais escuras) e o banquinho do piloto
	var porta := BarcoVisual._mat(Color(0.40, 0.30, 0.20), 0.9)
	_caixa(Vector3(-0.36, Y_CHAO + 0.62, Z_FUNDO - 0.012), Vector3(0.62, 1.24, 0.02), porta)
	# vidros com chuva (shaders/vidro_chuva.gdshader); o do meio da frente tem o limpador
	for k in 3:
		var x: float = -0.5 + 0.5 * k
		_vidro(Vector3(x, Y_CHAO + (f0 + f1) * 0.5, Z_FRENTE - 0.025), 0.0, Vector2(FRENTE_LARG, f1 - f0), k == 1)
	for lado in [-1.0, 1.0]:
		for z in [1.47, 2.37]:
			_vidro(Vector3((X_PAREDE + 0.025) * lado, Y_CHAO + (s0 + s1) * 0.5, z), -lado * PI * 0.5, Vector2(0.46, s1 - s0), false)
	_vidro(Vector3(0.46, Y_CHAO + (t0 + t1) * 0.5, Z_FUNDO + 0.025), PI, Vector2(0.30, t1 - t0), false)
	_limpador_montar(Vector3(0.0, Y_CHAO + f0 + 0.02, Z_FRENTE - 0.045), f1 - f0)
	# molduras por dentro das 8 janelas (2,2 cm: nas colunas da frente as duas molduras se encostam)
	for k in 3:
		_moldura(Vector3(-0.5 + 0.5 * k, Y_CHAO + (f0 + f1) * 0.5, Z_FRENTE), Vector3.RIGHT, Vector3.BACK, FRENTE_LARG, f1 - f0)
	for lado in [-1.0, 1.0]:
		for z in [1.47, 2.37]:
			_moldura(Vector3(X_PAREDE * lado, Y_CHAO + (s0 + s1) * 0.5, z), Vector3.BACK, Vector3(-lado, 0, 0), 0.46, s1 - s0)
	_moldura(Vector3(0.46, Y_CHAO + (t0 + t1) * 0.5, Z_FUNDO), Vector3.RIGHT, Vector3.FORWARD, 0.30, t1 - t0)
	_acabamentos()
	# peitoril azul-marinho por dentro das janelas da frente, onde apoiam os olhos
	var marinho := BarcoVisual._mat(Color(0.13, 0.19, 0.36), 0.8)
	_caixa(Vector3(0.0, Y_CHAO + f0 - 0.012, Z_FRENTE + 0.02), Vector3(X_PAREDE * 2.0, 0.024, 0.04), marinho)

var _mat_vidros: Array = []
var _limpador: Node3D
var _fase_limpador: float = 0.0
const VEL_LIMPADOR := 2.2           # rad de fase por segundo (uma ida e volta a cada ~2,9 s)
const ABERTURA_LIMPADOR := 1.22     # ±70°
const PARADO_LIMPADOR := 1.52       # parado: quase deitado na borda de baixo

func _vidro(c: Vector3, giro_y: float, tam: Vector2, limpador: bool) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = tam
	mi.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/vidro_chuva.gdshader")
	m.set_shader_parameter("tamanho", tam)
	m.set_shader_parameter("tem_limpador", 1.0 if limpador else 0.0)
	m.set_shader_parameter("vel_limpador", VEL_LIMPADOR)
	m.set_shader_parameter("abertura", ABERTURA_LIMPADOR)
	m.set_shader_parameter("braco", tam.y * 0.86)
	mi.material_override = m
	mi.position = c
	mi.rotation.y = giro_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_mat_vidros.append(m)

## Limpador do vidro do meio: pivô embaixo, no meio, do lado de fora do vidro; braço preto e palheta de borracha.
func _limpador_montar(pivo: Vector3, altura: float) -> void:
	_limpador = Node3D.new()
	_limpador.name = "Limpador"
	_limpador.position = pivo
	add_child(_limpador)
	var preto := BarcoVisual._mat(Color(0.08, 0.08, 0.09), 0.5, 0.4)
	var comp: float = altura * 0.86
	var braco := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.010, comp, 0.006)
	braco.mesh = bm
	braco.position = Vector3(0.0, comp * 0.5, 0.0)
	braco.material_override = preto
	_limpador.add_child(braco)
	var eixo := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.012
	cm.height = 0.02
	eixo.mesh = cm
	eixo.rotation.x = PI * 0.5
	eixo.material_override = preto
	_limpador.add_child(eixo)
	_limpador.rotation.z = PARADO_LIMPADOR            # parado deitado embaixo, à esquerda (visto de dentro)

## Moldura de 4 réguas em volta de um furo: c = centro do furo na face da parede, u = ao longo da parede, n = para
## dentro da cabine; larg e alt do furo.
func _moldura(c: Vector3, u: Vector3, n: Vector3, larg: float, alt: float) -> void:
	var t := 0.022
	var prof := 0.024
	var centro: Vector3 = c + n * (prof * 0.5 - 0.002)
	var mat := _mat_moldura
	var horiz: Vector3 = (u * (larg + 2.0 * t)).abs() + Vector3.UP * t + n.abs() * prof
	var vert: Vector3 = (u * t).abs() + Vector3.UP * (alt + 2.0 * t) + n.abs() * prof
	_caixa(centro + Vector3.UP * (alt * 0.5 + t * 0.5), horiz, mat)
	_caixa(centro - Vector3.UP * (alt * 0.5 + t * 0.5), horiz, mat)
	_caixa(centro + u * (larg * 0.5 + t * 0.5), vert, mat)
	_caixa(centro - u * (larg * 0.5 + t * 0.5), vert, mat)

var _mat_moldura := BarcoVisual._mat(Color(0.15, 0.21, 0.38), 0.75)

## Rodapé, cantoneiras, vigas do teto, maçaneta e tranca da porta, tapete gasto embaixo do banco.
func _acabamentos() -> void:
	var madeira_escura := BarcoVisual._mat(Color(0.36, 0.24, 0.15), 0.85)
	var madeira := BarcoVisual._mat(Color(0.50, 0.35, 0.22), 0.85)
	var latao := BarcoVisual._mat(Color(0.80, 0.62, 0.28), 0.38, 0.75)
	var comp: float = Z_FUNDO - Z_FRENTE
	# rodapé (8 cm) nas laterais e no fundo (fora da porta)
	for lado in [-1.0, 1.0]:
		_caixa(Vector3((X_PAREDE - 0.008) * lado, Y_CHAO + 0.04, (Z_FRENTE + Z_FUNDO) * 0.5), Vector3(0.016, 0.08, comp), madeira_escura)
	_caixa(Vector3(0.34, Y_CHAO + 0.04, Z_FUNDO - 0.008), Vector3(0.92, 0.08, 0.016), madeira_escura)
	# cantoneiras nos 4 cantos
	for x in [-1.0, 1.0]:
		for z in [Z_FRENTE + 0.022, Z_FUNDO - 0.022]:
			_caixa(Vector3((X_PAREDE - 0.022) * x, (Y_CHAO + Y_TETO) * 0.5, z), Vector3(0.045, Y_TETO - Y_CHAO, 0.045), madeira)
	# duas vigas atravessando o teto
	for z in [1.55, 2.45]:
		_caixa(Vector3(0.0, Y_TETO - 0.035, z), Vector3(X_PAREDE * 2.0, 0.07, 0.085), madeira)
	# maçaneta (bola de latão com espelho) e tranca de ferrolho na porta
	var pz: float = Z_FUNDO - 0.03
	_caixa(Vector3(-0.11, Y_CHAO + 0.95, pz + 0.005), Vector3(0.05, 0.12, 0.006), latao)
	var bola := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.024
	sm.height = 0.048
	bola.mesh = sm
	bola.material_override = latao
	bola.position = Vector3(-0.11, Y_CHAO + 0.95, pz - 0.022)
	add_child(bola)
	_caixa(Vector3(-0.13, Y_CHAO + 1.12, pz + 0.002), Vector3(0.11, 0.022, 0.012), latao)       # trilho do ferrolho
	_caixa(Vector3(-0.10, Y_CHAO + 1.12, pz - 0.008), Vector3(0.07, 0.012, 0.012), madeira_escura.duplicate())
	# tapete gasto embaixo do banco
	var tapete := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.78, 0.56)
	tapete.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = load(DIR + "tapete.png")
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.alpha_scissor_threshold = 0.5
	mt.roughness = 1.0
	tapete.material_override = mt
	tapete.position = Vector3(0.0, Y_CHAO + 0.004, 2.18)
	tapete.rotation.y = 0.06
	add_child(tapete)

func _caixa(c: Vector3, tam: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.material_override = mat
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# ---------------------------------------------------------------------------------------------- painel

func _painel() -> void:
	var cena: PackedScene = load(DIR + "painel.glb")
	if cena != null:
		var p: Node3D = cena.instantiate()
		p.name = "Painel"
		p.position = PAINEL_POS
		p.scale = Vector3.ONE * PAINEL_ESCALA
		add_child(p)
		_aplainar_copos(p)
	var s := PAINEL_ESCALA
	# TESTE (15/12): relógios no formato do encaixe ("os relógios na mesma moldura que os encaixes do painel").
	# Nós e diesel: placa de papel com o contorno exato do latão (o latão vira a moldura), ponteiro no centro do
	# encaixe (sem vidro chato: onde o latão é mais baixo a beirada dele aparecia). Bússola: cuba escura do mesmo contorno, a rosa graduada girando dentro (com
	# o atraso e o balanço de uma bússola de verdade), a linha de fé fixa apontando a proa e uma cúpula de vidro.
	for i in 3:
		var n_aro: Vector3 = (AROS_NORMAL[i] as Vector3).normalized()
		var meio: Vector2 = _centro_encaixe(i)
		var c3: Vector3 = (AROS_CENTRO[i] as Vector3) + (AROS_E1[i] as Vector3) * meio.x + (AROS_E2[i] as Vector3) * meio.y
		var suporte := Node3D.new()
		suporte.name = "Relogio%d" % i
		suporte.position = PAINEL_POS + (c3 + n_aro * MOSTRADOR_FUNDO) * s
		suporte.basis = Basis.looking_at(-n_aro, Vector3.UP)   # +Y local = para a proa, como o +E2 do aro
		add_child(suporte)
		_anel(i)
		if i == 1:
			var folga: float = _distancia_encaixe(i, meio, 0.0) + 0.0015  # a beira da rosa fica sempre por baixo do anel

			_placa_encaixe(i, meio, "", 0.0, CUBA_BUSSOLA, Color(0.10, 0.12, 0.17), false)   # a cuba (mais funda)
			_rosa_pivo = Node3D.new()
			_rosa_pivo.position.z = ROSA_ALTURA              # inclina em volta do centro da própria rosa
			suporte.add_child(_rosa_pivo)
			var rosa := _disco("bussola_rosa.png", 2.0 * folga * s)
			rosa.position.z = 0.0
			_rosa_pivo.add_child(rosa)
			_rosa = rosa
			var fe := _disco("bussola_fe.png", 2.0 * folga * s)
			fe.position.z = 0.0055                          # acima da beira da rosa inclinada (3,9 mm)
			suporte.add_child(fe)
			_cupula(i, meio)
		else:
			# o círculo das marcas (0,867 do raio da textura) cabe no encaixe em 3/4 das direções; no resto o latão
			# cobre a ponta das marcas, como uma moldura de verdade
			var r_tex: float = _distancia_encaixe(i, meio, 0.25) * 0.97 / 0.867
			_placa_encaixe(i, meio, ["mostrador_nos_cheio.png", "", "mostrador_diesel_cheio.png"][i], r_tex, MOSTRADOR_FUNDO, Color.WHITE, true)
			var pt := _disco("ponteiro.png", 2.0 * r_tex * 0.95 * s)
			pt.position.z = 0.0015
			suporte.add_child(pt)
			if i == 0:
				_ponteiro_nos = pt
			else:
				_ponteiro_diesel = pt
	_sonda_painel()
	_manete_painel()
	# o timão (provisório de peças simples; o do Tripo entra no lugar)
	_timao = Node3D.new()
	_timao.name = "Timao"
	# na frente do painel, no meio, logo abaixo da borda do tampo (não cobre os mostradores na linha do olho)
	_timao.position = PAINEL_POS + Vector3(0.0, 0.26, 0.15) * s + Vector3(0, 0, 0.07)
	_caixa(PAINEL_POS + Vector3(0.0, 0.26, 0.15) * s + Vector3(0, 0, 0.035), Vector3(0.045, 0.045, 0.07), BarcoVisual._mat(Color(0.80, 0.62, 0.28), 0.38, 0.75))
	add_child(_timao)
	var cena_timao = load(DIR + "timao.glb") if ResourceLoader.exists(DIR + "timao.glb") else null
	if cena_timao != null:
		# timão do Tripo: 1 m de diâmetro, centro em y = 0,5, no plano XY (gira em Z)
		var t: Node3D = cena_timao.instantiate()
		t.scale = Vector3.ONE * 0.32
		t.position = Vector3(0.0, -0.5 * 0.32, 0.0)
		_timao.add_child(t)
	else:
		_timao_provisorio()

## O fundo dos copos do painel do Tripo não é plano (o do meio sobe atrás, e a parede cinza de dentro do aro sobe por
## cima do mostrador): o que fica por dentro do latão (AROS_PERFIL) e acima de COPO_FUNDO desce até ele.
func _raio_latao(a: int, ang: float, tabela: Array = AROS_PERFIL) -> float:
	var perfil: Array = tabela[a]
	var nb: int = perfil.size()
	var x: float = fposmod((ang + PI) / TAU * nb - 0.5, float(nb))
	var b0: int = int(floor(x)) % nb
	var b1: int = (b0 + 1) % nb
	return lerpf(float(perfil[b0]), float(perfil[b1]), x - floor(x))

## Ponto do contorno do latão no plano do aro (a partir do centro medido do aro), na direção "ang".
func _ponto_latao(a: int, ang: float, folga: float = 0.0) -> Vector2:
	return Vector2(cos(ang), sin(ang)) * (_raio_latao(a, ang) + folga)

## O meio do encaixe: o centróide da área do contorno (o aro do Tripo é torto; o círculo ajustado não é o meio).
func _centro_encaixe(a: int) -> Vector2:
	var area := 0.0
	var soma := Vector2.ZERO
	var n := 96
	for k in n:
		var p0 := _ponto_latao(a, -PI + TAU * float(k) / n)
		var p1 := _ponto_latao(a, -PI + TAU * float(k + 1) / n)
		var cr: float = p0.x * p1.y - p1.x * p0.y
		area += cr
		soma += (p0 + p1) * cr
	return soma / (3.0 * area) if absf(area) > 1e-9 else Vector2.ZERO

## Distância do meio até o latão: quantil 0 = a menor, 0,25 = a de 1/4 das direções, etc.
func _distancia_encaixe(a: int, meio: Vector2, quantil: float) -> float:
	var ds: Array = []
	for k in 96:
		ds.append(meio.distance_to(_ponto_latao(a, -PI + TAU * float(k) / 96.0)))
	ds.sort()
	return float(ds[clampi(int(quantil * (ds.size() - 1)), 0, ds.size() - 1)])

## Placa do formato do encaixe (BEIRA_PLACA por baixo do latão), "h" abaixo/acima do plano do aro. Com textura, ela vai
## centrada no meio do encaixe com raio r_tex; sem textura, cor lisa (a cuba da bússola, o vidro).
func _placa_encaixe(a: int, meio: Vector2, textura: String, r_tex: float, h: float, cor: Color, brilha: bool, vidro: bool = false) -> MeshInstance3D:
	var s := PAINEL_ESCALA
	var n: Vector3 = (AROS_NORMAL[a] as Vector3).normalized()
	var e1: Vector3 = AROS_E1[a]
	var e2: Vector3 = AROS_E2[a]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lados := 72
	for k in lados:
		var q0 := _ponto_latao(a, -PI + TAU * float(k) / lados, BEIRA_PLACA)
		var q1 := _ponto_latao(a, -PI + TAU * float(k + 1) / lados, BEIRA_PLACA)
		for q in [meio, q1, q0]:
			st.set_normal(n)
			if r_tex > 0.0:
				st.set_uv(Vector2(0.5 + (q.x - meio.x) / (2.0 * r_tex), 0.5 - (q.y - meio.y) / (2.0 * r_tex)))
			st.add_vertex(PAINEL_POS + ((AROS_CENTRO[a] as Vector3) + e1 * q.x + e2 * q.y + n * h) * s)
	var mi := MeshInstance3D.new()
	mi.name = "Placa%d" % a
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 0.85
	if textura != "":
		m.albedo_texture = load(DIR + textura)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if vidro:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.04
		m.metallic_specular = 0.9
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if brilha:
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = Color.BLACK
		_mat_mostrador.append(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## O anel de latão do relógio (como o aro de fixação de um instrumento de verdade), no formato exato do encaixe: por
## dentro passa 2,5 mm por cima do papel e por fora encosta no latão que se vê do Tripo, cobrindo a emenda, que no
## modelo é torta e afunda em alguns pontos. Pintado com um pedaço de latão da própria textura do painel.
const UV_LATAO := Vector2(0.7886, 0.8813)          # um quadradinho do latão de um aro na textura do painel (2048 px)
func _anel(a: int) -> void:
	var s := PAINEL_ESCALA
	var n: Vector3 = (AROS_NORMAL[a] as Vector3).normalized()
	var e1: Vector3 = AROS_E1[a]
	var e2: Vector3 = AROS_E2[a]
	var lados := 96
	# corte do anel: [fração da largura, altura acima do plano do aro]
	var corte := [[0.0, MOSTRADOR_FUNDO + 0.0011], [0.12, -0.0012], [0.32, 0.0050], [0.55, 0.0068], [0.80, 0.0055], [1.0, 0.0015]]
	var anel: Array = []
	for k in lados + 1:
		var ang: float = -PI + TAU * float(k) / lados
		var dentro: float = _raio_latao(a, ang) - 0.0025
		var fora: float = maxf(_raio_latao(a, ang), _raio_latao(a, ang, AROS_LABIO)) + 0.007   # cobre o lábio todo do Tripo
		var dir := Vector2(cos(ang), sin(ang))
		var linha: Array = []
		for cc in corte:
			var q: Vector2 = dir * lerpf(dentro, fora, float(cc[0]))
			var pos: Vector3 = PAINEL_POS + ((AROS_CENTRO[a] as Vector3) + e1 * q.x + e2 * q.y + n * float(cc[1])) * s
			var vai_volta: float = absf(fposmod(float(k) / lados * 4.0, 2.0) - 1.0)     # sem emenda na volta
			linha.append([pos, UV_LATAO + Vector2(float(cc[0]) - 0.5, vai_volta - 0.5) * 0.012])
		anel.append(linha)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in lados:
		for j in corte.size() - 1:
			var v00: Array = anel[k][j]
			var v01: Array = anel[k][j + 1]
			var v10: Array = anel[k + 1][j]
			var v11: Array = anel[k + 1][j + 1]
			for v in [v00, v10, v01, v01, v10, v11]:
				st.set_uv(v[1])
				st.add_vertex(v[0])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Anel%d" % a
	mi.mesh = st.commit()
	var m: BaseMaterial3D
	if _mat_painel != null:
		m = _mat_painel.duplicate()                    # o mesmo material do painel (mesma luz e mesmo mapa de rugosidade)
		m.normal_enabled = false                       # o relevo do modelo não casa com este anel
	else:
		m = StandardMaterial3D.new()
		m.albedo_color = Color(0.49, 0.39, 0.25)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

## Cúpula de vidro da bússola: nasce no contorno do encaixe, logo abaixo da borda do latão, e sobe 1 cm (escala do
## modelo) no meio, um pouco acima do aro; anéis "travesseiro" (altura 1 - t²), sombreado liso.
func _cupula(a: int, meio: Vector2) -> void:
	var s := PAINEL_ESCALA
	var n: Vector3 = (AROS_NORMAL[a] as Vector3).normalized()
	var e1: Vector3 = AROS_E1[a]
	var e2: Vector3 = AROS_E2[a]
	var base := -0.0012
	var topo := 0.0105
	var aneis := 7
	var lados := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for j in aneis + 1:
		var t: float = 1.0 - float(j) / aneis              # 1 = borda, 0 = meio
		var anel: Array = []
		for k in lados:
			var q: Vector2 = meio + (_ponto_latao(a, -PI + TAU * float(k) / lados, 0.0015) - meio) * t
			var h: float = base + (topo - base) * (1.0 - t * t)
			anel.append(PAINEL_POS + ((AROS_CENTRO[a] as Vector3) + e1 * q.x + e2 * q.y + n * h) * s)
		pts.append(anel)
	for j in aneis:
		for k in lados:
			var k1: int = (k + 1) % lados
			for v in [pts[j][k], pts[j + 1][k], pts[j][k1], pts[j][k1], pts[j + 1][k], pts[j + 1][k1]]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "CupulaBussola"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.86, 0.93, 1.0, 0.10)
	m.roughness = 0.03
	m.metallic_specular = 1.0
	m.rim_enabled = true                              # a beirada do vidro aparece mais (fresnel de pintura)
	m.rim = 0.35
	m.rim_tint = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _aplainar_copos(p: Node3D) -> void:
	for no in p.find_children("*", "MeshInstance3D", true, false):
		var mi := no as MeshInstance3D
		var am := mi.mesh as ArrayMesh
		if am == null:
			continue
		var para_painel: Transform3D = mi.transform          # da malha até a raiz do modelo (fora da árvore ainda)
		var pai: Node = mi.get_parent()
		while pai != null and pai != p:
			if pai is Node3D:
				para_painel = (pai as Node3D).transform * para_painel
			pai = pai.get_parent()
		var de_volta: Transform3D = para_painel.affine_inverse()
		var nova := ArrayMesh.new()
		var mexidos := 0
		for si in am.get_surface_count():
			var arr: Array = am.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for k in vs.size():
				var v: Vector3 = para_painel * vs[k]
				for a in 3:
					var fundo_copo: float = COPO_FUNDO_BUSSOLA if a == 1 else COPO_FUNDO
					var n: Vector3 = (AROS_NORMAL[a] as Vector3).normalized()
					var d: Vector3 = v - (AROS_CENTRO[a] as Vector3)
					if d.length_squared() > 0.0064:          # mais de 8 cm do aro
						continue
					var h: float = d.dot(n)
					if h <= fundo_copo or h > 0.02:
						continue
					var q := Vector2(d.dot(AROS_E1[a]), d.dot(AROS_E2[a]))
					if q.length() < _raio_latao(a, q.angle()) - 0.001:
						vs[k] = de_volta * (v - n * (h - fundo_copo))
						mexidos += 1
						break
			arr[Mesh.ARRAY_VERTEX] = vs
			nova.add_surface_from_arrays(am.surface_get_primitive_type(si), arr)
			nova.surface_set_material(si, am.surface_get_material(si))
			var mp := am.surface_get_material(si) as BaseMaterial3D
			if mp != null and _textura_painel == null:
				_textura_painel = mp.albedo_texture
				_mat_painel = mp
			nova.surface_set_name(si, am.surface_get_name(si))
		if mexidos > 0:
			mi.mesh = nova

## A prateleira do pescador (Tripo: São Pedro com as chaves, caneca, carta, corda e fitinhas) na parede de bombordo,
## entre as duas janelas; o modelo tem 1 m de largura com o encosto em −Z, então gira 90° para encostar na parede.
func _prateleira() -> void:
	if not ResourceLoader.exists(DIR + "mesa.glb"):
		return
	var cena: PackedScene = load(DIR + "mesa.glb")
	var m: Node3D = cena.instantiate()
	var esc := 0.42
	m.scale = Vector3.ONE * esc
	m.rotation.y = PI * 0.5
	m.position = Vector3(-X_PAREDE + 0.257 * esc + 0.01, 1.0, 1.92)
	add_child(m)

## Coloca um modelo do Tripo: escala uniforme, giro em Y e posição da base (o modelo tem a base em y = 0).
func _modelo(arquivo: String, escala: float, giro_y: float, pos: Vector3) -> Node3D:
	if not ResourceLoader.exists(DIR + arquivo):
		return null
	var m: Node3D = (load(DIR + arquivo) as PackedScene).instantiate()
	m.scale = Vector3.ONE * escala
	m.rotation.y = giro_y
	m.position = pos
	add_child(m)
	return m

## Os objetos do Tripo (reduzidos com ferramentas/reduzir_glb.py): banco do piloto, lamparina no teto, capa de chuva
## e chapéu pendurados atrás da porta, canto de pesca no fundo à direita e a boia salva-vidas com o nome do barco.
const LAMPARINA := Vector3(0.25, 0.0, 2.45)       # embaixo da viga de trás (andando, o mapa não deixa chegar a 30 cm)
## v0.9.24: menor (era 0,32): com o olho a 1,62 m ela ficava na altura dos olhos; agora termina a 1,71 m
const LAMPARINA_ESCALA := 0.24
const CAPA_ESCALA := 0.72
const CAPA_Z := 1.919                            # meio da parede entre as janelas de bombordo (1,24-1,70 e 2,14-2,60)
func _objetos() -> void:
	_modelo("banco.glb", 0.55, 0.3, Vector3(0.0, Y_CHAO, 2.18))
	_modelo("lamparina.glb", LAMPARINA_ESCALA, 0.4, Vector3(LAMPARINA.x, Y_TETO - 0.07 - LAMPARINA_ESCALA, LAMPARINA.z))
	# v0.9.24: a capa saiu da porta (andando, passava-se por dentro dela) para a parede de bombordo, entre as duas
	# janelas, ao lado do piloto. Encostada a 2 cm da parede, o alto no mesmo lugar (22 cm abaixo do teto).
	_modelo("capa.glb", CAPA_ESCALA, PI * 0.5, Vector3(-X_PAREDE + 0.02 + 0.144 * CAPA_ESCALA,
			Y_TETO - 0.222 - 0.998 * CAPA_ESCALA, CAPA_Z))
	_modelo("canto.glb", 0.55, -2.52, Vector3(X_PAREDE - 0.30, Y_CHAO, Z_FUNDO - 0.30))
	var boia := _modelo("boia.glb", 0.55, -PI * 0.5, Vector3(X_PAREDE - 0.11 * 0.55 - 0.012, Y_CHAO + 0.15, 1.92))
	if boia != null:
		# o nome pintado: decalque na frente da faixa (centro da boia em y 0,47 do modelo, frente do tubo em z 0,10)
		var nome := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		nome.mesh = qm
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = load(DIR + "boia_nome.png")
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mt.alpha_scissor_threshold = 0.45
		mt.roughness = 0.9
		nome.material_override = mt
		nome.position = Vector3(0.0, 0.47, 0.106)
		nome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		boia.add_child(nome)

## Os eixos da frente nova da sonda (escala do modelo): [centro, e1 (para a direita), e2 (para cima, rampa acima),
## n (para fora)]. A normal é a média dos dois primeiros aros; a frente gira em torno da dobradiça.
func _sonda_eixos() -> Array:
	var nb: Vector3 = SONDA_FACE_N.normalized()
	var e1b: Vector3 = (Vector3.RIGHT - nb * nb.x).normalized()
	var e2b: Vector3 = nb.cross(e1b)
	var ng: Vector3 = ((AROS_NORMAL[0] as Vector3).normalized() + (AROS_NORMAL[1] as Vector3).normalized()).normalized()
	var e1g: Vector3 = (Vector3.RIGHT - ng * ng.x).normalized()
	var e2g: Vector3 = ng.cross(e1g)
	var dobra: Vector3 = SONDA_FACE_C + e1b * SONDA_DX + e2b * SONDA_DOBRA + ng * SONDA_FOLGA
	var centro: Vector3 = dobra - e2g * (SONDA_ALT * 0.5)
	return [centro, e1g, e2g, ng, nb]

## O contorno de um retângulo de cantos redondos: para cada ponto, [centro do canto, direção]. O ponto a uma
## distância r do centro do canto fica no contorno de raio r (r = SONDA_CANTO é a borda de fora).
func _contorno_redondo(meia: Vector2, raio: float, por_canto: int) -> Array:
	var pts: Array = []
	var cantos := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for k in 4:
		var cc: Vector2 = (meia - Vector2(raio, raio)) * (cantos[k] as Vector2)
		for j in por_canto + 1:
			var ang: float = PI * 0.5 * (float(k) + float(j) / por_canto)
			pts.append([cc, Vector2(cos(ang), sin(ang))])
	pts.append(pts[0])
	return pts

## Um triângulo virado para "fora" (o Godot tem a frente no sentido horário).
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, fora: Vector3, uv: Array = []) -> void:
	var ordem := [0, 1, 2]
	if (b - a).cross(c - a).dot(fora) > 0.0:
		ordem = [0, 2, 1]
	var vs := [a, b, c]
	for i in ordem:
		if not uv.is_empty():
			st.set_uv(uv[i])
		st.add_vertex(vs[i])

func _sonda_painel() -> void:
	var s := PAINEL_ESCALA
	var ex: Array = _sonda_eixos()
	var c: Vector3 = ex[0]
	var e1: Vector3 = ex[1]
	var e2: Vector3 = ex[2]
	var n: Vector3 = ex[3]
	var nb: Vector3 = ex[4]
	var meia := Vector2(SONDA_LARG, SONDA_ALT) * 0.5
	var contorno: Array = _contorno_redondo(meia, SONDA_CANTO, 8)
	var no_mundo := func(q: Vector2, h: float) -> Vector3:
		return PAINEL_POS + (c + e1 * q.x + e2 * q.y + n * h) * s
	# a caixa em cunha: a borda da frente (um pouco abaixo do aro) projetada na caixinha do modelo, por trás
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frente: Array = []
	var fundo: Array = []
	for pt in contorno:
		var q: Vector2 = (pt[0] as Vector2) + (pt[1] as Vector2) * (SONDA_CANTO - 0.0008)
		var f: Vector3 = c + e1 * q.x + e2 * q.y - n * 0.003
		var b: Vector3 = f - nb * ((f - SONDA_FACE_C).dot(nb) + 0.002)     # 2 mm para dentro da caixinha
		frente.append(PAINEL_POS + f * s)
		fundo.append(PAINEL_POS + b * s)
	for k in contorno.size() - 1:
		var d: Vector2 = contorno[k][1]
		var fora: Vector3 = e1 * d.x + e2 * d.y
		_tri(st, frente[k], fundo[k], frente[k + 1], fora)
		_tri(st, frente[k + 1], fundo[k], fundo[k + 1], fora)
		_tri(st, no_mundo.call(Vector2.ZERO, -0.003), frente[k], frente[k + 1], n)     # a tampa (atrás da tela)
	st.generate_normals()
	var caixa := MeshInstance3D.new()
	caixa.name = "SondaCaixa"
	caixa.mesh = st.commit()
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.055, 0.065, 0.075)        # baquelite escura, como a caixinha do modelo
	mc.roughness = 0.42
	mc.cull_mode = BaseMaterial3D.CULL_DISABLED
	caixa.material_override = mc
	add_child(caixa)
	# o aro de latão: o mesmo corte dos aros dos relógios, por cima da borda da tela e da caixa
	var corte := [[0.0, -0.0018], [0.12, 0.0012], [0.40, 0.0042], [0.70, 0.0040], [0.92, 0.0020], [1.0, -0.0030]]
	var aro_st := SurfaceTool.new()
	aro_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var linhas: Array = []
	var total: int = contorno.size()
	for k in total:
		var linha: Array = []
		var vai_volta: float = absf(fposmod(float(k) / (total - 1) * 6.0, 2.0) - 1.0)
		for cc in corte:
			var r: float = SONDA_CANTO - SONDA_ARO + SONDA_ARO * float(cc[0])
			var q: Vector2 = (contorno[k][0] as Vector2) + (contorno[k][1] as Vector2) * r
			linha.append([no_mundo.call(q, float(cc[1])), UV_LATAO + Vector2(float(cc[0]) - 0.5, vai_volta - 0.5) * 0.012])
		linhas.append(linha)
	for k in total - 1:
		for j in corte.size() - 1:
			var v00: Array = linhas[k][j]
			var v01: Array = linhas[k][j + 1]
			var v10: Array = linhas[k + 1][j]
			var v11: Array = linhas[k + 1][j + 1]
			_tri(aro_st, v00[0], v10[0], v01[0], n, [v00[1], v10[1], v01[1]])
			_tri(aro_st, v01[0], v10[0], v11[0], n, [v01[1], v10[1], v11[1]])
	aro_st.index()
	aro_st.generate_normals()
	var aro := MeshInstance3D.new()
	aro.name = "SondaAro"
	aro.mesh = aro_st.commit()
	var ma: BaseMaterial3D
	if _mat_painel != null:
		ma = _mat_painel.duplicate()
		ma.normal_enabled = false
	else:
		ma = StandardMaterial3D.new()
		ma.albedo_color = Color(0.49, 0.39, 0.25)
	ma.cull_mode = BaseMaterial3D.CULL_DISABLED
	aro.material_override = ma
	add_child(aro)
	# a tela: a abertura do aro mais um pouquinho por baixo dele
	var abertura := Vector2(SONDA_LARG, SONDA_ALT) - Vector2.ONE * (2.0 * SONDA_ARO - 0.0016)
	_tela_sonda = ShaderMaterial.new()
	_tela_sonda.shader = load("res://shaders/tela_sonda.gdshader")
	_tela_sonda.set_shader_parameter("tamanho", abertura)
	_sonda_img = Image.create(SONDA_AMOSTRAS, 1, false, Image.FORMAT_RGBAF)
	_sonda_img.fill(Color(8.0, 0.0, 0.6, 0.0))
	_sonda_tex = ImageTexture.create_from_image(_sonda_img)
	_tela_sonda.set_shader_parameter("historico", _sonda_tex)
	_tela_sonda.set_shader_parameter("escala", _sonda_escala)
	var suporte := Node3D.new()
	suporte.name = "Sonda"
	suporte.position = no_mundo.call(Vector2.ZERO, SONDA_TELA_H)
	suporte.basis = Basis(e1, e2, n)                    # +X para a direita, +Y rampa acima, +Z para fora
	add_child(suporte)
	var tela := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = abertura * s
	tela.mesh = qm
	tela.material_override = _tela_sonda
	tela.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	suporte.add_child(tela)
	# o rótulo "FUNDO (m)" em cima dos números (os números e a escala são desenhados no shader)
	var fonte: FontFile = (load("res://assets/fontes/PatrickHand-Regular.ttf") as FontFile).duplicate()
	fonte.fallbacks = [load("res://assets/fontes/NotoSansSC-Regular-subset.otf")]      # o rótulo em chinês
	_sonda_rotulo = Label3D.new()
	_sonda_rotulo.font = fonte
	_sonda_rotulo.font_size = 36
	_sonda_rotulo.pixel_size = 0.00016
	_sonda_rotulo.outline_size = 0
	_sonda_rotulo.shaded = false
	_sonda_rotulo.modulate = Color(0.55, 0.80, 0.86)
	_sonda_rotulo.render_priority = 2
	_sonda_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sonda_rotulo.position = Vector3(-abertura.x * 0.5 + 0.0046, abertura.y * 0.5 - 0.0062, 0.0004) * s
	_sonda_rotulo.text = "FUNDO (m)"
	suporte.add_child(_sonda_rotulo)

## A sonda: chamada pela câmera a cada quadro com a profundidade debaixo do barco (m) e um valor > 0 quando há
## cardume perto. O perfil anda uma amostra a cada 0,2 s; a escala acompanha o mais fundo da tela (5, 10, 15, 20,
## 30, 40, 50 ou 60 m); abaixo de 2,5 m a leitura e a borda piscam em vermelho (raso). Com cardume perto passam arcos
## de peixe (até dois ao mesmo tempo), como nas sondas de verdade (o peixe entra e sai do cone do transdutor).
## Histórico: R = profundidade (m), G e A = altura de cada peixe (fração do fundo, 0 = nenhum), B = dureza do fundo.
func sonda(delta: float, profundidade: float, peixe: float) -> void:
	if _sonda_img == null:
		return
	var rotulo: String = preload("res://scripts/idioma.gd").t("FUNDO (m)")
	if _sonda_rotulo != null and _sonda_rotulo.text != rotulo:
		_sonda_rotulo.text = rotulo
	_sonda_t += delta
	if _sonda_t >= 0.2:
		_sonda_t = 0.0
		_sonda_dureza = clampf(_sonda_dureza + randf_range(-0.08, 0.08), 0.25, 1.0)
		var alturas := [0.0, 0.0]
		for i in 2:
			var pe: Array = _sonda_peixes[i]
			if int(pe[1]) == 0 and peixe > 0.0 and profundidade > 3.0 and randf() < (0.16 if i == 0 else 0.07):
				pe[0] = 0
				pe[1] = randi_range(5, 8)
				pe[2] = randf_range(0.25, 0.85)
			if int(pe[1]) > 0:
				var m: float = (float(pe[1]) - 1.0) * 0.5
				var t: float = (float(pe[0]) - m) / maxf(m, 0.5)
				alturas[i] = maxf(float(pe[2]) - 0.07 * (1.0 - t * t), 0.04)   # o arco: mais raso no meio
				pe[0] = int(pe[0]) + 1
				if int(pe[0]) >= int(pe[1]):
					pe[1] = 0
		for x in SONDA_AMOSTRAS - 1:
			_sonda_img.set_pixel(x, 0, _sonda_img.get_pixel(x + 1, 0))
		_sonda_img.set_pixel(SONDA_AMOSTRAS - 1, 0, Color(profundidade, alturas[0], _sonda_dureza, alturas[1]))
		_sonda_tex.update(_sonda_img)
		var maior := 0.0
		for x in SONDA_AMOSTRAS:
			maior = maxf(maior, _sonda_img.get_pixel(x, 0).r)
		var alvo := 60.0
		for e in [5.0, 10.0, 15.0, 20.0, 30.0, 40.0, 50.0, 60.0]:
			if maior * 1.15 <= e:
				alvo = e
				break
		if alvo != _sonda_escala:
			_sonda_escala = alvo
			_tela_sonda.set_shader_parameter("escala", _sonda_escala)
	_tela_sonda.set_shader_parameter("raso", 1.0 if profundidade < 2.5 else 0.0)
	_tela_sonda.set_shader_parameter("leitura", profundidade)

func _disco(textura: String, tamanho: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(tamanho, tamanho)
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + textura)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.roughness = 0.85
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission = Color.BLACK
	_mat_mostrador.append(m)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _timao_provisorio() -> void:
	var madeira := BarcoVisual._mat(Color(0.38, 0.22, 0.12), 0.7)
	var latao := BarcoVisual._mat(Color(0.80, 0.62, 0.28), 0.38, 0.75)
	var aro := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.135
	tm.outer_radius = 0.16
	tm.rings = 32
	tm.ring_segments = 8
	aro.mesh = tm
	aro.rotation.x = PI * 0.5
	aro.material_override = madeira
	_timao.add_child(aro)
	for i in 8:
		var raio := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.011
		cm.bottom_radius = 0.011
		cm.height = 0.36 if i % 2 == 0 else 0.30
		cm.radial_segments = 6
		raio.mesh = cm
		raio.material_override = madeira
		raio.rotation.z = TAU * i / 8.0
		raio.position = Vector3(0, 0, 0)
		_timao.add_child(raio)
	var cubo := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.03
	cc.bottom_radius = 0.03
	cc.height = 0.05
	cubo.mesh = cc
	cubo.rotation.x = PI * 0.5
	cubo.material_override = latao
	_timao.add_child(cubo)

func _luzes() -> void:
	_luz = OmniLight3D.new()                     # a lanterna pendurada no teto, atrás do piloto
	_luz.position = Vector3(LAMPARINA.x, Y_TETO - 0.07 - LAMPARINA_ESCALA * 0.62, LAMPARINA.z)   # no vidro da lamparina
	_luz.light_color = Color(1.0, 0.72, 0.42)
	_luz.omni_range = 2.6
	_luz.light_energy = 0.0
	_luz.shadow_enabled = false
	add_child(_luz)
	_luz_painel = OmniLight3D.new()              # o brilho fraco dos mostradores à noite
	_luz_painel.position = PAINEL_POS + Vector3(0.0, 0.75, 0.55)
	_luz_painel.light_color = Color(0.85, 0.95, 0.80)
	_luz_painel.omni_range = 0.8
	_luz_painel.light_energy = 0.0
	add_child(_luz_painel)

# ---------------------------------------------------------------------------------------------- cada quadro

## nos, fração de diesel, rumo (rad), leme (-1..1), noite (0..1), lanterna acesa, chuva (0..1)
var _painel_f: float = 0.0             # TESTE (15/12): a luz do painel [Y], suavizada
## TESTE (16/12): a manete do painel: base de ferro com a fenda, setor com a marca verde (frente) e vermelha (ré),
## haste cromada e o punho vermelho. Pivota no eixo X da base: para a proa (-Z) é mais força.
func _manete_painel() -> void:
	var s: float = PAINEL_ESCALA
	var raiz := Node3D.new()
	raiz.name = "Manete"
	raiz.position = PAINEL_POS + MANETE_BASE * s
	add_child(raiz)
	var ferro := StandardMaterial3D.new()
	ferro.albedo_color = Color(0.13, 0.13, 0.14)
	ferro.metallic = 0.6
	ferro.roughness = 0.55
	var preto := StandardMaterial3D.new()
	preto.albedo_color = Color(0.02, 0.02, 0.02)
	preto.roughness = 0.9
	var cromo := StandardMaterial3D.new()
	cromo.albedo_color = Color(0.72, 0.72, 0.74)
	cromo.metallic = 0.85
	cromo.roughness = 0.3
	var punho := StandardMaterial3D.new()
	punho.albedo_color = Color(0.70, 0.11, 0.07)
	punho.roughness = 0.45
	var caixa := func(tam: Vector3, pos: Vector3, mat: Material, pai: Node3D) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = tam * s
		mi.mesh = bm
		mi.position = pos * s
		mi.material_override = mat
		pai.add_child(mi)
		return mi
	caixa.call(Vector3(0.050, 0.016, 0.060), Vector3(0.0, 0.008, 0.0), ferro, raiz)          # a base
	caixa.call(Vector3(0.007, 0.0015, 0.048), Vector3(0.0, 0.0165, 0.0), preto, raiz)       # a fenda
	var verde := StandardMaterial3D.new()
	verde.albedo_color = Color(0.20, 0.62, 0.28)
	var vermelho := StandardMaterial3D.new()
	vermelho.albedo_color = Color(0.78, 0.16, 0.10)
	caixa.call(Vector3(0.012, 0.0012, 0.020), Vector3(0.016, 0.0166, -0.013), verde, raiz)  # frente: força
	caixa.call(Vector3(0.012, 0.0012, 0.012), Vector3(0.016, 0.0166, 0.017), vermelho, raiz) # trás: ré
	caixa.call(Vector3(0.012, 0.0012, 0.002), Vector3(0.016, 0.0167, 0.0035), preto, raiz)   # o neutro
	# setor (as duas chapas dos lados, meia-lua) e o eixo que gira
	for lado in [-1.0, 1.0]:
		var ch := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.026 * s
		cm.bottom_radius = 0.026 * s
		cm.height = 0.003 * s
		ch.mesh = cm
		ch.rotation.z = PI * 0.5
		ch.position = Vector3(lado * 0.0055, 0.016, 0.0) * s
		ch.material_override = ferro
		raiz.add_child(ch)
	_manete_eixo = Node3D.new()
	_manete_eixo.position = Vector3(0.0, 0.016, 0.0) * s
	raiz.add_child(_manete_eixo)
	var haste := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.0035 * s
	hm.bottom_radius = 0.0045 * s
	hm.height = 0.080 * s
	haste.mesh = hm
	haste.position = Vector3(0.0, 0.040, 0.0) * s
	haste.material_override = cromo
	_manete_eixo.add_child(haste)
	var bola := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.0115 * s
	sm.height = 0.021 * s
	bola.mesh = sm
	bola.position = Vector3(0.0, 0.086, 0.0) * s
	bola.material_override = punho
	_manete_eixo.add_child(bola)
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A manete do painel segue a do barco (-1 ré toda .. 1 toda força), com um pouco de inércia na mão.
func manete(valor: float, delta: float) -> void:
	if _manete_eixo == null:
		return
	var alvo: float = -deg_to_rad(MANETE_FRENTE) * valor if valor >= 0.0 else -deg_to_rad(MANETE_RE) * valor
	_manete_ang = lerpf(_manete_ang, alvo, 1.0 - exp(-14.0 * delta))
	_manete_eixo.rotation.x = _manete_ang

func atualizar(delta: float, nos: float, diesel: float, rumo: float, leme: float, noite: float, lanterna: bool, chuva: float = 0.0, luz_painel: bool = true) -> void:
	for m in _mat_vidros:
		m.set_shader_parameter("chuva", chuva)
	# limpador: liga com a chuva; parado, volta deitado à esquerda
	if chuva > 0.05:
		_fase_limpador = fmod(_fase_limpador + VEL_LIMPADOR * delta, TAU)
		if _limpador != null:
			_limpador.rotation.z = -ABERTURA_LIMPADOR * sin(_fase_limpador)
	elif _limpador != null:
		_limpador.rotation.z = lerp_angle(_limpador.rotation.z, PARADO_LIMPADOR, 1.0 - exp(-3.0 * delta))
	if not _mat_vidros.is_empty():
		_mat_vidros[1].set_shader_parameter("fase_limpador", _fase_limpador)
	if _ponteiro_nos != null:
		_ponteiro_nos.rotation.z = -deg_to_rad(lerpf(-120.0, 120.0, clampf(absf(nos) / 12.0, 0.0, 1.0)))
	if _ponteiro_diesel != null:
		_ponteiro_diesel.rotation.z = -deg_to_rad(lerpf(-90.0, 90.0, clampf(diesel, 0.0, 1.0)))
	if _rosa != null:
		# a rosa gira ao contrário do barco (o N continua no norte), mas como numa bússola de líquido: atrasa um
		# pouco, passa 5% do ponto e assenta; e balança com o barco (o cartão fica no prumo, a cuba é que inclina)
		if not _rosa_pronta:
			_rosa_ang = rumo
			_rosa_pronta = true
		var dt: float = minf(delta, 0.05)
		var dif: float = wrapf(rumo - _rosa_ang, -PI, PI)
		_rosa_vel += (dif * 10.0 - _rosa_vel * 4.4) * dt
		_rosa_ang = wrapf(_rosa_ang + _rosa_vel * dt, -PI, PI)
		_rosa.rotation.z = _rosa_ang
		if _rosa_pivo != null and barco != null and barco.get("balanceio") != null:
			var bal: Node3D = barco.balanceio
			var alvo_incl := Vector2(clampf(-bal.rotation.x * 0.5, -ROSA_INCL_MAX, ROSA_INCL_MAX), clampf(-bal.rotation.z * 0.5, -ROSA_INCL_MAX, ROSA_INCL_MAX))
			_rosa_incl = _rosa_incl.lerp(alvo_incl, 1.0 - exp(-3.0 * delta))
			_rosa_pivo.rotation = Vector3(_rosa_incl.x, _rosa_incl.y, 0.0)
	if _timao != null:
		_timao.rotation.z = lerp_angle(_timao.rotation.z, -leme * 2.4, 1.0 - exp(-6.0 * delta))
	_luz.light_energy = lerpf(_luz.light_energy, (1.1 if lanterna else 0.0) * noite, 1.0 - exp(-4.0 * delta))
	_painel_f = lerpf(_painel_f, 1.0 if luz_painel else 0.0, 1.0 - exp(-6.0 * delta))
	var brilho_painel: float = maxf(noite, 0.15) * _painel_f      # de dia aceso à mão quase não se vê (o sol)
	_luz_painel.light_energy = 0.35 * brilho_painel
	for m in _mat_mostrador:
		m.emission = Color(0.55, 0.60, 0.48) * 0.35 * brilho_painel
