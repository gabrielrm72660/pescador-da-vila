extends Node3D
## TESTE (14/12): relâmpagos, raios e trovões (estudo em claude/estudo_tempestade_raios.md, itens A a D).
##  A. Relâmpago: clarão nas nuvens. Uma luz direcional azulada (sem sombra) e o céu e a neblina acendendo, em 1 a 3
##     pulsos (re-strikes) em até 0,45 s. Na bruma, às vezes um clarão seco ao longe, sem raio e sem trovão.
##  B. Raio: o canal nuvem→mar, polilinha por deslocamento do ponto médio (16 segmentos) com 1 a 3 galhos, desenhado
##     como fita virada para a câmera, aditiva, sem sombreamento e mais clara que 1 (o glow faz o halo).
##     Cai de 300 a 2500 m do barco; às vezes perto (90 a 300 m), e então acende o mar em volta.
##  C. Trovão em 3 camadas (ferramentas/gerar_sons_trovao.py): estalo (2–10 kHz, 3D, passa-baixa 16000·e^(−d/420)),
##     corpo (100–450 Hz, 20–80 ms depois) e ronco (28–110 Hz, estéreo). Chega d/343 s depois do clarão. Canal
##     "Tempestade" (reverb que molha com a distância, compressor e limitador) manda para o canal "Chuva": o volume
##     "Chuva e trovões" do jogador continua mandando. Raio a menos de 400 m abaixa a chuva 4 dB por 1,2 s.
##  D. A neblina e a bruma acendem junto com o clarão (clima.gd, aplicar_clarao).
## Opção de acessibilidade em Opções > Gráficos: clarões Normais / Suaves (1 pulso, fraco) / Desligados (só som).

const SOM := "res://assets/sons/"
const VEL_SOM := 343.0
const COR_RAIO := Color(2.3, 2.5, 3.1)          # mais que 1: o glow acende em volta
const COR_LUZ := Color(0.72, 0.83, 1.0)          # #b8d4ff do estudo

var jogo: Node
var clima: Node
var som: Node
var claroes: int = 0                              # 0 Normais, 1 Suaves, 2 Desligados (vem de opcoes_graficas.gd)

var _luz: DirectionalLight3D
var _ponto: OmniLight3D
var _malha: ImmediateMesh
var _raio_mi: MeshInstance3D
var _mat: StandardMaterial3D
var _streams: Dictionary = {}
var _bus_estalo: int = -1
var _bus_tempestade: int = -1
var _filtro: AudioEffectLowPassFilter
var _reverb: AudioEffectReverb
var _proximo: float = 16.0
var _proximo_seco: float = 45.0
var _eventos: Array = []                          # sons esperando a vez: [tempo restante, Callable]
var _interferencia: float = 0.0                   # raio perto: radar e bússola falham um instante

# o clarão em andamento
var _t: float = -1.0
var _pulsos: Array = []                           # [início, força, queda]
var _pico: float = 1.0
var _dist: float = 1000.0
var _pos: Vector3
var _dir: Vector3 = Vector3.FORWARD
var _caminhos: Array = []
var _largura: float = 2.0
var _seco: bool = false

