#!/usr/bin/env python3
"""v0.9.5: prepara os barcos destruídos da bruma (SpriteCook) para o jogo: assets/texturas/bruma/vulto_*.png.

Entrada: arte_original/spritecook/v095/vulto_{mastro,afundado,esqueleto}.png (2048x1152, fundo transparente).
Cada desenho é recortado no contorno e cortado na linha d'água (o que fica abaixo some no mar), com as últimas
linhas esmaecendo para a borda não ficar reta. Saída com 1024 px de largura.

Imprime, para cada barco, o que vai em VULTOS de scripts/fantasmas.gd:
  largura em metros (escala comum: 13 m = 1940 px do original), altura em metros e a posição da lanterna pintada.

Uso: python3 ferramentas/vultos_spritecook.py   (precisa de numpy e Pillow)
"""
import os
import numpy as np
from PIL import Image

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ORIGEM = os.path.join(RAIZ, "arte_original", "spritecook", "v095")
DESTINO = os.path.join(RAIZ, "assets", "texturas", "bruma")
METROS_POR_PX = 13.0 / 1940.0
LARGURA_SAIDA = 1024
FADE = 28                     # px (no original) esmaecendo até a linha d'água

# linha d'água em px do original: onde o mar corta o casco
LINHA_DAGUA = {"mastro": 960, "afundado": 900, "esqueleto": 900}


def lanterna(a: np.ndarray, m: np.ndarray):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    luz = (r > 200) & (g > 150) & (b < 170) & m & (r - b > 60)
    ys, xs = np.where(luz)
    return float(xs.mean()), float(ys.mean())


def main() -> None:
    for nome, agua in LINHA_DAGUA.items():
        img = Image.open(os.path.join(ORIGEM, "vulto_%s.png" % nome)).convert("RGBA")
        a = np.array(img).astype(np.float32)
        a[..., 3] = np.where(a[..., 3] < 12, 0, a[..., 3])           # tira a poeira quase invisível em volta
        m = a[..., 3] > 40
        ys, xs = np.where(m)
        x0, x1 = max(xs.min() - 8, 0), min(xs.max() + 9, a.shape[1])
        y0, y1 = max(ys.min() - 8, 0), min(agua + 1, a.shape[0])
        lx, ly = lanterna(a, m)
        rec = a[y0:y1, x0:x1].copy()
        h = rec.shape[0]
        rampa = np.clip((h - 1 - np.arange(h)) / FADE, 0.0, 1.0)      # 1 em cima, 0 na linha d'água
        rec[..., 3] *= rampa[:, None]
        out = Image.fromarray(rec.clip(0, 255).astype(np.uint8))
        w_px, h_px = out.size
        out = out.resize((LARGURA_SAIDA, round(h_px * LARGURA_SAIDA / w_px)), Image.LANCZOS)
        out.save(os.path.join(DESTINO, "vulto_%s.png" % nome))
        largura = w_px * METROS_POR_PX
        altura = h_px * METROS_POR_PX
        # lanterna: x a partir do centro (positivo = lado da popa no desenho), y acima da linha d'água
        lan_x = (lx - (x0 + x1) / 2.0) * METROS_POR_PX
        lan_y = (y1 - ly) * METROS_POR_PX
        print('{"tex": "res://assets/texturas/bruma/vulto_%s.png", "largura": %.2f, "altura": %.2f, "lanterna": Vector2(%.2f, %.2f)},'
              % (nome, largura, altura, lan_x, lan_y))


if __name__ == "__main__":
    main()
