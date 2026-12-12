"""Imagens da Microsoft Store do Bruma, a partir da arte do ícone (SpriteCook v0.7.6, guache, 1024x1024).

Gera:
  loja/Assets/          ícones do pacote MSIX, com as variações de escala e de tamanho que o Windows usa
                        (menu Iniciar, barra de tarefas, lista de apps, página do app instalado).
  docs/loja/            imagens da página da Store: caixa 1:1 (1080x1080, obrigatória) e pôster 2:3 (720x1080).

Rodar de novo só se a arte mudar:  python ferramentas/loja/gerar_imagens.py   (na pasta pescador3d)
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

RAIZ = Path(__file__).resolve().parents[2]
ARTE = RAIZ / "arte_original" / "spritecook" / "v076" / "icone.png"      # 1024x1024, quadrada, sem cantos
ICONE = RAIZ / "assets" / "marca" / "icone.png"                           # 512x512, cantos arredondados
ICO = RAIZ / "assets" / "marca" / "bruma.ico"                             # 16..256 já desenhados para tamanho pequeno
FONTE = RAIZ / "assets" / "fontes" / "CaveatBrush-Regular.ttf"
ASSETS = RAIZ / "loja" / "Assets"
LISTA = RAIZ / "docs" / "loja"

ESCALAS = {"100": 1.0, "125": 1.25, "150": 1.5, "200": 2.0, "400": 4.0}


def reduzir(im: Image.Image, lado: int) -> Image.Image:
    return im.resize((lado, lado), Image.LANCZOS)


def quadro_ico(lado: int) -> Image.Image:
    ico = Image.open(ICO)
    ico.size = (lado, lado)
    return ico.copy().convert("RGBA")


def com_titulo(im: Image.Image, tam: int, x: int, y: int) -> Image.Image:
    """'Bruma' em Caveat Brush, creme, com sombra fria difusa (como a capa do itch)."""
    w, h = im.size
    f = ImageFont.truetype(str(FONTE), tam)
    mascara = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mascara).text((x, y), "Bruma", font=f, fill=255)
    escuro = Image.new("RGB", (w, h), (14, 24, 34))
    for raio, forca in ((tam * 0.06, 0.70), (tam * 0.019, 0.55)):
        sombra = mascara.filter(ImageFilter.GaussianBlur(raio)).point(lambda v, k=forca: int(v * k))
        im = Image.composite(escuro, im, sombra)
    return Image.composite(Image.new("RGB", (w, h), (244, 232, 204)), im, mascara)


def main() -> None:
    ASSETS.mkdir(parents=True, exist_ok=True)
    LISTA.mkdir(parents=True, exist_ok=True)
    arte = Image.open(ARTE).convert("RGB")
    icone = Image.open(ICONE).convert("RGBA")

    # Ícone de app (lista de apps, barra de tarefas): o ícone de cantos arredondados.
    for q, k in ESCALAS.items():
        reduzir(icone, round(44 * k)).save(ASSETS / f"Square44x44Logo.scale-{q}.png")
        reduzir(icone, round(50 * k)).save(ASSETS / f"StoreLogo.scale-{q}.png")
        reduzir(arte, round(150 * k)).save(ASSETS / f"Square150x150Logo.scale-{q}.png")
    # Tamanhos exatos da barra de tarefas e do Explorer: os quadros do .ico, desenhados para ficar legíveis pequenos.
    for lado in (16, 24, 32, 48, 256):
        im = quadro_ico(lado)
        im.save(ASSETS / f"Square44x44Logo.targetsize-{lado}.png")
        im.save(ASSETS / f"Square44x44Logo.targetsize-{lado}_altform-unplated.png")

    # Página da Store: caixa 1:1 (obrigatória) e pôster 2:3 (recomendado).
    com_titulo(arte.resize((1080, 1080), Image.LANCZOS), 190, 52, 4).save(LISTA / "caixa_1080x1080.png")
    corte = arte.crop((160, 0, 160 + 683, 1024))          # 2:3: o barco inteiro e a torre do farol
    com_titulo(corte.resize((720, 1080), Image.LANCZOS), 150, 40, 12).save(LISTA / "poster_720x1080.png")
    print("ok:", len(list(ASSETS.glob("*.png"))), "ícones em loja/Assets e 2 imagens em docs/loja")


if __name__ == "__main__":
    main()
