"""Nome do barco pintado na boia salva-vidas (Bruma): "ESTRELA" no arco de cima à esquerda e "D'ALVA" à direita,
nos trechos brancos entre as faixas vermelhas. Imagem quadrada que cobre a boia inteira (1 unidade do modelo)."""
import math
from PIL import Image, ImageDraw, ImageFont
S = 1024; K = 2
F = "/home/claude/teste_mar/pescador3d/assets/fontes/PatrickHand-Regular.ttf"
im = Image.new("RGBA", (S * K, S * K), (0, 0, 0, 0))
c = S * K / 2
R = 0.361 * S * K                       # raio do meio da faixa (medido no modelo)
fonte = ImageFont.truetype(F, 92 * K)
TINTA = (26, 34, 64, 235)

def arco(texto, centro_graus, passo_graus):
    n = len(texto)
    for i, ch in enumerate(texto):
        a = math.radians(centro_graus + (i - (n - 1) / 2) * -passo_graus)   # da esquerda para a direita = sentido horário
        x = c + math.cos(a) * R
        y = c - math.sin(a) * R
        letra = Image.new("RGBA", (140 * K, 140 * K), (0, 0, 0, 0))
        d = ImageDraw.Draw(letra)
        b = d.textbbox((0, 0), ch, font=fonte)
        d.text((70 * K - (b[0] + b[2]) / 2, 70 * K - (b[1] + b[3]) / 2), ch, font=fonte, fill=TINTA)
        letra = letra.rotate(math.degrees(a) - 90, resample=Image.BICUBIC)
        im.alpha_composite(letra, (int(x - 70 * K), int(y - 70 * K)))

arco("ESTRELA", 135, 9.0)
arco("D'ALVA", 45, 9.0)
im.resize((S, S), Image.LANCZOS).save("/home/claude/teste_mar/pescador3d/assets/cabine/boia_nome.png")
print("ok boia_nome")
