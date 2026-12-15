"""Reduz de verdade um GLB do Tripo cujas texturas são muito picadas (dez/2026, modelos H3.5 de ~5 milhões de
triângulos). O reduzir_glb.py preserva as costuras de textura e por isso para em ~200 mil triângulos nesses modelos.
Aqui a malha é simplificada sem olhar a textura, ganha um atlas novo (xatlas) e a cor é "assada" de volta da malha
original (MeshLab: Transfer Vertex Attributes to Texture, Texture Color), com preenchimento nas bordas (pull-push).
uso: python3 rebake_glb.py entrada.glb saida.glb [triangulos=40000] [textura=2048]
A entrada pode ser o GLB original ou um já passado pelo reduzir_glb.py (mais leve, a cor é a mesma).
Precisa: pip install pymeshlab trimesh xatlas pillow. O relevo (normal map) do Tripo não vem: o atlas é outro."""
import sys, os, tempfile
import numpy as np, trimesh, pymeshlab, xatlas
from PIL import Image

ent, sai = sys.argv[1], sys.argv[2]
alvo = int(sys.argv[3]) if len(sys.argv) > 3 else 40000
lado = int(sys.argv[4]) if len(sys.argv) > 4 else 2048
tmp = tempfile.mkdtemp(prefix="rebake_")

alta = trimesh.load(ent, force="mesh", process=False)
mat = alta.visual.material
tex = getattr(mat, "baseColorTexture", None) or getattr(mat, "image", None)
img = tex.convert("RGB")
img.save(os.path.join(tmp, "alta.png"))
uv = np.asarray(alta.visual.uv, dtype=np.float64)
with open(os.path.join(tmp, "alta.mtl"), "w") as f:
    f.write("newmtl m\nmap_Kd alta.png\n")
with open(os.path.join(tmp, "alta.obj"), "w") as f:
    f.write("mtllib alta.mtl\nusemtl m\n")
    np.savetxt(f, alta.vertices, fmt="v %.6f %.6f %.6f")
    np.savetxt(f, uv, fmt="vt %.6f %.6f")
    fa = alta.faces + 1
    np.savetxt(f, np.column_stack([fa[:, 0], fa[:, 0], fa[:, 1], fa[:, 1], fa[:, 2], fa[:, 2]]), fmt="f %d/%d %d/%d %d/%d")

ms = pymeshlab.MeshSet()
ms.load_new_mesh(os.path.join(tmp, "alta.obj"))                 # 0: a fonte da cor
ms.load_new_mesh(os.path.join(tmp, "alta.obj"))                 # 1: vira a malha leve
ms.set_current_mesh(1)
ms.meshing_merge_close_vertices()
ms.meshing_decimation_quadric_edge_collapse(targetfacenum=alvo, qualitythr=0.5, preservenormal=True,
                                            optimalplacement=True, planarquadric=True, autoclean=True)
ms.meshing_remove_unreferenced_vertices()
leve = ms.current_mesh()
v = leve.vertex_matrix()
fc = leve.face_matrix()

po = xatlas.PackOptions()
po.resolution = lado
po.padding = 4
po.bilinear = True
atlas = xatlas.Atlas()
atlas.add_mesh(v.astype(np.float32), fc.astype(np.uint32))
co = xatlas.ChartOptions()
co.max_iterations = 2
atlas.generate(co, po)
vmap, idx, uvs = atlas[0]
v2 = v[vmap]
ms.add_mesh(pymeshlab.Mesh(vertex_matrix=v2, face_matrix=idx.astype(np.int32), v_tex_coords_matrix=uvs.astype(np.float64)), "atlas")
ms.set_current_mesh(2)
ms.compute_texcoord_transfer_vertex_to_wedge()
nome_tex = "assada.png"
ms.transfer_attributes_to_texture_per_vertex(sourcemesh=0, targetmesh=2, attributeenum="Texture Color",
                                            textname=nome_tex, textw=lado, texth=lado, overwrite=False, pullpush=True)
ms.save_current_mesh(os.path.join(tmp, "leve.obj"), save_textures=True)
cand = [os.path.join(tmp, x) for x in os.listdir(tmp) if x.startswith("assada")]
assada = next(Image.open(c).convert("RGB") for c in cand if os.path.exists(c))

r = trimesh.Trimesh(vertices=v2, faces=idx, process=False)
r.visual = trimesh.visual.TextureVisuals(uv=uvs, material=trimesh.visual.material.PBRMaterial(
    baseColorTexture=assada, metallicFactor=0.0, roughnessFactor=0.9))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from normais_glb import normais_suaves
r.vertex_normals = normais_suaves(r)
r.export(sai, include_normals=True)
print(f"{len(alta.faces)} -> {len(r.faces)} triângulos, atlas novo {lado}px: {sai}")