func construir(jogo_: Node) -> void:
	jogo = jogo_
	clima = jogo.clima
	som = jogo.som
	name = "Tempestade"
	_luz = DirectionalLight3D.new()
	_luz.name = "Relampago"
	_luz.light_color = COR_LUZ
	_luz.light_energy = 0.0
	_luz.shadow_enabled = false
	_luz.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY   # o céu continua com o sol como LIGHT0 (halo no lugar)
	_luz.light_specular = 0.6
	_luz.visible = false
	add_child(_luz)
	_ponto = OmniLight3D.new()
	_ponto.light_color = COR_LUZ
	_ponto.omni_range = 260.0
	_ponto.omni_attenuation = 1.2
	_ponto.shadow_enabled = false
	_ponto.visible = false
	add_child(_ponto)
	_malha = ImmediateMesh.new()
	_raio_mi = MeshInstance3D.new()
	_raio_mi.name = "Raio"
	_raio_mi.mesh = _malha
	_raio_mi.top_level = true
	_raio_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raio_mi.extra_cull_margin = 16384.0          # a malha muda a cada quadro: nunca descartar por caixa velha
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_color = COR_RAIO
	_mat.disable_fog = true
	_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_raio_mi.visible = false
	add_child(_raio_mi)
	for camada in ["estalo", "corpo", "rumble"]:
		for i in 3:
			var nome := "trovao_%s_%d" % [camada, i + 1]
			if ResourceLoader.exists(SOM + nome + ".ogg"):
				_streams[nome] = load(SOM + nome + ".ogg")
	_preparar_canais()
	if som != null:
		som.trovao_externo = true                   # o trovão antigo (um arquivo só, sem clarão) para de tocar

## Canais: TrovaoEstalo (passa-baixa pela distância) -> Tempestade (reverb, compressor, limitador) -> Chuva.
func _preparar_canais() -> void:
	var chuva: String = "Chuva"
	_bus_tempestade = AudioServer.get_bus_index("Tempestade")
	if _bus_tempestade == -1:
		AudioServer.add_bus()
		_bus_tempestade = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus_tempestade, "Tempestade")
		AudioServer.set_bus_send(_bus_tempestade, chuva)
		_reverb = AudioEffectReverb.new()
		_reverb.room_size = 0.85
		_reverb.damping = 0.45
		_reverb.spread = 1.0
		_reverb.dry = 1.0
		_reverb.wet = 0.3
		AudioServer.add_bus_effect(_bus_tempestade, _reverb)
		var comp := AudioEffectCompressor.new()
		comp.threshold = -6.0
		comp.ratio = 4.0
		comp.attack_us = 5000.0
		comp.release_ms = 180.0
		AudioServer.add_bus_effect(_bus_tempestade, comp)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(_bus_tempestade, lim)
	else:
		_reverb = AudioServer.get_bus_effect(_bus_tempestade, 0) as AudioEffectReverb
	_bus_estalo = AudioServer.get_bus_index("TrovaoEstalo")
	if _bus_estalo == -1:
		AudioServer.add_bus()
		_bus_estalo = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus_estalo, "TrovaoEstalo")
		AudioServer.set_bus_send(_bus_estalo, "Tempestade")
		_filtro = AudioEffectLowPassFilter.new()
		_filtro.cutoff_hz = 8000.0
		AudioServer.add_bus_effect(_bus_estalo, _filtro)
	else:
		_filtro = AudioServer.get_bus_effect(_bus_estalo, 0) as AudioEffectLowPassFilter

## Cópia pequena do raio para a tela inicial compilar o material (scripts/aquecimento.gd).
func aquecer(pai: Node3D) -> void:
	var m := ImmediateMesh.new()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for v in [Vector3(0, 0, 0), Vector3(0.01, 0, 0), Vector3(0, 0.01, 0)]:
		m.surface_set_color(Color(1, 1, 1, 0.02))
		m.surface_add_vertex(v)
	m.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = m
	pai.add_child(mi)

## Quanto o tempo pede raios (0 a 1): o mesmo que a chuva do som.gd.
func forca_tempestade() -> float:
	var f: float = 0.0
	if int(clima.modo_clima) == 3:
		f = 0.64
	elif int(clima.modo_clima) == 4:
		f = 1.0
	if jogo.oceano != null:
		f = maxf(f, float(jogo.oceano.tempestade_nivel))
	return f

## Radar e bússola falham um instante depois de um raio perto (0 a 1).
func interferencia() -> float:
	return _interferencia

