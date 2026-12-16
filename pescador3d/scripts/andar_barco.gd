extends RefCounted
## TESTE (16/12): andar dentro do barco — a cabine e o convés da popa, em primeira pessoa.
## Tudo em coordenadas do nó Balanceio do barco (x para boreste, z para a popa; a proa é -z), então quem anda balança
## junto com o barco. O que é piso e o que é obstáculo vem de assets/barco/andar_barco.png (1 pixel = 5 cm, de
## x = -1,05 e z = -1,85), assada da malha do barco (ferramentas/sondas/barco_malha.gd + o script em Python descrito em
## LEIA_TESTE_MAR.txt): 255 = livre, 200 = coisa baixa no chão (rolo de corda, rede, soleira: passa por cima), 0 = não.
## A folga do corpo (10 cm) já está na máscara.

const MASCARA := "res://assets/barco/andar_barco.png"
const X0 := -1.05
const Z0 := -1.85
const PASSO := 0.05
const TIMAO := Vector2(0.0, -0.86)          # o olho de quem pilota (Cabine.OLHO + Cabine.DESLOCAMENTO)
const OLHO_TIMAO := 1.58
const PERTO_TIMAO := 0.55                   # a esta distância o T volta a pilotar
const PORTA_Z := 0.29                       # a parede de trás da cabine (a porta fica em x -0,56 a -0,16)
const PORTA_X := -0.36                      # o meio da porta
const PISO_CABINE := 0.53
const PISO_CONVES := 0.43
const OLHO_CABINE := 1.84                   # o teto fica a 2,02: dentro da cabine se anda meio curvado
const OLHO_PORTA := 1.74                    # a porta tem 1,24 m: abaixa a cabeça
const OLHO_CONVES := 2.03
const OLHO_RETRANCA := 1.68                 # agachado embaixo da retranca
const VEL_CABINE := 0.8                     # m/s
const VEL_CONVES := 1.3

var pos := TIMAO
var olho := OLHO_TIMAO
var _livre := PackedByteArray()
var _w := 0
var _h := 0
var _passo_t := 0.0                         # para o balanço da cabeça ao andar

func _init() -> void:
	var tex: Texture2D = load(MASCARA) as Texture2D
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_L8)
	_w = img.get_width()
	_h = img.get_height()
	_livre = img.get_data()

func valor(p: Vector2) -> int:
	var i: int = int(round((p.x - X0) / PASSO))
	var j: int = int(round((p.y - Z0) / PASSO))
	if i < 0 or j < 0 or i >= _w or j >= _h:
		return 0
	return _livre[j * _w + i]

func livre(p: Vector2) -> bool:
	return valor(p) > 100

func dentro_cabine() -> bool:
	return pos.y < PORTA_Z

func perto_do_timao() -> bool:
	return pos.distance_to(TIMAO) < PERTO_TIMAO

## Começa a andar a partir do timão: levanta do banco.
func levantar() -> void:
	pos = TIMAO + Vector2(0.0, 0.06)
	olho = OLHO_TIMAO

## Anda. "entrada" é o WASD (x para a direita, y para a frente), "giro" o rumo do olhar (rad, como cab_giro).
## Devolve true se a pessoa chegou na porta e quer passar (quem chama faz o escurecer e chama atravessar_porta()).
func mover(entrada: Vector2, giro: float, delta: float) -> bool:
	var frente := Vector2(-sin(giro), -cos(giro))
	var direita := Vector2(cos(giro), -sin(giro))
	var vel: float = VEL_CABINE if dentro_cabine() else VEL_CONVES
	var quer: Vector2 = (direita * entrada.x + frente * entrada.y)
	if quer.length() > 1.0:
		quer = quer.normalized()
	var d: Vector2 = quer * vel * delta
	var antes := pos
	if d.length() > 0.0001:
		_passo_t += d.length()
		if livre(pos + d):
			pos += d
		elif livre(pos + Vector2(d.x, 0.0)):
			pos += Vector2(d.x, 0.0)
		elif livre(pos + Vector2(0.0, d.y)):
			pos += Vector2(0.0, d.y)
	# no corredor da porta o corpo é puxado para o meio dela
	if pos.y > PORTA_Z - 0.22 and pos.y < PORTA_Z + 0.22 and absf(pos.x - PORTA_X) < 0.25:
		pos.x = move_toward(pos.x, PORTA_X, 0.6 * delta)
	var cruzou: bool = (antes.y < PORTA_Z) != (pos.y < PORTA_Z)
	if cruzou:
		pos = antes                      # para na porta: quem chama abre, escurece e passa
	_ajustar_olho(delta)
	return cruzou

## Passa pela porta (do lado em que está para o outro), já no meio dela.
func atravessar_porta() -> void:
	if dentro_cabine():
		pos = Vector2(PORTA_X, PORTA_Z + 0.22)
	else:
		pos = Vector2(PORTA_X, PORTA_Z - 0.22)

func _ajustar_olho(delta: float) -> void:
	var alvo: float = OLHO_CABINE if dentro_cabine() else OLHO_CONVES
	if absf(pos.y - PORTA_Z) < 0.30 and absf(pos.x - PORTA_X) < 0.30:
		alvo = OLHO_PORTA
	if not dentro_cabine():
		# a retranca corre pelo meio do convés a 1,80-2,25 m (de z 1,0 à popa): perto dela, abaixa a cabeça
		if pos.y > 0.85:
			alvo = minf(alvo, lerpf(OLHO_RETRANCA, OLHO_CONVES, smoothstep(0.20, 0.50, absf(pos.x))))
		# logo depois da porta passa a beira do teto da cabine (2,05 m)
		if pos.y < 0.75:
			alvo = minf(alvo, 1.90)
	if valor(pos) == 200:
		alvo += 0.06                     # passando por cima de um rolo de corda
	alvo += 0.012 * sin(_passo_t * 9.0)  # o balanço do passo
	olho = lerpf(olho, alvo, 1.0 - exp(-6.0 * delta))

## O olho, em coordenadas do Balanceio.
func olho_local() -> Vector3:
	return Vector3(pos.x, olho, pos.y)
