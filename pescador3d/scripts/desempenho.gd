extends Node
## v0.9.6: registro de quedas de FPS. Quando o jogo passa mais de meio segundo abaixo de 30 FPS, anota num arquivo
## o que estava acontecendo: quanto o quadro levou na placa de vídeo (GPU) e no processador (CPU), onde o barco
## estava, clima, hora, qualidade gráfica, FSR e o tamanho da cena desenhada (objetos, chamadas de desenho).
## Arquivo: user://desempenho.txt (no Windows, %APPDATA%\Pescador\desempenho.txt). Abre pelo menu de gráficos.
## Com isso dá para saber se a queda vem da placa (GPU alto), do processador (CPU alto) ou de outra coisa.

const ARQUIVO := "user://desempenho.txt"
const LIMITE_MS := 1000.0 / 30.0     # abaixo de 30 FPS
const MIN_DURACAO := 0.5             # s: só conta queda que dura (um tranco isolado vai para outra linha)
const TAMANHO_MAX := 200000          # bytes: depois disso o arquivo recomeça (guarda o anterior como .old)

var jogo: Node
var _em_queda: bool = false
var _queda_t: float = 0.0
var _queda_quadros: int = 0
var _soma_ms: float = 0.0
var _soma_gpu: float = 0.0
var _soma_cpu: float = 0.0
var _pior_ms: float = 0.0
var _rapidos: int = 0                # quadros bons seguidos durante uma queda (para saber que acabou)
var _trancos: int = 0                # quadros isolados acima de 100 ms
var _iniciou_sessao: bool = false
var quedas_na_sessao: int = 0

func construir(jogo_: Node) -> void:
	jogo = jogo_
	name = "Desempenho"
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func _process(delta: float) -> void:
	if jogo == null or not bool(jogo.iniciado):
		return
	var ms: float = delta * 1000.0
	var vp: RID = get_viewport().get_viewport_rid()
	var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(vp) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if ms > 100.0 and not _em_queda:
		_trancos += 1
		_escrever("TRANCO  %.0f ms num quadro só (GPU %.1f ms) · %s" % [ms, gpu, _contexto()])
	if ms > LIMITE_MS:
		if not _em_queda:
			_em_queda = true
			_queda_t = 0.0
			_queda_quadros = 0
			_soma_ms = 0.0
			_soma_gpu = 0.0
			_soma_cpu = 0.0
			_pior_ms = 0.0
		_rapidos = 0
	elif _em_queda:
		_rapidos += 1
		if _rapidos >= 20:
			_fechar_queda()
			return
	if _em_queda:
		_queda_t += delta
		_queda_quadros += 1
		_soma_ms += ms
		_soma_gpu += gpu
		_soma_cpu += cpu
		_pior_ms = maxf(_pior_ms, ms)

func _fechar_queda() -> void:
	_em_queda = false
	if _queda_t < MIN_DURACAO or _queda_quadros == 0:
		return
	quedas_na_sessao += 1
	var n: float = float(_queda_quadros)
	var media: float = _soma_ms / n
	var gpu: float = _soma_gpu / n
	var cpu: float = _soma_cpu / n
	var culpa: String = "placa de vídeo (GPU)" if gpu > media * 0.7 else ("processador (CPU)" if cpu > media * 0.6 else "espera/outro (limite de FPS, V-Sync ou o sistema)")
	_escrever("QUEDA  %.1f s a %.0f FPS (pior %.0f ms) · GPU %.1f ms · CPU %.1f ms · provável: %s · %s" % [
			_queda_t, 1000.0 / media, _pior_ms, gpu, cpu, culpa, _contexto()])

func _contexto() -> String:
	var b: Node3D = jogo.barco
	var p: Vector3 = b.global_position
	var g: Node = jogo.graficos
	var info := "pos (%.0f, %.0f) perto de %s · %s · clima %s · chuva %.2f · bruma %.2f · tempestade %.2f" % [
			p.x, p.z, String(jogo.ilha.nome) if jogo.ilha != null else "-", jogo.clima.texto_hora(),
			String(jogo.clima.TIPOS_CLIMA[int(jogo.clima.modo_clima)]), float(jogo.clima.get("_chuva_mar")), float(jogo.clima.bruma),
			float(jogo.oceano.tempestade_nivel) if jogo.oceano != null else 0.0]
	info += " · %s · cais %s · câmera %s" % ["navegando" if not bool(jogo.atracado) else "atracado", "sim" if bool(jogo.atracado) else "não",
			("perto" if bool(jogo.camera_barco.aproximada) else "longe") if jogo.camera_barco != null else "-"]
	info += " · qualidade %d · FSR %d · V-Sync %s · limite %d FPS · janela %dx%d" % [int(g.qualidade), int(g.get("fsr")), "sim" if bool(g.vsync) else "não",
			Engine.max_fps, get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]
	info += " · objetos %d · desenhos %d · triângulos %dk · vultos %d" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			int(jogo.fantasmas.vultos_perto(p, 400.0)) if jogo.fantasmas != null else 0]
	return info

func _escrever(linha: String) -> void:
	var f: FileAccess
	if FileAccess.file_exists(ARQUIVO):
		f = FileAccess.open(ARQUIVO, FileAccess.READ_WRITE)
		if f != null and f.get_length() > TAMANHO_MAX:
			f.close()
			DirAccess.rename_absolute(ProjectSettings.globalize_path(ARQUIVO), ProjectSettings.globalize_path(ARQUIVO + ".old"))
			f = FileAccess.open(ARQUIVO, FileAccess.WRITE)
		elif f != null:
			f.seek_end()
	else:
		f = FileAccess.open(ARQUIVO, FileAccess.WRITE)
	if f == null:
		return
	if not _iniciou_sessao:
		_iniciou_sessao = true
		f.store_line("")
		f.store_line("=== Bruma %s · %s · placa: %s (%s) · %s · %s" % [ProjectSettings.get_setting("application/config/version", ""),
				Time.get_datetime_string_from_system(false, true), RenderingServer.get_video_adapter_name(),
				RenderingServer.get_video_adapter_vendor(), RenderingServer.get_current_rendering_method(), OS.get_processor_name()])
	f.store_line("%s  %s" % [Time.get_time_string_from_system(), linha])
	f.close()

## Caminho do arquivo no computador (para mostrar ao jogador e abrir a pasta).
static func caminho() -> String:
	return ProjectSettings.globalize_path(ARQUIVO)
