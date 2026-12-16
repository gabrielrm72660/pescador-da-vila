#!/usr/bin/env python3
"""Ajustes da v0.9.24 no mapa de pisar do barco (assets/barco/andar_barco.png).

Parte do mapa da v0.9.23 (commit 6028c0a) e aplica:
  1. a rede com boias e o rolo de corda saem da saída da porta (scripts/barco_visual.gd: REDE_DESLOCA, ROLO_DESLOCA):
     libera o lugar antigo e bloqueia o novo (com 10 cm de folga em volta);
  2. o lampião pendurado no teto (cabine.gd, LAMPARINA): bloqueia 30 cm em volta, para o olho não entrar nele;
  3. só sobra a região ligada ao timão (sem ilhas soltas).
Mapa: 1 pixel = 5 cm; coluna 0 em x = -1,05; linha 0 em z = -1,85 (coordenadas do Balanceio, popa em +z).
255 livre, 200 obstáculo baixo (passa por cima), 0 bloqueado.

Uso: python3 ferramentas/andar_mascara_v0924.py
"""
import subprocess, io, sys
import numpy as np
from PIL import Image
from scipy.ndimage import label

ARQ = "assets/barco/andar_barco.png"
P, X0, Z0 = 0.05, -1.05, -1.85
FOLGA = 0.10

base = subprocess.run(["git", "show", "6028c0a:pescador3d/" + ARQ], capture_output=True, check=True).stdout
m = np.asarray(Image.open(io.BytesIO(base))).copy()
xs = X0 + np.arange(m.shape[1]) * P
zs = Z0 + np.arange(m.shape[0]) * P
X, Z = np.meshgrid(xs, zs)
eps = 1e-6

def caixa(x0, x1, z0, z1):
    return (X >= x0 - eps) & (X <= x1 + eps) & (Z >= z0 - eps) & (Z <= z1 + eps)

conves = np.abs(X) < 0.85 - eps                 # entre as amuradas (|x| <= 0,84 no convés)

# 1a) libera o lugar antigo da rede (x -0,88..0,12, z 0,94..1,76) e do rolo (x -0,09..0,49, z 1,16..1,74)
antigo = conves & (caixa(-0.98, 0.84, 1.00, 1.86) | (caixa(-0.60, -0.20, 0.95, 0.95) & (m == 200)))
m[antigo] = 255
# o mastro continua: poste x +-0,07, z 0,67..0,90, mais a folga
m[caixa(-0.17, 0.17, 0.57, 1.00)] = 0
# 1b) rede no lugar novo (+0,75 em x) e rolo (+0,40 em x, +0,80 em z)
m[conves & caixa(-0.12 - FOLGA, 0.88 + FOLGA, 0.94 - FOLGA, 1.76 + FOLGA)] = 0
m[conves & caixa(0.31 - FOLGA, 0.89 + FOLGA, 1.96 - FOLGA, 2.54 + FOLGA)] = 0

# 2) lampião em (0,25; -0,25)
m[np.hypot(X - 0.25, Z + 0.25) <= 0.30 + eps] = 0

# 3) só a região ligada ao ponto em pé atrás do timão (0; -0,95)
livre = m > 100
lab, n = label(livre)
j0 = int(round((-0.95 - Z0) / P)); i0 = int(round((0.0 - X0) / P))
m[(lab != lab[j0, i0])] = 0

Image.fromarray(m.astype(np.uint8), mode="L").save(ARQ)
print("salvo", ARQ, "livres:", int((m > 100).sum()))
for j in range(m.shape[0]):
    z = Z0 + j * P
    if -0.5 < z < 3.0:
        print(f"{z:+.2f} " + "".join("." if v == 255 else ("~" if v == 200 else "#") for v in m[j]))
