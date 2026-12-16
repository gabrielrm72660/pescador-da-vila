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
## v0.9.23 (pedido do Gabriel): de pé, o olho fica na altura das janelas da cabine (1,26 a 1,78 m), para olhar
## para fora, e a pessoa passa na porta (alto a 1,88 m) sem abaixar. A mesma pessoa no convés, que é 10 cm mais baixo.
const OLHO_CABINE := 1.62
const OLHO_PORTA := 1.62
const OLHO_CONVES := 1.52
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

## Começa a andar a partir do timão: levanta do banco e dá um passo para a frente dele (o banco fica atrás).
func levantar() -> void:
	pos = livre_mais_perto(TIMAO + Vector2(0.0, -0.09))
	olho = OLHO_TIMAO

## O ponto livre mais perto de "p" (procura em anéis de 5 cm até 1 m).
func livre_mais_perto(p: Vector2) -> Vector2:
	if livre(p):
		return p
	for anel in range(1, 21):
		var melhor := Vector2.INF
		for k in 16 * anel:
			var a: float = TAU * float(k) / float(16 * anel)
			var q: Vector2 = p + Vector2(cos(a), sin(a)) * PASSO * float(anel)
			if livre(q) and q.distance_to(p) < melhor.distance_to(p):
				melhor = q
		if melhor != Vector2.INF:
			return melhor
	return p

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
	if not livre(pos):                   # nunca fica preso dentro de um obstáculo
		pos = livre_mais_perto(pos)
	var antes := pos
	if d.length() > 0.0001:
		_passo_t += d.length()
		if livre(pos + d):
			pos += d
		elif livre(pos + Vector2(d.x, 0.0)):
			pos += Vector2(d.x, 0.0)
		elif livre(pos + Vector2(0.0, d.y)):
			pos += Vector2(0.0, d.y)
		else:
			# bateu de frente numa quina: escorrega para o lado que estiver livre (30° e 60°, metade do passo)
			for ang in [0.52, -0.52, 1.05, -1.05]:
				var q: Vector2 = d.rotated(ang) * cos(ang)
				if livre(pos + q):
					pos += q
					break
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
		pos = livre_mais_perto(Vector2(PORTA_X, PORTA_Z + 0.32))
	else:
		pos = livre_mais_perto(Vector2(PORTA_X, PORTA_Z - 0.22))

func _ajustar_olho(delta: float) -> void:
	var alvo: float = OLHO_CABINE if dentro_cabine() else OLHO_CONVES
	if absf(pos.y - PORTA_Z) < 0.30 and absf(pos.x - PORTA_X) < 0.30:
		alvo = OLHO_PORTA
	if valor(pos) == 200:
		alvo += 0.06                     # passando por cima de um rolo de corda
	alvo += 0.012 * sin(_passo_t * 9.0)  # o balanço do passo
	olho = lerpf(olho, alvo, 1.0 - exp(-6.0 * delta))

## O olho, em coordenadas do Balanceio.
func olho_local() -> Vector3:
	return Vector3(pos.x, olho, pos.y)
