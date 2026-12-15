"""Tapete gasto da cabine (Bruma): listras tecidas, desbotado no meio onde se pisa, franjas nas pontas."""
import random, math
from PIL import Image, ImageDraw, ImageFilter
random.seed(11)
W, H = 512, 384
im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
cores = [(150, 62, 44), (196, 150, 72), (52, 70, 104), (214, 196, 160), (150, 62, 44), (120, 90, 60)]
y = 22
i = 0
while y < H - 22:
    h = random.choice([10, 14, 22, 30])
    c = cores[i % len(cores)]
    d.rectangle((26, y, W - 26, y + h), fill=c + (255,))
    y += h; i += 1
# trama: riscos finos verticais e horizontais
for x in range(26, W - 26, 3):
    d.line((x, 22, x, H - 22), fill=(0, 0, 0, 22))
for yy in range(22, H - 22, 4):
    d.line((26, yy, W - 26, yy), fill=(255, 255, 255, 14))
# desbotado onde se pisa (meio) e manchas
gasto = Image.new("L", (W, H), 0)
ImageDraw.Draw(gasto).ellipse((W * 0.22, H * 0.2, W * 0.78, H * 0.8), fill=150)
gasto = gasto.filter(ImageFilter.GaussianBlur(40))
claro = Image.new("RGBA", (W, H), (205, 190, 160, 255))
base = im.copy()
im = Image.composite(claro, base, gasto)
im.putalpha(base.getchannel("A"))
d = ImageDraw.Draw(im)
for _ in range(25):
    x, yy, r = random.uniform(40, W - 40), random.uniform(40, H - 40), random.uniform(6, 22)
    d.ellipse((x - r, yy - r * 0.6, x + r, yy + r * 0.6), fill=(60, 45, 30, 26))
# franjas
for x in range(28, W - 28, 6):
    for y0, y1 in [(4, 22), (H - 22, H - 4)]:
        d.line((x + random.uniform(-1, 1), y0 + random.uniform(0, 5), x, y1), fill=(214, 200, 168, 255), width=2)
im.save("/home/claude/teste_mar/pescador3d/assets/cabine/tapete.png")
print("ok tapete")
