"""Tira o cabo de âncora que o Tripo pôs saindo da proa do barco (o jogo desenha o seu, só quando ancora).
uso: python3 barco_tripo_limpar.py entrada.glb saida.glb   (modelo com comprimento 1 em X, proa em -X)"""
import sys, numpy as np, trimesh
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from normais_glb import normais_suaves
m = trimesh.load(sys.argv[1], force="mesh", process=False)
c = m.triangles_center * 9.05
cabo = (c[:, 0] < -3.9) & (c[:, 1] < 1.55)
m.update_faces(~cabo)
m.remove_unreferenced_vertices()
m.vertex_normals = normais_suaves(m)
m.export(sys.argv[2], include_normals=True)
print(sys.argv[2], "faces tiradas:", int(cabo.sum()), "ficaram:", len(m.faces))
