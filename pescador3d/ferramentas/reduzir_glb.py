"""Reduz um GLB do Tripo (malha e texturas) para caber no jogo.
uso: python3 reduzir_glb.py entrada.glb saida.glb [triangulos=60000] [textura=2048]
Precisa: pip install pymeshlab trimesh pillow (e, no Linux, a libopengl0).
Mantém as coordenadas de textura (quadric edge collapse com textura) e leva junto cor, rugosidade/metal e relevo."""
import sys, io, json, struct
import numpy as np, trimesh, pymeshlab
from PIL import Image

ent, sai = sys.argv[1], sys.argv[2]
alvo = int(sys.argv[3]) if len(sys.argv) > 3 else 60000
lado = int(sys.argv[4]) if len(sys.argv) > 4 else 2048

m = trimesh.load(ent, force="mesh", process=False)
ms = pymeshlab.MeshSet()
ms.add_mesh(pymeshlab.Mesh(vertex_matrix=m.vertices.astype(np.float64), face_matrix=m.faces.astype(np.int32),
                           v_tex_coords_matrix=m.visual.uv.astype(np.float64)))
ms.compute_texcoord_transfer_vertex_to_wedge()
ms.meshing_decimation_quadric_edge_collapse_with_texture(targetfacenum=alvo, qualitythr=0.6, preserveboundary=True,
                                                         preservenormal=True, planarquadric=True, extratcoordw=1.5)
ms.save_current_mesh("/tmp/_reduzido.obj", save_textures=False, save_wedge_texcoord=True)

d = open(ent, "rb").read()
L = struct.unpack("<I", d[12:16])[0]
j = json.loads(d[20:20 + L])
b0 = 20 + L + 8
mat = j["materials"][0]

def imagem(info):
    src = j["textures"][info["index"]]["source"]
    bv = j["bufferViews"][j["images"][src]["bufferView"]]
    ini = b0 + bv.get("byteOffset", 0)
    return Image.open(io.BytesIO(d[ini:ini + bv["byteLength"]])).convert("RGB").resize((lado, lado), Image.LANCZOS)

pbr = mat["pbrMetallicRoughness"]
r = trimesh.load("/tmp/_reduzido.obj", process=False, force="mesh")
r.visual = trimesh.visual.TextureVisuals(uv=r.visual.uv, material=trimesh.visual.material.PBRMaterial(
    baseColorTexture=imagem(pbr["baseColorTexture"]),
    metallicRoughnessTexture=imagem(pbr["metallicRoughnessTexture"]) if "metallicRoughnessTexture" in pbr else None,
    normalTexture=imagem(mat["normalTexture"]) if "normalTexture" in mat else None,
    metallicFactor=1.0, roughnessFactor=1.0))
r.fix_normals()
from normais_glb import normais_suaves          # sem normais o Godot não gera tangentes (relevo errado)
r.vertex_normals = normais_suaves(r)
r.export(sai, include_normals=True)
print(f"{len(m.faces)} -> {len(r.faces)} triângulos, texturas {lado}px: {sai}")
