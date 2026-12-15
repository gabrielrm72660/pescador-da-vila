"""Mapa topográfico e batimétrico do Bruma (15/12/2026).

Uso:
    1. godot --headless --path . --script res://ferramentas/sondas/topo_amostras.gd
       (amostra o relevo do jogo na área da carta náutica e grava em /tmp/topo/)
    2. python3 ferramentas/mapa_topografico.py [pasta_dados] [pasta_saida]

Gera três folhas PNG:
    mapa_topografico_geral.png        a área inteira da carta náutica (mesma grade: letras embaixo, números à esquerda)
    mapa_topografico_sao_paulo.png    Vila do Porto, Rocas, Conchas, ilhotas, recifes e bancos
    mapa_topografico_sao_pedro.png    São Pedro, Cação, Agulha e o Recife da Agulha

Terra: altura do terreno do jogo. Mar: profundidade do jogo; onde o jogo dá mar aberto, vale o fundo da sonda do painel
(30 a 52 m), que é o que o jogador vê.
"""
import json
import math
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patheffects as pe
import numpy as np
from matplotlib.colors import LinearSegmentedColormap
from matplotlib.patches import Circle, Ellipse, Rectangle
from scipy.ndimage import map_coordinates

DADOS = sys.argv[1] if len(sys.argv) > 1 else "/tmp/topo"
SAIDA = sys.argv[2] if len(sys.argv) > 2 else "/tmp/topo/saida"
PDF = len(sys.argv) > 3 and sys.argv[3] == "pdf"      # PDF de 3 páginas: linhas e textos em vetor, relevo em alta resolução
os.makedirs(SAIDA, exist_ok=True)

meta = json.load(open(os.path.join(DADOS, "meta.json")))
G = meta["geral"]
geral = np.fromfile(os.path.join(DADOS, "geral.f32"), dtype=np.float32).reshape(G["nz"], G["nx"])
X0, Z0 = meta["origem"]
X1, Z1 = meta["fim"]
recortes = []
for r in meta["recortes"]:
    a = np.fromfile(os.path.join(DADOS, r["arq"] + ".f32"), dtype=np.float32).reshape(r["n"], r["n"])
    recortes.append((r, a))

# ---------------------------------------------------------------- cores
PAPEL = "#f4efe3"
TINTA = "#2b2620"
TINTA_SUAVE = "#5e554a"
AZUL_TINTA = "#244e6b"
CLARO = "#e8f1f4"          # texto sobre água funda
# limites das zonas do jogo (jogo.gd zona_ecologica, recifes.gd zona_em, jogo.gd regiao_em)
COR_COSTA = "#f2d16b"      # 150 m: fim da costa
COR_ALTO = "#ffffff"       # 300 m: começa o alto-mar
COR_REC = "#d0453b"
COR_BAN = "#3fa37f"
COR_REGIAO = "#f0a04b"
HALO = [pe.withStroke(linewidth=2.6, foreground="#163652")]
REGIAO_SP = (-1263.0, 151.0, 720.0)
# profundidade: um azul, claro no raso e escuro no fundo (raso esticado: é onde estão recifes e corais)
MAR = LinearSegmentedColormap.from_list("mar", [
    (0.00, "#d9f0ee"), (0.10, "#a9dcdc"), (0.25, "#76c1cc"), (0.45, "#4a9bb6"),
    (0.70, "#2f6f98"), (1.00, "#1b3f66")])
# altitude: tons de terra, claro embaixo e escuro em cima (areia, capim, ocre, marrom)
TERRA = LinearSegmentedColormap.from_list("terra", [
    (0.00, "#efe5c2"), (0.06, "#dfe0b0"), (0.25, "#c3cf93"), (0.50, "#b8b07a"),
    (0.75, "#a88b5f"), (1.00, "#7d5f42")])
PROF_MAX = 52.0
ALT_MAX = 36.0


def elevacao(xmin, zmin, xmax, zmax, res):
    """Raster de elevação (m) da caixa pedida, com res metros por pixel: grade geral + recortes de 1 m por cima."""
    xs = np.arange(xmin, xmax, res)
    zs = np.arange(zmin, zmax, res)
    XX, ZZ = np.meshgrid(xs, zs)
    E = map_coordinates(geral, [(ZZ - Z0) / G["passo"], (XX - X0) / G["passo"]], order=1, mode="nearest")
    for r, a in recortes:
        x0, z0, n = r["x0"], r["z0"], r["n"]
        dentro = (XX >= x0) & (XX <= x0 + n - 1) & (ZZ >= z0) & (ZZ <= z0 + n - 1)
        if not dentro.any():
            continue
        pr = r.get("passo", 1.0)
        dentro = (XX >= x0) & (XX <= x0 + (n - 1) * pr) & (ZZ >= z0) & (ZZ <= z0 + (n - 1) * pr)
        if not dentro.any():
            continue
        v = map_coordinates(a, [(ZZ[dentro] - z0) / pr, (XX[dentro] - x0) / pr], order=1)
        E[dentro] = v
    return xs, zs, E