func _process(delta: float) -> void:
	_interferencia = maxf(0.0, _interferencia - delta * 0.7)
	var correndo: bool = bool(jogo.iniciado) and not bool(jogo.em_pausa) and not bool(jogo.no_titulo)
	if correndo:
		var f: float = forca_tempestade()
		if f > 0.75:
			_proximo -= delta
			if _proximo <= 0.0:
				disparar(-1.0)
				var k: float = clampf((f - 0.75) / 0.25, 0.0, 1.0)
				_proximo = randf_range(lerpf(26.0, 12.0, k), lerpf(40.0, 24.0, k))
		else:
			_proximo = maxf(_proximo, 8.0)
		# relâmpago de calor: noite de bruma, longe, sem raio e sem trovão
		if f <= 0.75 and float(clima.bruma) > 0.5 and clima.noite() > 0.5 and not bool(clima.bruma_mansa):
			_proximo_seco -= delta
			if _proximo_seco <= 0.0:
				disparar(randf_range(1800.0, 3200.0), true)
				_proximo_seco = randf_range(40.0, 90.0)
	for i in range(_eventos.size() - 1, -1, -1):
		_eventos[i][0] -= delta
		if _eventos[i][0] <= 0.0:
			var acao: Callable = _eventos[i][1]
			_eventos.remove_at(i)
			acao.call()
	_animar(delta)

## Um raio a "dist" metros do barco (<0 sorteia). "seco": só o clarão nas nuvens, sem canal e sem trovão.
## Também pelo painel do desenvolvedor (100, 450 e 1800 m).
func disparar(dist: float = -1.0, seco: bool = false) -> void:
	if dist < 0.0:
		var r: float = randf()
		dist = randf_range(90.0, 150.0) if r < 0.06 else (randf_range(150.0, 300.0) if r < 0.18 else randf_range(300.0, 2500.0))
	_dist = dist
	_seco = seco
	var barco: Node3D = jogo.barco
	var ang: float = randf() * TAU
	_dir = Vector3(sin(ang), 0.0, cos(ang))
	_pos = barco.global_position + _dir * dist
	_pos.y = 0.0
	_pico = lerpf(1.25, 0.32, smoothstep(120.0, 2600.0, dist)) * (0.45 if seco else 1.0)
	# pulsos (re-strikes): até 3 em 0,45 s (no máximo 3 clarões por segundo)
	_pulsos.clear()
	if claroes == 1:
		_pulsos.append([0.0, 0.45, 0.16])
	else:
		_pulsos.append([0.0, 1.0, randf_range(0.06, 0.09)])
		if randf() < 0.85:
			_pulsos.append([randf_range(0.07, 0.13), 0.85, randf_range(0.05, 0.08)])
			if randf() < 0.6:
				_pulsos.append([randf_range(0.22, 0.38), 0.55, randf_range(0.07, 0.11)])
	_t = 0.0
	_caminhos.clear()
	if not seco:
		var topo: Vector3 = _pos + Vector3(randf_range(-60.0, 60.0), randf_range(380.0, 620.0), randf_range(-60.0, 60.0))
		var principal: PackedVector3Array = _caminho(topo, _pos, 4, 0.16)
		_caminhos.append(principal)
		for g in randi_range(1, 3):
			var i0: int = randi_range(3, 9)
			var a: Vector3 = principal[i0]
			var queda: float = (topo.y - _pos.y) * randf_range(0.2, 0.42)
			var lado := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
			_caminhos.append(_caminho(a, a + lado * queda * randf_range(0.4, 0.8) + Vector3.DOWN * queda, 3, 0.2))
		_largura = clampf(dist * 0.0022, 0.6, 7.0)
	# luz: vem do lado do raio, do alto
	var alto: Vector3 = _pos + Vector3.UP * 500.0
	_luz.look_at_from_position(alto, barco.global_position, Vector3.UP if absf(_dir.y) < 0.99 else Vector3.RIGHT)
	if dist < 300.0 and not seco:
		_ponto.global_position = _pos + Vector3.UP * 25.0
	if not seco:
		_agendar_trovao(dist)
		if dist < 150.0:
			_interferencia = 1.0
		elif dist < 300.0:
			_interferencia = 0.5

