"""Mostradores da cabine (Bruma): pintados à mão em aparência, desenhados por código para os números saírem certos.
Gera em assets/cabine/: mostrador_nos.png, mostrador_diesel.png, rosa_ventos.png, ponteiro.png, ponteiro_fino.png."""
import math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = "/home/claude/teste_mar/pescador3d/assets/cabine/"
F = "/home/claude/teste_mar/pescador3d/assets/fontes/PatrickHand-Regular.ttf"
S = 512; K = 4                      # tamanho final e supersample
TINTA = (32, 38, 58, 255)           # nanquim do jogo (#171f30 mais quente)
CREME = (238, 228, 200, 255)
random.seed(7)

def papel(d, n):
    """manchas de guache: pinceladas claras e escuras bem suaves por cima do creme"""
    for _ in range(n):
        x, y = random.uniform(0, S * K), random.uniform(0, S * K)
        r = random.uniform(30, 120) * K / 4
        c = random.choice([(250, 242, 218, 16), (214, 200, 166, 14), (230, 214, 180, 12)])
        d.ellipse((x - r, y - r * 0.5, x + r, y + r * 0.5), fill=c)

def base():
    im = Image.new("RGBA", (S * K, S * K), (0, 0, 0, 0))
    d = ImageDraw.Draw(im, "RGBA")
    m = 10 * K
    d.ellipse((m, m, S * K - m, S * K - m), fill=CREME)
    papel(d, 160)
    # recorte redondo de novo (as manchas passaram da borda)
    masc = Image.new("L", im.size, 0); ImageDraw.Draw(masc).ellipse((m, m, S * K - m, S * K - m), fill=255)
    im.putalpha(masc)
    d = ImageDraw.Draw(im, "RGBA")
    d.ellipse((m + 6 * K, m + 6 * K, S * K - m - 6 * K, S * K - m - 6 * K), outline=TINTA, width=5 * K)
    return im, d

def fonte(px):
    return ImageFont.truetype(F, px * K)

def texto(d, xy, t, px, cor=TINTA):
    f = fonte(px); b = d.textbbox((0, 0), t, font=f)
    d.text((xy[0] - (b[2] + b[0]) / 2, xy[1] - (b[3] + b[1]) / 2), t, font=f, fill=cor)

