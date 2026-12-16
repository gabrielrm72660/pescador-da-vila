"""Texturas leves (v0.9.20): deixa as texturas dos modelos 3D comprimidas na placa de vídeo e com o tamanho certo
para a distância de onde o jogador as vê.

Por que: as texturas que o Godot tira dos .glb do Tripo eram importadas "sem perda" (compress/mode=0). No disco
isso dá ~5 MB por textura de 2048, e na placa de vídeo cada uma vira RGBA sem compressão (~21 MB com mipmaps).
O "detectar 3D" do Godot, que trocaria para VRAM comprimida, só roda no editor, e o projeto é importado sem editor
(Actions e testes). Aqui a troca é feita direto nos .import.

O que muda, por pasta (cor / normal / metal-rugosidade, lado maior em pixels):
  ilhas3d  1024 / 1024 / 1024   estruturas e faróis vistos do mar
  recifes  1024 /  512 /  512   corais, lajes e rochedos, quase sempre debaixo d'água
  vila3d   1024 / 1024 /  512   jangada, âncora e cabeço na areia e no cais
  cabine   2048 / 1024 / 1024   vistos de perto, em primeira pessoa
  barco    sem mudar o tamanho  (já são 1024/512)
Todas passam a "VRAM comprimida" (S3TC/BPTC no PC, ETC2/ASTC no Android); as normais com compress/normal_map=1.
Texturas que o código carrega por nome (mostradores, bússola, ponteiro, faixas de nome) não são tocadas, a não
ser as do barco "altomar" (cores e normais do casco), que são 3D.

Uso: python3 ferramentas/texturas_leves.py [--aplicar]   (sem --aplicar só mostra o que faria)
Depois: reimportar (godot --headless --import).
"""
import glob
import json
import os
import re
import struct
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLANO = {                      # pasta: (cor, normal, metal-rugosidade); 0 = não mudar o tamanho
    "assets/ilhas3d": (1024, 1024, 1024),
    "assets/recifes": (1024, 512, 512),
    "assets/vila3d": (1024, 1024, 512),
    "assets/cabine": (2048, 1024, 1024),
    "assets/barco": (0, 0, 0),
}
EXTRAS_3D = ["assets/barco/altomar"]          # texturas 3D carregadas pelo código (barco_visual.gd)


def _json_glb(caminho: str) -> dict:
    b = open(caminho, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n])


def papeis() -> dict:
    """{caminho da textura extraída: 'cor' | 'normal' | 'mr'} para todas as texturas que vêm de um .glb."""
    saida = {}
    for pasta in PLANO:
        for g in glob.glob(os.path.join(RAIZ, pasta, "**", "*.glb"), recursive=True):
            j = _json_glb(g)
            base = os.path.splitext(os.path.basename(g))[0]
            d = os.path.dirname(g)
            por_imagem = {}
            for m in j.get("materials", []):
                pbr = m.get("pbrMetallicRoughness", {})
                for papel, t in (("cor", pbr.get("baseColorTexture")), ("mr", pbr.get("metallicRoughnessTexture")),
                                 ("normal", m.get("normalTexture"))):
                    if t:
                        por_imagem.setdefault(j["textures"][t["index"]]["source"], papel)
            for i, im in enumerate(j.get("images", [])):
                papel = por_imagem.get(i, "cor")
                if any(x in (im.get("name") or "") for x in ("matricula", "bandeira", "nome")):
                    continue                       # letreiros: ficam sem perda para o texto não borrar
                # o Godot extrai como <glb>_<nome da imagem> ou <glb>_<índice>.png
                nomes = [base + "_" + im["name"]] if im.get("name") else []
                nomes += [base + "_%d.png" % i, base + "_%d.jpg" % i]
                for nome in nomes:
                    for cand in (nome, nome + ".png"):
                        p = os.path.join(d, cand)
                        if os.path.exists(p):
                            saida[p] = (papel, pasta)
    for pasta in EXTRAS_3D:
        for p in glob.glob(os.path.join(RAIZ, pasta, "*.png")):
            nome = os.path.basename(p)
            if "nome" in nome:                     # faixa com o nome do barco: texto, fica sem perda
                continue
            saida[p] = ("normal" if nome.endswith("_normal.png") else "cor", "assets/barco")
    return saida


def ajustar(texto: str, papel: str, limite: int) -> str:
    def troca(chave: str, valor: str, t: str) -> str:
        return re.sub(r"^%s=.*$" % re.escape(chave), "%s=%s" % (chave, valor), t, flags=re.M)
    texto = troca("compress/mode", "2", texto)
    texto = troca("compress/high_quality", "false", texto)
    texto = troca("compress/normal_map", "1" if papel == "normal" else "2", texto)   # 2 = desligado
    texto = troca("mipmaps/generate", "true", texto)
    texto = troca("process/size_limit", str(limite), texto)
    texto = troca("detect_3d/compress_to", "0", texto)
    return texto


def main() -> None:
    aplicar = "--aplicar" in sys.argv
    tabela = papeis()
    mudou = 0
    for caminho, (papel, pasta) in sorted(tabela.items()):
        imp = caminho + ".import"
        if not os.path.exists(imp):
            continue
        cor, nor, mr = PLANO[pasta]
        limite = {"cor": cor, "normal": nor, "mr": mr}[papel]
        velho = open(imp, encoding="utf-8").read()
        novo = ajustar(velho, papel, limite)
        if novo != velho:
            mudou += 1
            print("%-7s %4s  %s" % (papel, limite or "-", os.path.relpath(caminho, RAIZ)))
            if aplicar:
                open(imp, "w", encoding="utf-8", newline="\n").write(novo)
    print("%d texturas %s" % (mudou, "ajustadas" if aplicar else "a ajustar (rode com --aplicar)"))


if __name__ == "__main__":
    main()