## Deslocamento do ponto médio: 2^niveis segmentos, cada nível desvia metade do anterior para o lado.
func _caminho(a: Vector3, b: Vector3, niveis: int, aspereza: float) -> PackedVector3Array:
	var pts: Array = [a, b]
	var desvio: float = a.distance_to(b) * aspereza
	for n in niveis:
		var novo: Array = []
		for i in pts.size() - 1:
			novo.append(pts[i])
			var m: Vector3 = (pts[i] + pts[i + 1]) * 0.5
			m += Vector3(randf_range(-1.0, 1.0), randf_range(-0.25, 0.25), randf_range(-1.0, 1.0)) * desvio
			novo.append(m)
		novo.append(pts[-1])
		pts = novo
		desvio *= 0.52
	return PackedVector3Array(pts)

func _brilho(t: float) -> float:
	var b: float = 0.0
	for p in _pulsos:
		var u: float = t - float(p[0])
		if u >= 0.0:
			b += float(p[1]) * (1.0 - exp(-u / 0.006)) * exp(-u / float(p[2]))
	return b

func _animar(_delta: float) -> void:
	if _t < 0.0:
		return
	_t += get_process_delta_time()
	var b: float = _brilho(_t) * _pico
	var fim: bool = _t > 0.9
	var luz_b: float = 0.0 if (claroes == 2 or fim) else b
	_luz.light_energy = 2.6 * luz_b
	_luz.visible = luz_b > 0.003
	clima.aplicar_clarao(luz_b, _dir)
	var perto: bool = _dist < 300.0 and not _seco and claroes != 2
	_ponto.light_energy = 9.0 * luz_b * (1.0 - smoothstep(90.0, 300.0, _dist)) if perto else 0.0
	_ponto.visible = _ponto.light_energy > 0.01
	# o canal fica aceso um pouco além do clarão (resto incandescente); desligado na opção "Desligados"
	var r: float = 0.0 if (_seco or fim) else clampf(_brilho(_t) + (0.25 if _t < 0.5 else 0.0) * exp(-_t / 0.2), 0.0, 1.4)
	if claroes == 2:
		r = 0.0
	elif claroes == 1:
		r *= 0.6
	_desenhar_raio(r)
	if fim:
		_t = -1.0
		_luz.visible = false
		_ponto.visible = false
		clima.aplicar_clarao(0.0, _dir)

func _desenhar_raio(intens: float) -> void:
	_malha.clear_surfaces()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if intens < 0.01 or _caminhos.is_empty() or cam == null:
		_raio_mi.visible = false
		return
	_raio_mi.visible = true
	_raio_mi.global_transform = Transform3D.IDENTITY
	var olho: Vector3 = cam.global_position
	# longe demais para a câmera (Baixa vê até 850 m): o raio é desenhado mais perto e menor, igualzinho na tela
	var horiz: float = Vector2(_pos.x - olho.x, _pos.z - olho.z).length()
	var k: float = minf(1.0, cam.far * 0.78 / maxf(horiz, 1.0))
	var nevoa: float = maxf(0.3, exp(-_dist * float(clima._ceu.environment.fog_density) * 0.15))   # o raio fura a névoa
	_malha.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for c in _caminhos.size():
		var pts: PackedVector3Array = _caminhos[c]
		var galho: bool = c > 0
		for passe in 2:                                    # miolo fino e claro + halo largo e fraco
			var larg: float = _largura * k * (1.0 if passe == 0 else 3.2) * (0.45 if galho else 1.0)
			var alfa: float = intens * nevoa * (1.0 if passe == 0 else 0.22) * (0.55 if galho else 1.0)
			for i in pts.size() - 1:
				var a: Vector3 = olho + (pts[i] - olho) * k
				var b: Vector3 = olho + (pts[i + 1] - olho) * k
				var lado: Vector3 = (b - a).cross(olho - (a + b) * 0.5).normalized()
				var fa: float = 1.0 - (float(i) / pts.size() if galho else 0.0)
				var fb: float = 1.0 - (float(i + 1) / pts.size() if galho else 0.0)
				var la: Vector3 = lado * larg * 0.5 * fa
				var lb: Vector3 = lado * larg * 0.5 * fb
				var ca := Color(1, 1, 1, alfa * fa)
				var cb := Color(1, 1, 1, alfa * fb)
				for v in [[a - la, ca], [a + la, ca], [b + lb, cb], [a - la, ca], [b + lb, cb], [b - lb, cb]]:
					_malha.surface_set_color(v[1])
					_malha.surface_add_vertex(v[0])
	_malha.surface_end()