def colorir(E, res):
    """Cor de cada pixel (mar azul, terra em tons de terra) com sombra de relevo vinda do noroeste."""
    prof = np.clip(-E, 0, PROF_MAX) / PROF_MAX
    alt = np.clip(E, 0, ALT_MAX) / ALT_MAX
    cor_mar = MAR(np.sqrt(prof))[..., :3]
    cor_terra = TERRA(alt)[..., :3]
    terra = E > 0.0
    rgb = np.where(terra[..., None], cor_terra, cor_mar)
    # sombra: forte na terra, de leve no fundo do mar
    gz, gx = np.gradient(E, res)
    exag = np.where(terra, 1.6, 0.6)
    gx, gz = gx * exag, gz * exag
    az, alt_sol = math.radians(315.0), math.radians(45.0)
    lx, lz, ly = math.cos(alt_sol) * math.sin(az), -math.cos(alt_sol) * math.cos(az), math.sin(alt_sol)
    n = np.sqrt(gx * gx + gz * gz + 1.0)
    luz = (-gx * lx - gz * lz + ly) / n
    luz = np.clip(luz, 0, 1)
    sombra = np.where(terra, 0.55 + 0.6 * luz, 0.82 + 0.25 * luz)
    return np.clip(rgb * sombra[..., None], 0, 1)


def letra(i):
    s = ""
    n = i
    while True:
        s = chr(65 + n % 26) + s
        n = n // 26 - 1
        if n < 0:
            return s