def arco_marcas(d, a0, a1, n, sub, rot, longo=46, curto=24):
    c = S * K / 2; r = S * K / 2 - 34 * K
    for i in range(n * sub + 1):
        a = math.radians(a0 + (a1 - a0) * i / (n * sub))
        L = longo if i % sub == 0 else curto
        p0 = (c + math.sin(a) * r, c - math.cos(a) * r)
        p1 = (c + math.sin(a) * (r - L * K / 4 * 2), c - math.cos(a) * (r - L * K / 4 * 2))
        d.line((p0, p1), fill=TINTA, width=(5 if i % sub == 0 else 3) * K)
        if i % sub == 0 and rot is not None:
            t = rot[i // sub]
            rr = r - 96 * K
            texto(d, (c + math.sin(a) * rr, c - math.cos(a) * rr), t, 44)

def salvar(im, nome):
    im = im.resize((S, S), Image.LANCZOS)
    im.save(R + nome)
    print("ok", nome)

# velocidade: 0 a 12 nós em 240°
im, d = base()
arco_marcas(d, -120, 120, 6, 4, [str(v) for v in range(0, 13, 2)])
texto(d, (S * K / 2, S * K * 0.70), "NÓS", 40)
salvar(im, "mostrador_nos.png")

# diesel: V (vazio) ... C (cheio), 180°, faixa vermelha no fim
im, d = base()
c = S * K / 2; r = S * K / 2 - 34 * K
d.arc((c - r, c - r, c + r, c + r), start=-180, end=-160, fill=(170, 52, 38, 255), width=22 * K)
arco_marcas(d, -90, 90, 4, 2, ["V", "¼", "½", "¾", "C"])
texto(d, (S * K / 2, S * K * 0.68), "DIESEL", 40)
salvar(im, "mostrador_diesel.png")

# rosa dos ventos (gira com o rumo): N L S O e 8 pontas
im, d = base()
c = S * K / 2
for i in range(72):
    a = math.radians(i * 5); r0 = S * K / 2 - 34 * K; L = (30 if i % 9 == 0 else 14) * K
    d.line(((c + math.sin(a) * r0, c - math.cos(a) * r0), (c + math.sin(a) * (r0 - L), c - math.cos(a) * (r0 - L))), fill=TINTA, width=3 * K)
for i in range(8):
    a = math.radians(i * 45); ponta = (150 if i % 2 == 0 else 105) * K; larg = 26 * K
    p = (c + math.sin(a) * ponta, c - math.cos(a) * ponta)
    e = (c + math.sin(a + math.pi / 2) * larg, c - math.cos(a + math.pi / 2) * larg)
    f = (c + math.sin(a - math.pi / 2) * larg, c - math.cos(a - math.pi / 2) * larg)
    cor = (170, 52, 38, 255) if i == 0 else (TINTA if i % 2 == 0 else (90, 96, 118, 255))
    d.polygon([p, e, (c, c), f], fill=cor)
for t, a in [("N", 0), ("L", 90), ("S", 180), ("O", 270)]:
    rr = S * K / 2 - 100 * K
    texto(d, (c + math.sin(math.radians(a)) * rr, c - math.cos(math.radians(a)) * rr), t, 64, (170, 52, 38, 255) if t == "N" else TINTA)
d.ellipse((c - 16 * K, c - 16 * K, c + 16 * K, c + 16 * K), fill=(186, 146, 70, 255))
salvar(im, "rosa_ventos.png")

# ponteiros: apontando para cima, centro de giro no meio da imagem
def ponteiro(nome, larg, cor):
    im = Image.new("RGBA", (S * K, S * K), (0, 0, 0, 0)); d = ImageDraw.Draw(im, "RGBA"); c = S * K / 2
    d.polygon([(c, 48 * K), (c + larg * K, c), (c, c + 70 * K), (c - larg * K, c)], fill=cor)
    d.ellipse((c - 26 * K, c - 26 * K, c + 26 * K, c + 26 * K), fill=(186, 146, 70, 255))
    salvar(im, nome)
ponteiro("ponteiro.png", 16, (170, 52, 38, 255))
# linha de fé da bússola (marca fixa da proa)
im = Image.new("RGBA", (S * K, S * K), (0, 0, 0, 0)); d = ImageDraw.Draw(im, "RGBA")
d.polygon([(S * K / 2, 8 * K), (S * K / 2 + 22 * K, 60 * K), (S * K / 2 - 22 * K, 60 * K)], fill=(186, 146, 70, 255))
salvar(im, "linha_fe.png")

# ------------------------------------------------------------------ TESTE (15/12): mostradores do formato do encaixe
# Os aros de latão do painel do Tripo não são redondos. O mostrador de nós e o de diesel agora são uma placa do formato
# exato do encaixe (cabine.gd), com o papel cobrindo o quadrado inteiro (sem transparência e sem o círculo de borda):
# o latão vira a moldura. 1024 px (a câmera chega perto).
def base_cheia():
    im = Image.new("RGBA", (S * K, S * K), CREME)
    d = ImageDraw.Draw(im, "RGBA")
    papel(d, 220)
    im.putalpha(255)                  # as manchas gravam o alfa delas; o papel é todo opaco (como no base())
    d = ImageDraw.Draw(im, "RGBA")
    return im, d

def salvar_1024(im, nome):
    im.resize((1024, 1024), Image.LANCZOS).save(R + nome)
    print("ok", nome)

im, d = base_cheia()
arco_marcas(d, -120, 120, 6, 4, [str(v) for v in range(0, 13, 2)])
texto(d, (S * K / 2, S * K * 0.70), "NÓS", 40)
salvar_1024(im, "mostrador_nos_cheio.png")

im, d = base_cheia()
c = S * K / 2; r = S * K / 2 - 34 * K
d.arc((c - r, c - r, c + r, c + r), start=-180, end=-160, fill=(170, 52, 38, 255), width=22 * K)
arco_marcas(d, -90, 90, 4, 2, ["V", "¼", "½", "¾", "C"])
texto(d, (S * K / 2, S * K * 0.68), "DIESEL", 40)
salvar_1024(im, "mostrador_diesel_cheio.png")

# Rosa da bússola de barco (gira): anel de graus (marca a cada 5°, maior a cada 10°, números a cada 30°), letras
# N NE L SE S SO O NO, estrela de 16 pontas no meio. Recortada em círculo (é ela que gira dentro da cuba escura).
VERM = (170, 52, 38, 255); AZUL = (60, 70, 104, 255); AZUL_CL = (112, 122, 150, 255); OURO = (186, 146, 70, 255)
im = Image.new("RGBA", (S * K, S * K), (0, 0, 0, 0))
d = ImageDraw.Draw(im, "RGBA")
c = S * K / 2; R0 = S * K / 2 - 4 * K
d.ellipse((c - R0, c - R0, c + R0, c + R0), fill=CREME)
papel(d, 160)
masc = Image.new("L", im.size, 0); ImageDraw.Draw(masc).ellipse((c - R0, c - R0, c + R0, c + R0), fill=255)
im.putalpha(masc); d = ImageDraw.Draw(im, "RGBA")
# faixa escura do anel de graus
anel_ext = R0 - 6 * K; anel_int = R0 - 64 * K
d.ellipse((c - anel_ext, c - anel_ext, c + anel_ext, c + anel_ext), outline=TINTA, width=4 * K)
d.ellipse((c - anel_int, c - anel_int, c + anel_int, c + anel_int), outline=TINTA, width=3 * K)
for i in range(72):
    a = math.radians(i * 5)
    L = (24 if i % 2 == 0 else 13) * K
    if i % 6 == 0:
        L = 30 * K
    p0 = (c + math.sin(a) * anel_ext, c - math.cos(a) * anel_ext)
    p1 = (c + math.sin(a) * (anel_ext - L), c - math.cos(a) * (anel_ext - L))
    d.line((p0, p1), fill=TINTA, width=(4 if i % 6 == 0 else 3) * K)
for g in range(30, 360, 30):
    if g % 90 == 0:
        continue
    a = math.radians(g); rr = anel_ext - 47 * K
    texto(d, (c + math.sin(a) * rr, c - math.cos(a) * rr), str(g), 26)
# estrela de 16 pontas: 4 cardeais longas (N vermelha), 4 colaterais médias, 8 subcolaterais curtas
for i in range(16):
    a = math.radians(i * 22.5)
    if i % 4 == 0:
        ponta, larg, cor, cor2 = 150 * K, 30 * K, (VERM if i == 0 else AZUL), (128, 36, 26, 255) if i == 0 else TINTA
    elif i % 2 == 0:
        ponta, larg, cor, cor2 = 108 * K, 22 * K, AZUL_CL, AZUL
    else:
        ponta, larg, cor, cor2 = 70 * K, 13 * K, (200, 186, 150, 255), (150, 136, 104, 255)
    p = (c + math.sin(a) * ponta, c - math.cos(a) * ponta)
    e = (c + math.sin(a + math.pi / 2) * larg, c - math.cos(a + math.pi / 2) * larg)
    f = (c + math.sin(a - math.pi / 2) * larg, c - math.cos(a - math.pi / 2) * larg)
    if i % 2 == 1:
        d.polygon([p, e, (c, c), f], fill=cor)
for i in range(16):
    a = math.radians(i * 22.5)
    if i % 2 == 1:
        continue
    if i % 4 == 0:
        ponta, larg = 150 * K, 30 * K
        cor, cor2 = (VERM, (128, 36, 26, 255)) if i == 0 else (AZUL, TINTA)
    else:
        ponta, larg, cor, cor2 = 108 * K, 22 * K, AZUL_CL, AZUL
    p = (c + math.sin(a) * ponta, c - math.cos(a) * ponta)
    e = (c + math.sin(a + math.pi / 2) * larg, c - math.cos(a + math.pi / 2) * larg)
    f = (c + math.sin(a - math.pi / 2) * larg, c - math.cos(a - math.pi / 2) * larg)
    d.polygon([p, e, (c, c)], fill=cor)          # meia ponta clara e meia escura: dá volume de guache
    d.polygon([p, (c, c), f], fill=cor2)
for t, g, px in [("N", 0, 58), ("L", 90, 50), ("S", 180, 50), ("O", 270, 50), ("NE", 45, 28), ("SE", 135, 28), ("SO", 225, 28), ("NO", 315, 28)]:
    a = math.radians(g); rr = anel_int - (34 if len(t) == 1 else 26) * K
    texto(d, (c + math.sin(a) * rr, c - math.cos(a) * rr), t, px, VERM if t == "N" else TINTA)
d.ellipse((c - 15 * K, c - 15 * K, c + 15 * K, c + 15 * K), fill=OURO)
d.ellipse((c - 6 * K, c - 6 * K, c + 6 * K, c + 6 * K), fill=(120, 92, 44, 255))
salvar_1024(im, "bussola_rosa.png")

# linha de fé: fio vermelho fixo do aro até perto do miolo, com um triângulo de latão na ponta de fora
im = Image.new("RGBA", (S * K, S * K), (0, 0, 0, 0)); d = ImageDraw.Draw(im, "RGBA"); c = S * K / 2
d.rectangle((c - 3 * K, 6 * K, c + 3 * K, c - 150 * K), fill=(186, 40, 30, 235))
d.polygon([(c, 40 * K), (c + 20 * K, 2 * K), (c - 20 * K, 2 * K)], fill=OURO)
salvar_1024(im, "bussola_fe.png")