## Trovão: chega d/343 s depois. Estalo filtrado pela distância, corpo logo atrás, ronco longo; mais reverb longe.
func _agendar_trovao(d: float) -> void:
	if _streams.is_empty():
		return
	var atraso: float = d / VEL_SOM
	var longe: float = smoothstep(150.0, 2500.0, d)
	var mix: Dictionary = som.mix if som != null else {"trovao_forte_db": -15.0, "trovao_fraco_db": -22.0}
	var ronco_db: float = lerpf(float(mix["trovao_forte_db"]), float(mix["trovao_fraco_db"]), longe) + 4.0
	var corpo_db: float = ronco_db + 1.0 - 7.0 * longe
	var estalo_db: float = ronco_db + 6.0 - 32.0 * smoothstep(150.0, 1500.0, d)
	var corte: float = clampf(16000.0 * exp(-d / 420.0), 380.0, 16000.0)
	var molhado: float = lerpf(0.20, 0.75, smoothstep(150.0, 1500.0, d))
	var onde: Vector3 = _pos
	_eventos.append([atraso, func():
		if _filtro != null:
			_filtro.cutoff_hz = corte
		if _reverb != null:
			_reverb.wet = molhado
			_reverb.dry = 1.0 - molhado * 0.5
		if d < 1500.0:
			_tocar3d("estalo", onde, estalo_db, randf_range(0.88, 1.12), "TrovaoEstalo")
		if d < 400.0 and som != null and som.has_method("abaixar_chuva"):
			som.abaixar_chuva(4.0, 1.2)])
	_eventos.append([atraso + randf_range(0.02, 0.08), func(): _tocar3d("corpo", onde, corpo_db, randf_range(0.9, 1.08), "Tempestade")])
	_eventos.append([atraso + randf_range(0.04, 0.16), func(): _tocar2d("rumble", ronco_db, randf_range(0.80, 1.05))])

func _sortear(camada: String) -> AudioStream:
	var opcoes: Array = []
	for i in 3:
		var n := "trovao_%s_%d" % [camada, i + 1]
		if _streams.has(n):
			opcoes.append(_streams[n])
	return opcoes.pick_random() if not opcoes.is_empty() else null

func _tocar3d(camada: String, onde: Vector3, db: float, tom: float, canal: String) -> void:
	var st: AudioStream = _sortear(camada)
	if st == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.bus = canal
	p.volume_db = db
	p.pitch_scale = tom
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED    # o volume já vem da distância (acima)
	p.attenuation_filter_db = 0.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(p)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var olho: Vector3 = cam.global_position if cam != null else jogo.barco.global_position
	p.global_position = olho + (onde - olho).normalized() * 60.0 + Vector3.UP * 20.0   # só a direção importa
	p.finished.connect(p.queue_free)
	p.play()

func _tocar2d(camada: String, db: float, tom: float) -> void:
	var st: AudioStream = _sortear(camada)
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.bus = "Tempestade"
	p.volume_db = db
	p.pitch_scale = tom
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
