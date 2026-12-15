"""Acrescenta normais de vértice (suaves, somadas por posição para não marcar as costuras do UV) a um GLB reduzido.
Sem normais o Godot não gera tangentes e o mapa de relevo sai errado. A malha, o UV e as texturas não mudam.
uso: python3 normais_glb.py entrada.glb saida.glb"""
import sys, numpy as np, trimesh

def normais_suaves(m):
    fn = np.cross(m.vertices[m.faces[:, 1]] - m.vertices[m.faces[:, 0]], m.vertices[m.faces[:, 2]] - m.vertices[m.faces[:, 0]])
    chave = np.round(m.vertices / max(m.scale, 1e-9) * 1e5).astype(np.int64)
    _, grupo = np.unique(chave, axis=0, return_inverse=True)
    grupo = grupo.ravel()
    soma = np.zeros((grupo.max() + 1, 3))
    for k in range(3):
        np.add.at(soma, grupo[m.faces[:, k]], fn)
    n = soma[grupo]
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)

if __name__ == "__main__":
    m = trimesh.load(sys.argv[1], force="mesh", process=False)
    n = normais_suaves(m)
    m.vertex_normals = n
    m.export(sys.argv[2], include_normals=True)
    print(sys.argv[2], len(m.vertices), "vértices,", len(m.faces), "triângulos, normais ok")