def folha(nome_arq, titulo, subtitulo, caixa, res, largura_px, detalhe, grade_jogo=True):
    xmin, zmin, xmax, zmax = caixa
    xs, zs, E = elevacao(xmin, zmin, xmax, zmax, res)
    rgb = colorir(E, res)
    W, H = xmax - xmin, zmax - zmin
    # figura: mapa + margem com legenda à direita
    dpi = 100
    mapa_w = largura_px / dpi
    mapa_h = mapa_w * H / W
    margem_dir = 4.6 if detalhe else 5.2
    fig_w, fig_h = mapa_w + margem_dir + 1.3, mapa_h + 2.4
    fig = plt.figure(figsize=(fig_w, fig_h), dpi=dpi, facecolor=PAPEL)
    ax = fig.add_axes([0.9 / fig_w, 1.0 / fig_h, mapa_w / fig_w, mapa_h / fig_h])
    ax.imshow(rgb, extent=(xmin, xmax, zmax, zmin), interpolation="none" if PDF else "bilinear", zorder=0)
    ax.set_xlim(xmin, xmax)
    ax.set_ylim(zmax, zmin)                       # norte (−z) em cima
    ax.set_facecolor(PAPEL)
    # curvas: no mar 1, 2, 5, 10, 20, 30, 40, 50 m; na terra de 5 em 5 m (de 10 em 10 mais forte); a costa em tinta
    XX, ZZ = np.meshgrid(xs, zs)
    passo = max(1, int(round((1.0 if detalhe else 2.0) / res)))
    Xs, Zs, Es = XX[::passo, ::passo], ZZ[::passo, ::passo], E[::passo, ::passo]
    isob = [-50, -40, -30, -20, -10, -5, -2, -1]
    cs_mar = ax.contour(Xs, Zs, Es, levels=isob, colors=[AZUL_TINTA], linewidths=[0.35 if detalhe else 0.25] * len(isob), alpha=0.55, zorder=2, negative_linestyles="solid")
    niveis_terra = np.arange(5, 40, 5)
    lw = [0.7 if (v % 10 == 0) else 0.35 for v in niveis_terra]
    cs_terra = ax.contour(Xs, Zs, Es, levels=niveis_terra, colors=["#5a4430"], linewidths=lw, alpha=0.55, zorder=3)
    ax.contour(Xs, Zs, Es, levels=[0.0], colors=[TINTA], linewidths=1.1 if detalhe else 0.8, zorder=4)
    if detalhe:
        ax.clabel(cs_terra, levels=[v for v in niveis_terra if v % 10 == 0], fmt="%d", fontsize=7, colors="#4a3828", inline_spacing=2)
        ax.clabel(cs_mar, levels=[-30, -10, -5, -2], fmt=lambda v: "%d" % -v, fontsize=6.5, colors=AZUL_TINTA, inline_spacing=2)
    # ---- zonas do jogo: distância da costa (o jogo mede de um círculo com o raio de cada ilha)
    pz = 4.0
    xz = np.arange(xmin, xmax + pz, pz)
    zz_ = np.arange(zmin, zmax + pz, pz)
    XZ, ZZ_ = np.meshgrid(xz, zz_)
    D = np.full(XZ.shape, np.inf)
    for il in meta["ilhas"]:
        D = np.minimum(D, np.hypot(XZ - il["x"], ZZ_ - il["z"]) - il["raio"])
    ax.contourf(XZ, ZZ_, D, levels=[150, 300], colors=[(1, 1, 1, 0.08)], zorder=1.6)
    cz = ax.contour(XZ, ZZ_, D, levels=[150, 300], colors=[COR_COSTA, COR_ALTO], linewidths=[1.3, 1.8],
                    linestyles=[(0, (6, 3)), (0, (12, 4))], zorder=5.5)
    rotulos = ax.clabel(cz, fmt={150: "150 m · fim da costa", 300: "300 m · alto-mar"}, fontsize=8 if detalhe else 7.5,
                        colors=CLARO, inline=True, inline_spacing=6)
    for t in rotulos:
        t.set_path_effects(HALO)
        t.set_zorder(12)
    # zonas de recife e de banco (para a pesca valem até 45 m além do raio) e onde o casco bate (< 0,95 m)
    for l in meta["locais"]:
        x, z, r = l["x"], l["z"], l["raio"]
        if not (xmin - r - 45 < x < xmax + r + 45 and zmin - r - 45 < z < zmax + r + 45):
            continue
        cor = COR_REC if l["zona"] == "recife" else COR_BAN
        ax.add_patch(Circle((x, z), r + 45.0, fc=cor, ec=cor, alpha=0.16, lw=0, zorder=1.7))
        ax.add_patch(Circle((x, z), r + 45.0, fill=False, ec=cor, lw=1.4, zorder=5.6))
    perto_rec = np.zeros(E.shape, bool)
    for l in meta["locais"]:
        perto_rec |= np.hypot(XX - l["x"], ZZ - l["z"]) < l["raio"] * 1.9 + 12
    for il in meta["ilhas"]:                         # a costa das ilhas não conta: só as pedras do recife
        perto_rec &= np.hypot(XX - il["x"], ZZ - il["z"]) > il["raio"] * 1.35
    if perto_rec.any():
        Eb = np.where(perto_rec, E, -99.0)[::passo, ::passo]
        ax.contour(Xs, Zs, Eb, levels=[-0.95], colors=[COR_REC], linewidths=1.6 if detalhe else 1.0, zorder=5.7)
    # região de São Pedro (cioba e olho-de-boi só nascem dentro dela)
    xr, zr, rr = REGIAO_SP
    ax.add_patch(Circle((xr, zr), rr, fill=False, ec=COR_REGIAO, lw=1.8, ls=(0, (2, 3)), zorder=5.8))
    if not detalhe:
        t = ax.text(xr + rr * 0.72, zr - rr * 0.62, "Região de São Pedro\n(cioba e olho-de-boi)", fontsize=8, color=CLARO,
                    ha="center", va="center", style="italic", zorder=12)
        t.set_path_effects(HALO)
    # sondagens (números de profundidade espalhados, como numa carta náutica)
    if detalhe:
        passo_s = 40.0 if W < 700 else 60.0
        zs_s = np.arange(zmin + passo_s / 2, zmax, passo_s)
        xs_s = np.arange(xmin + passo_s / 2, xmax, passo_s)
    else:                                            # na folha geral, uma sondagem no meio de cada casa da grade
        gm_, (gx0_, gz0_) = meta["grade_m"], meta["origem"]
        zs_s = gz0_ + (np.arange(meta["linhas"]) + 0.5) * gm_
        xs_s = gx0_ + (np.arange(meta["colunas"]) + 0.5) * gm_
        xs_s = xs_s[xs_s < xmax]
    for zz in zs_s:
        for xx in xs_s:
            iz, ix = int((zz - zmin) / res), int((xx - xmin) / res)
            e = E[min(iz, E.shape[0] - 1), min(ix, E.shape[1] - 1)]
            if e < -0.5:
                ax.text(xx, zz, "%d" % round(-e), fontsize=7 if detalhe else 6.5, color=CLARO if e < -18 else AZUL_TINTA,
                        alpha=0.8, ha="center", va="center", style="italic", zorder=5)
    # recifes e bancos
    for l in meta["locais"]:
        x, z, r = l["x"], l["z"], l["raio"]
        if not (xmin - r < x < xmax + r and zmin - r < z < zmax + r):
            continue
        ax.add_patch(Circle((x, z), r, fill=False, ls=(0, (3, 2)), lw=1.0, ec="#8a2f2a" if l["zona"] == "recife" else "#2e6b5a", zorder=6))
        ax.text(x, z + max(r, 30) + (8 if detalhe else 14), l["nome"], fontsize=9 if detalhe else 8, color="#6e2a24" if l["zona"] == "recife" else "#245a4b",
                ha="center", va="top", style="italic", zorder=8,
                bbox=dict(boxstyle="round,pad=0.2", fc=PAPEL, ec="none", alpha=0.85))
    # ilhas: ruas, casas, trilha, cais, farol, ponto mais alto, nome
    for il in meta["ilhas"]:
        x, z, r = il["x"], il["z"], il["raio"]
        if not (xmin - r < x < xmax + r and zmin - r < z < zmax + r):
            continue
        if detalhe:
            for rua in il["ruas"]:
                p = np.array(rua["pts"])
                if len(p) >= 2:
                    ax.plot(p[:, 0], p[:, 1], "-", color="#6b6259", lw=2.0 if rua["tipo"] == "calcada" else 1.4, solid_capstyle="round", zorder=6)
            for c in il["casas"]:
                cor = "#b5442e" if c[2] in ("capela", "armazem", "mercado") else "#c96f4a"
                ax.add_patch(Rectangle((c[0] - 2.6, c[1] - 2.6), 5.2, 5.2, fc=cor, ec="#5a2a1c", lw=0.4, zorder=7))
            if il["trilha"]:
                p = np.array(il["trilha"])
                ax.plot(p[:, 0], p[:, 1], ls=(0, (2.5, 1.5)), color="#7a4a24", lw=1.3, zorder=6)
        if il["cais"]:
            c = il["cais"]
            ax.plot([c[0], c[2]], [c[1], c[3]], "-", color="#5a3b22", lw=3.0 if detalhe else 2.0, solid_capstyle="butt", zorder=7)
            if detalhe:
                ax.text(c[2], c[3], "  cais", fontsize=8.5, color=CLARO, va="center", ha="left", zorder=8)
        # ponto mais alto
        iz0, iz1 = int((max(z - r, zmin) - zmin) / res), int((min(z + r, zmax) - zmin) / res)
        ix0, ix1 = int((max(x - r, xmin) - xmin) / res), int((min(x + r, xmax) - xmin) / res)
        sub = E[iz0:iz1, ix0:ix1]
        if sub.size and sub.max() > 2:
            k = np.unravel_index(np.argmax(sub), sub.shape)
            px, pz = xmin + (ix0 + k[1]) * res, zmin + (iz0 + k[0]) * res
            if not il["farol"]:
                ax.plot(px, pz, "^", ms=5 if detalhe else 3.5, color=TINTA, zorder=8)
            ax.text(px + (5 if detalhe else 12), pz, "%d m" % round(sub.max()), fontsize=8 if detalhe else 6.5, color=TINTA, va="center", zorder=8)
        if il["farol"]:
            fx, fz = il["farol"]
            ax.plot(fx, fz, marker="*", ms=12 if detalhe else 8, color="#f2c14e", mec=TINTA, mew=0.8, zorder=9)
            if detalhe:
                ax.text(fx, fz - 8, "farol", fontsize=8, color=TINTA, ha="center", va="bottom", zorder=9)
        ax.text(x, z - r - (6 if detalhe else 14), il["nome"], fontsize=13 if detalhe else 9, weight="bold", color=TINTA,
                ha="center", va="bottom", zorder=10, bbox=dict(boxstyle="round,pad=0.2", fc=PAPEL, ec="none", alpha=0.7))
    # boias (cores IALA, Região B)
    estilo = {"Boia_bombordo": ("s", "#2f8a3e", "1 · bombordo"), "Boia_boreste": ("^", "#c0392b", "2 · boreste"),
              "Boia_seguro": ("o", "#e9e2d6", "águas seguras"), "Boia_perigo": ("D", "#1f1f1f", "perigo isolado")}
    for b in meta["boias"]:
        if xmin < b["x"] < xmax and zmin < b["z"] < zmax and b["nome"] in estilo:
            mk, cor, rot = estilo[b["nome"]]
            ax.plot(b["x"], b["z"], marker=mk, ms=8 if detalhe else 5, color=cor, mec="#b8312a" if b["nome"] in ("Boia_seguro", "Boia_perigo") else TINTA, mew=1.2, zorder=9)
            if detalhe:
                ax.text(b["x"] + 7, b["z"], rot, fontsize=8, color=CLARO, va="center", zorder=9)
    # nomes dos arquipélagos (na folha geral)
    if not detalhe:
        grupos = {}
        for il in meta["ilhas"]:
            if il["arquipelago"]:
                grupos.setdefault(il["arquipelago"], []).append((il["x"], il["z"], il["raio"]))
        for nome, pts in grupos.items():
            p = np.array(pts)
            if "Pedro" in nome:
                zt = (p[:, 1] - p[:, 2]).min() - 400          # em cima do arquipélago, em alto-mar livre (fora das linhas)
            else:
                zt = zmin + 45                                # na faixa de cima, em água livre (acima das sondagens)
            ax.text(p[:, 0].mean(), zt, " ".join(nome.upper()), fontsize=13, color=CLARO, ha="center", va="center",
                    zorder=10, fontstyle="italic", alpha=0.9)
    # grade da carta náutica: casas de 200 m, letras embaixo (A na esquerda), números à esquerda (1 embaixo)
    gm = meta["grade_m"]
    gx0, gz0 = meta["origem"]
    nlin = meta["linhas"]
    for i in range(meta["colunas"] + 1):
        xg = gx0 + i * gm
        if xmin <= xg <= xmax:
            ax.axvline(xg, color="#ffffff", lw=0.5, alpha=0.28, zorder=11)
    for j in range(nlin + 1):
        zg = gz0 + j * gm
        if zmin <= zg <= zmax:
            ax.axhline(zg, color="#ffffff", lw=0.5, alpha=0.28, zorder=11)
    ax.set_xticks([gx0 + (i + 0.5) * gm for i in range(meta["colunas"]) if xmin <= gx0 + (i + 0.5) * gm <= xmax])
    ax.set_xticklabels([letra(i) for i in range(meta["colunas"]) if xmin <= gx0 + (i + 0.5) * gm <= xmax], fontsize=11 if not detalhe else 13, color=TINTA)
    ax.set_yticks([gz0 + (j + 0.5) * gm for j in range(nlin) if zmin <= gz0 + (j + 0.5) * gm <= zmax])
    ax.set_yticklabels([str(nlin - j) for j in range(nlin) if zmin <= gz0 + (j + 0.5) * gm <= zmax], fontsize=11 if not detalhe else 13, color=TINTA)
    ax.tick_params(length=0, pad=6)
    for s in ax.spines.values():
        s.set_color(TINTA)
        s.set_linewidth(1.2)
    # coordenadas do jogo (x, z) nas bordas de cima e da direita, para quem mexe no código
    sec = ax.secondary_xaxis("top")
    passo_c = 500 if not detalhe else (100 if W < 700 else 200)
    sec.set_xticks(np.arange(math.ceil(xmin / passo_c) * passo_c, xmax, passo_c))
    sec.tick_params(labelsize=7, colors=TINTA_SUAVE, length=3)
    sec.set_xlabel("x (m)", fontsize=7, color=TINTA_SUAVE, labelpad=2)
    secy = ax.secondary_yaxis("right")
    secy.set_yticks(np.arange(math.ceil(zmin / passo_c) * passo_c, zmax, passo_c))
    secy.tick_params(labelsize=7, colors=TINTA_SUAVE, length=3)
    secy.set_ylabel("z (m)", fontsize=7, color=TINTA_SUAVE, labelpad=2)
    # título
    fig.text(0.9 / fig_w, 1 - 0.38 / fig_h, titulo, fontsize=20, weight="bold", color=TINTA, va="top")
    fig.text(0.9 / fig_w, 1 - 0.80 / fig_h, subtitulo, fontsize=10.5, color=TINTA_SUAVE, va="top")
    # legenda à direita
    lx = (0.9 + mapa_w + 0.75) / fig_w
    lw_ = (margem_dir - 0.6) / fig_w
    topo_y = 1 - 1.0 / fig_h

    def barra(y, cmap, vmin, vmax, transf, rotulo, marcas):
        axc = fig.add_axes([lx, y, lw_, 0.22 / fig_h])
        v = np.linspace(vmin, vmax, 256)
        axc.imshow(cmap(transf(v))[None, :, :3], aspect="auto", extent=(vmin, vmax, 0, 1))
        axc.set_yticks([])
        axc.set_xticks(marcas)
        axc.tick_params(labelsize=8, colors=TINTA, length=2)
        for s in axc.spines.values():
            s.set_color(TINTA_SUAVE)
            s.set_linewidth(0.6)
        fig.text(lx, y + 0.30 / fig_h, rotulo, fontsize=9.5, weight="bold", color=TINTA, va="bottom")

    barra(topo_y - 0.75 / fig_h, TERRA, 0, ALT_MAX, lambda v: v / ALT_MAX, "Altitude (m)", [0, 5, 10, 20, 30])
    barra(topo_y - 1.75 / fig_h, MAR, 0, PROF_MAX, lambda v: np.sqrt(v / PROF_MAX), "Profundidade (m)", [0, 2, 5, 10, 20, 30, 40, 50])
    axl = fig.add_axes([lx, 1.0 / fig_h, lw_, (mapa_h - 2.3) / fig_h])
    axl.axis("off")
    axl.set_xlim(0, 1)
    axl.set_ylim(0, 1)
    itens = [
        ("linha", COR_COSTA, 1.3, (0, (6, 3)), "Fim da costa: 150 m da ilha"),
        ("faixa", "#ffffff", 0, "", "Mar aberto: de 150 a 300 m da ilha"),
        ("linha", COR_ALTO, 1.8, (0, (12, 4)), "Alto-mar: a partir de 300 m da ilha"),
        ("zona", COR_REC, 0, "", "Zona de recife (pesca): pedras + 45 m"),
        ("zona", COR_BAN, 0, "", "Zona de banco (pesca): banco + 45 m"),
        ("linha", COR_REC, 1.6, "-", "Onde o casco bate (pedra a < 0,95 m)"),
        ("linha", COR_REGIAO, 1.8, (0, (2, 3)), "Região de São Pedro (720 m)"),
        ("linha", TINTA, 1.2, "-", "Linha da costa (0 m)"),
        ("linha", "#5a4430", 0.7, "-", "Curvas de nível na terra (5 m; 10 m mais forte)"),
        ("linha", AZUL_TINTA, 0.6, "-", "Curvas no fundo: 1, 2, 5, 10, 20, 30, 40, 50 m"),
        ("texto", AZUL_TINTA, 0, "", "Números azuis: profundidade naquele ponto"),
        ("circulo", "#8a2f2a", 0, "", "Recife (pedras rasas, batem no casco)"),
        ("circulo", "#2e6b5a", 0, "", "Banco de peixe"),
        ("linha", "#5a3b22", 3.0, "-", "Cais"),
        ("estrela", "#f2c14e", 0, "", "Farol"),
        ("tri", TINTA, 0, "", "Ponto mais alto da ilha"),
    ]
    if detalhe:
        itens += [("linha", "#6b6259", 2.0, "-", "Rua"), ("linha", "#7a4a24", 1.3, (0, (2.5, 1.5)), "Trilha do farol"),
                  ("casa", "#c96f4a", 0, "", "Casa (capela, armazém: mais escuros)")]
    itens += [("boia_s", "#2f8a3e", 0, "", "Boia de bombordo (verde)"), ("boia_t", "#c0392b", 0, "", "Boia de boreste (vermelha)"),
              ("boia_o", "#e9e2d6", 0, "", "Boia de águas seguras"), ("boia_d", "#1f1f1f", 0, "", "Boia de perigo isolado")]
    dy = 1.0 / (len(itens) + 6)
    for k, (tipo, cor, l, ls, txt) in enumerate(itens):
        y = 1 - (k + 0.6) * dy
        if tipo == "linha":
            if cor in (COR_ALTO, COR_COSTA):                     # linha clara: num pedacinho de mar
                axl.add_patch(Rectangle((-0.01, y - dy * 0.32), 0.12, dy * 0.64, fc="#2f6f98", ec="none"))
            axl.plot([0.0, 0.10], [y, y], color=cor, lw=l, ls=ls)
        elif tipo == "faixa":
            axl.add_patch(Rectangle((-0.01, y - dy * 0.32), 0.12, dy * 0.64, fc="#2f6f98", ec="none"))
            axl.add_patch(Rectangle((-0.01, y - dy * 0.32), 0.12, dy * 0.64, fc=(1, 1, 1, 0.22), ec="none"))
        elif tipo == "zona":
            axl.add_patch(Rectangle((-0.01, y - dy * 0.32), 0.12, dy * 0.64, fc=cor, alpha=0.3, ec=cor, lw=1.2))
        elif tipo == "texto":
            axl.text(0.05, y, "12", color=cor, fontsize=8, style="italic", ha="center", va="center")
        elif tipo == "circulo":
            bb = axl.get_position()
            asp = (bb.width * fig_w) / (bb.height * fig_h)
            axl.add_patch(Ellipse((0.05, y), 0.06, 0.06 * asp, fill=False, ec=cor, ls=(0, (3, 2)), lw=1.0))
        elif tipo == "estrela":
            axl.plot(0.05, y, marker="*", ms=11, color=cor, mec=TINTA, mew=0.8)
        elif tipo == "tri":
            axl.plot(0.05, y, marker="^", ms=6, color=cor)
        elif tipo == "casa":
            axl.plot(0.05, y, marker="s", ms=6, color=cor, mec="#5a2a1c", mew=0.5)
        else:
            mk = {"boia_s": "s", "boia_t": "^", "boia_o": "o", "boia_d": "D"}[tipo]
            axl.plot(0.05, y, marker=mk, ms=7, color=cor, mec="#b8312a" if tipo in ("boia_o", "boia_d") else TINTA, mew=1.2)
        axl.text(0.15, y, txt, fontsize=8.5, color=TINTA, va="center")
    # escala e norte
    yb = 1 - (len(itens) + 2.2) * dy
    cabe = 0.7 * (lw_ * fig_w) * W / mapa_w          # metros que cabem em 70% da largura da legenda
    comp_total = max(v for v in [25, 50, 100, 200, 250, 400, 500, 800, 1000] if v <= cabe)
    esc = [comp_total // 4, comp_total // 2, comp_total] if (comp_total // 4) % 25 == 0 else [comp_total // 2, comp_total]
    larg = comp_total / ((lw_ * fig_w) * W / mapa_w)
    axl.plot([0, larg], [yb, yb], color=TINTA, lw=2)
    for m_ in [0] + esc:
        axl.plot([m_ / comp_total * larg] * 2, [yb - 0.006, yb + 0.006], color=TINTA, lw=1)
        axl.text(m_ / comp_total * larg, yb - 0.012, "%d" % m_, fontsize=7.5, ha="center", va="top", color=TINTA)
    axl.text(0, yb + 0.02, "Escala (m)", fontsize=8.5, weight="bold", color=TINTA, va="bottom")
    axl.annotate("", xy=(0.93, yb + 0.07), xytext=(0.93, yb - 0.005), arrowprops=dict(arrowstyle="-|>", color=TINTA, lw=1.4))
    axl.text(0.93, yb + 0.075, "N", fontsize=11, weight="bold", ha="center", va="bottom", color=TINTA)
    notas = ("Grade: a mesma da carta náutica do jogo (tecla M),\ncasas de 200 m; letras embaixo, números à esquerda.\n"
             "Distância da ilha: o jogo mede de um círculo com o\nraio de cada ilha, não da praia de verdade.\n"
             "Longe das ilhas, o fundo é o da sonda (30 a 52 m).\n"
             "Em volta de cada ilha o jogo tem uma plataforma\nde ~9 m que acaba num degrau (o anel claro).\n"
             "Alturas e profundidades em metros.")
    axl.text(0, yb - 0.06, notas, fontsize=7.5, color=TINTA_SUAVE, va="top", linespacing=1.4)
    if PDF:
        PAGINAS.savefig(fig, facecolor=PAPEL)
        print("página", nome_arq)
    else:
        caminho = os.path.join(SAIDA, nome_arq)
        fig.savefig(caminho, dpi=dpi, facecolor=PAPEL)
        print("gravado", caminho)
    plt.close(fig)




def pagina_zonas():
    """Página de texto (vetor): o que o jogo considera em cada zona, com os limites do código."""
    fig = plt.figure(figsize=(23.4, 16.5), dpi=100, facecolor=PAPEL)       # A2 deitado
    fig.text(0.04, 0.955, "Zonas do mar no Bruma: onde começa cada uma e o que muda", fontsize=26, weight="bold", color=TINTA, va="top")
    fig.text(0.04, 0.918, "Os limites são os do código do jogo (jogo.gd, recifes.gd, cardumes.gd, oceano.gd, fantasmas.gd). "
             "A distância \"da ilha\" o jogo mede de um círculo com o raio de cada ilha, não da praia de verdade.",
             fontsize=13, color=TINTA_SUAVE, va="top")
    linhas = [
        ("Costa", COR_COSTA, "até 150 m da ilha",
         "Sardinha, tainha, robalo e baiacu ficam mais comuns (até 180 m). Garoupa, olho-de-cão, budião, peixe-anjo, moreia,\n"
         "namorado e cioba também (até 150 m). O mar é mais calmo: as ondas crescem dos 25 m aos 250 m da ilha.\n"
         "Nenhum cardume nasce onde o fundo tem menos de 7 m, e quase nunca colado na costa (a menos de 25–55 m)."),
        ("Mar aberto", "#bcd7e6", "de 150 a 300 m da ilha",
         "Cavala, barracuda, xaréu, arabaiana e peixe-voador ficam mais comuns (a partir de 110 m). É a zona \"Mar aberto\" do\n"
         "caderno, junto com os bancos. Os cardumes preferem nascer longe da beira (de 40 a 140 m para fora)."),
        ("Alto-mar", COR_ALTO, "mais de 300 m da ilha",
         "Só aqui: dourado, atum, agulhão-vela (de dia) e peixe-lua (noite de bruma), com o triplo da chance.\n"
         "A bruma fecha mais quanto mais longe (dos 110 aos 520 m da ilha) e fica rala perto do facho do farol (até 380–560 m dele).\n"
         "Vultos e barcos fantasmas: só com a bruma alta, na prática a partir de ~330 m, e nunca a menos de 70 m da costa.\n"
         "No temporal, o casco apanha mais onde as ondas são maiores (o mar fica no máximo a partir de 250 m da ilha)."),
        ("Recife", COR_REC, "pedras + 45 m",
         "Garoupa, xaréu, olho-de-cão, budião, peixe-anjo, moreia, namorado e cioba: 3 vezes mais; os outros, menos.\n"
         "Onde a pedra fica a menos de 0,95 m da superfície, o casco bate (linha vermelha cheia no mapa)."),
        ("Banco", COR_BAN, "banco + 45 m",
         "Cavala, xaréu, tainha, arabaiana e robalo: 2,6 vezes mais. Fundo mais raso, sem pedra que bata no casco."),
        ("Região de São Pedro", COR_REGIAO, "720 m do centro da\nIlha de São Pedro",
         "Cioba e olho-de-boi só nascem aqui (zona \"São Pedro\" do caderno). Vale em cima de qualquer outra zona."),
        ("Borda do mapa", TINTA_SUAVE, "2 000 m da ilha mais perto",
         "Fora da carta náutica. Passando dela aparece o aviso \"Daqui pra frente não tem mais nada. Melhor voltar.\""),
    ]
    y = 0.85
    fig.text(0.04, y, "ZONA", fontsize=12, weight="bold", color=TINTA_SUAVE)
    fig.text(0.20, y, "ONDE", fontsize=12, weight="bold", color=TINTA_SUAVE)
    fig.text(0.34, y, "O QUE MUDA NO JOGO", fontsize=12, weight="bold", color=TINTA_SUAVE)
    y -= 0.025
    for nome, cor, onde, oque in linhas:
        n = max(oque.count("\n"), onde.count("\n")) + 1
        h = 0.024 * n + 0.022
        fig.add_artist(Rectangle((0.035, y - h + 0.012), 0.93, h, transform=fig.transFigure, fc="#ece4d0", ec="none", zorder=0))
        fig.add_artist(Rectangle((0.035, y - h + 0.012), 0.006, h, transform=fig.transFigure, fc=cor, ec=TINTA_SUAVE, lw=0.5, zorder=1))
        fig.text(0.048, y - 0.006, nome, fontsize=16, weight="bold", color=TINTA, va="top")
        fig.text(0.20, y - 0.008, onde, fontsize=13, color=TINTA, va="top", linespacing=1.4)
        fig.text(0.34, y - 0.008, oque, fontsize=12.5, color=TINTA, va="top", linespacing=1.55)
        y -= h + 0.010
    # recifes e bancos, com o tamanho de cada zona
    y -= 0.012
    fig.text(0.04, y, "Recifes e bancos (centro em x, z; raio das pedras ou do banco; até onde vale a zona de pesca)", fontsize=14,
             weight="bold", color=TINTA, va="top")
    y -= 0.035
    for l in meta["locais"]:
        tipo = "recife" if l["zona"] == "recife" else "banco"
        fig.text(0.05, y, "•  %s" % l["nome"], fontsize=12.5, color=TINTA, va="top")
        fig.text(0.26, y, "%s  ·  (%d, %d)  ·  raio %d m  ·  zona até %d m do centro" % (tipo, l["x"], l["z"], l["raio"], l["raio"] + 45),
                 fontsize=12.5, color=TINTA_SUAVE, va="top")
        y -= 0.024
    PAGINAS.savefig(fig, facecolor=PAPEL)
    plt.close(fig)
    print("página zonas")

if PDF:
    from matplotlib.backends.backend_pdf import PdfPages
    PAGINAS = PdfPages(os.path.join(SAIDA, "mapa_topografico_bruma.pdf"), metadata={"Title": "Bruma — mapa topográfico e batimétrico"})
R_GERAL, R_SP, R_SPE = (0.75, 0.25, 0.125) if PDF else (1.0, 0.5, 0.25)
folha("mapa_topografico_geral.png", "Bruma — mapa topográfico e batimétrico",
      "O mundo inteiro, na área da carta náutica. Terra em tons de terra, fundo do mar em azul (mais escuro = mais fundo).",
      (X0, Z0, X1, Z1), R_GERAL, 3400, False)
folha("mapa_topografico_sao_paulo.png", "Arquipélago de São Paulo e arredores",
      "Vila do Porto, Ilha das Rocas, Ilha das Conchas, as três ilhotas do norte, recifes, bancos e boias.",
      (-480.0, -820.0, 520.0, 40.0), R_SP, 2600, True)
folha("mapa_topografico_sao_pedro.png", "Arquipélago de São Pedro",
      "Ilha de São Pedro (vila, farol e trilha), Ilhéu do Cação, Ilhéu da Agulha e o Recife da Agulha. "
      "A folha inteira fica dentro da Região de São Pedro (cioba e olho-de-boi).",
      (-1400.0, 20.0, -880.0, 400.0), R_SPE, 2600, True)
if PDF:
    pagina_zonas()
    PAGINAS.close()
    print("gravado", os.path.join(SAIDA, "mapa_topografico_bruma.pdf"))
