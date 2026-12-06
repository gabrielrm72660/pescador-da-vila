"""Põe sons de verdade (gravações) no lugar dos sons sintetizados do Bruma.

O jogo espera cada som com um nome, uma duração e, principalmente, um volume: a mixagem do scripts/som.gd foi
ajustada em cima dos arquivos sintetizados. Esta ferramenta recebe os arquivos baixados, corta o trecho pedido,
emenda o laço (nos sons que rodam sem parar), iguala o volume ao do arquivo que está lá hoje e grava o .ogg com
o nome certo em assets/sons/. Assim a mixagem continua valendo e a Mesa de som (F8) só precisa do ajuste fino.

Como usar
---------
1. Baixe os sons (ver docs/SONS_DE_VERDADE.md: só licenças que o repositório público aceita) e ponha os arquivos
   em arte_original/sons_baixados/.
2. Crie a planilha de origem (uma linha por som):
       python ferramentas/sons/importar_sons.py --modelo
   Abra arte_original/sons_baixados/fontes.csv e preencha: destino, arquivo, início, fim, licença, autor, fonte.
3. Confira sem gravar nada:
       python ferramentas/sons/importar_sons.py --conferir
4. Grave:
       python ferramentas/sons/importar_sons.py
   Os sons sintetizados vão para arte_original/sons_sintetizados/ (não se perdem) e os créditos saem em
   docs/CREDITOS_SONS.md.

Precisa de: Python com numpy e o ffmpeg no PATH (o mesmo que as outras ferramentas de som usam).
"""
import argparse
import csv
import json
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np

RAIZ = Path(__file__).resolve().parents[2]          # .../pescador3d
DESTINO = RAIZ / "assets" / "sons"
BAIXADOS = RAIZ / "arte_original" / "sons_baixados"
GUARDADOS = RAIZ / "arte_original" / "sons_sintetizados"
PLANILHA = BAIXADOS / "fontes.csv"
CREDITOS = RAIZ / "docs" / "CREDITOS_SONS.md"
SR = 44100
TETO_DB = -1.0                                      # nenhum arquivo sai estourando

# Licenças que podem entrar num repositório público. "cc-by" exige crédito: a ferramenta cobra o autor.
LIVRES = {"cc0", "pd", "dominio publico", "domínio público", "cc-by", "cc-by-3.0", "cc-by-4.0", "proprio", "próprio"}
PEDEM_CREDITO = {"cc-by", "cc-by-3.0", "cc-by-4.0"}

# Cada som do jogo: tipo, volume de referência (RMS em dBFS, medido nos arquivos da v0.9.14), canais e duração alvo.
#   laco   = roda sem parar (precisa de emenda invisível)
#   avulso = toca uma vez
#   trilha = música de fundo (não emenda; o arquivo já tem o próprio fim)
VAGAS = {
    "mar":           {"tipo": "laco",   "rms": -19.3, "canais": 2, "dur": 96.0, "sobre": "alto-mar visto de bordo, marulho sem ondas quebrando"},
    "vento":         {"tipo": "laco",   "rms": -14.2, "canais": 2, "dur": 18.0, "sobre": "vento no mar, sem assobio de fresta nem folhas"},
    "chuva":         {"tipo": "laco",   "rms": -16.7, "canais": 2, "dur": 30.0, "sobre": "chuva forte na água, sem telhado nem trovão"},
    "motor_diesel":  {"tipo": "laco",   "rms": -15.0, "canais": 2, "dur": 12.0, "sobre": "diesel de barco pequeno em rotação constante"},
    "agua_casco":    {"tipo": "laco",   "rms": -21.1, "canais": 2, "dur": 24.0, "sobre": "água correndo pelo casco, de dentro do barco"},
    "onda":          {"tipo": "avulso", "rms": -19.1, "canais": 2, "dur": 7.5,  "sobre": "onda quebrando na praia (três variações)"},
    "onda_2":        {"tipo": "avulso", "rms": -19.1, "canais": 2, "dur": 7.5,  "sobre": "onda quebrando, variação"},
    "onda_3":        {"tipo": "avulso", "rms": -19.1, "canais": 2, "dur": 7.5,  "sobre": "onda quebrando, variação"},
    "trovao":        {"tipo": "avulso", "rms": -17.6, "canais": 2, "dur": 8.5,  "sobre": "trovão longe, com cauda"},
    "sino_bordo":    {"tipo": "avulso", "rms": -15.0, "canais": 1, "dur": 4.0,  "sobre": "sino de bordo, uma badalada"},
    "sino_bruma":    {"tipo": "avulso", "rms": -25.1, "canais": 2, "dur": 9.0,  "sobre": "sino de boia ouvido de longe, na bruma"},
    "aviso":         {"tipo": "avulso", "rms": -14.6, "canais": 2, "dur": 1.9,  "sobre": "alerta do painel (diesel baixo)"},
    "buzina":        {"tipo": "avulso", "rms": -10.6, "canais": 1, "dur": 3.2,  "sobre": "buzina de barco"},
    "estalo":        {"tipo": "avulso", "rms": -23.5, "canais": 1, "dur": 0.45, "sobre": "linha de pesca rompendo"},
    "tensao":        {"tipo": "avulso", "rms": -19.7, "canais": 1, "dur": 0.55, "sobre": "linha esticada, rangido curto"},
    "captura":       {"tipo": "avulso", "rms": -17.1, "canais": 1, "dur": 0.84, "sobre": "peixe caindo no porão"},
    "peixe":         {"tipo": "avulso", "rms": -16.8, "canais": 2, "dur": 1.15, "sobre": "peixe se debatendo na água"},
    "acerto":        {"tipo": "avulso", "rms": -15.2, "canais": 1, "dur": 0.28, "sobre": "acerto no minijogo da pesca"},
    "perfeito":      {"tipo": "avulso", "rms": -15.7, "canais": 1, "dur": 0.57, "sobre": "acerto perfeito"},
    "pesca_lancar":  {"tipo": "avulso", "rms": -17.1, "canais": 2, "dur": 1.65, "sobre": "linha sendo lançada na água"},
    "sussurro":      {"tipo": "avulso", "rms": -22.9, "canais": 1, "dur": 4.5,  "sobre": "sussurro na bruma (horror leve)"},
    "canto":         {"tipo": "avulso", "rms": -12.2, "canais": 1, "dur": 9.0,  "sobre": "canto de mulher ao longe, sem letra"},
    "grave":         {"tipo": "avulso", "rms": -8.5,  "canais": 1, "dur": 7.0,  "sobre": "grave muito baixo, a Coisa de baixo"},
    "batida":        {"tipo": "avulso", "rms": -12.0, "canais": 1, "dur": 2.6,  "sobre": "batida surda no casco"},
    "baleia_sopro":  {"tipo": "avulso", "rms": -18.0, "canais": 1, "dur": 1.5,  "sobre": "sopro de baleia"},
    "musica_tarde":  {"tipo": "trilha", "rms": -18.5, "canais": 2, "dur": None, "sobre": "trilha da tarde, baixa e calma"},
    "musica_final_do_dia": {"tipo": "trilha", "rms": -19.0, "canais": 2, "dur": None, "sobre": "trilha do fim do dia"},
    "musica_noite":  {"tipo": "trilha", "rms": -19.1, "canais": 2, "dur": None, "sobre": "trilha da noite"},
}

COLUNAS = ["destino", "arquivo", "inicio", "fim", "licenca", "autor", "fonte", "observacao"]


# ------------------------------------------------------------------------------------------------ ffmpeg

def _ffmpeg() -> str:
    caminho = shutil.which("ffmpeg")
    if caminho is None:
        sys.exit("ffmpeg não encontrado no PATH. Instale o ffmpeg (ffmpeg.org) e rode de novo.")
    return caminho


def ler(caminho: Path, canais: int, inicio: float = 0.0, fim: float = 0.0) -> np.ndarray:
    """Decodifica o arquivo em float32, no número de canais pedido. Devolve (amostras, canais)."""
    cmd = [_ffmpeg(), "-v", "error"]
    if inicio > 0.0:
        cmd += ["-ss", "%.3f" % inicio]
    if fim > inicio:
        cmd += ["-to", "%.3f" % fim]
    cmd += ["-i", str(caminho), "-ac", str(canais), "-ar", str(SR), "-f", "f32le", "-"]
    saida = subprocess.run(cmd, capture_output=True)
    if saida.returncode != 0 or not saida.stdout:
        raise RuntimeError("ffmpeg não conseguiu ler %s: %s" % (caminho.name, saida.stderr.decode("utf-8", "ignore")[:300]))
    x = np.frombuffer(saida.stdout, dtype="<f4").astype(np.float64)
    return x.reshape(-1, canais)


def gravar(caminho: Path, x: np.ndarray, qualidade: int = 6) -> int:
    """Grava .ogg (Vorbis) a partir do vetor (amostras, canais). Devolve o tamanho em bytes."""
    canais = x.shape[1]
    bruto = np.clip(x, -1.0, 1.0).astype("<f4").tobytes()
    cmd = [_ffmpeg(), "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(canais), "-i", "-",
           "-c:a", "libvorbis", "-q:a", str(qualidade), str(caminho)]
    saida = subprocess.run(cmd, input=bruto, capture_output=True)
    if saida.returncode != 0:
        raise RuntimeError("ffmpeg não conseguiu gravar %s: %s" % (caminho.name, saida.stderr.decode("utf-8", "ignore")[:300]))
    return caminho.stat().st_size


# ------------------------------------------------------------------------------------------------ tratamento

def rms_db(x: np.ndarray) -> float:
    return 20.0 * np.log10(max(float(np.sqrt((x ** 2).mean())), 1e-9))


def pico_db(x: np.ndarray) -> float:
    return 20.0 * np.log10(max(float(np.abs(x).max()), 1e-9))


def tirar_dc(x: np.ndarray) -> np.ndarray:
    return x - x.mean(axis=0, keepdims=True)


def ajustar_duracao(x: np.ndarray, alvo: float | None) -> tuple[np.ndarray, str]:
    """Corta no tamanho pedido. Se o trecho for curto, repete o que tem até dar (avisando)."""
    if alvo is None:
        return x, ""
    n = int(round(alvo * SR))
    if x.shape[0] >= n:
        return x[:n], ""
    vezes = int(np.ceil(n / x.shape[0]))
    return np.tile(x, (vezes, 1))[:n], "trecho curto (%.1f s): repetido %d vezes até %.1f s" % (x.shape[0] / SR, vezes, alvo)


def emendar_laco(x: np.ndarray, emenda: float = 2.0) -> np.ndarray:
    """Laço sem costura: o fim entra por cima do começo numa transição em cosseno.
    O arquivo encurta o tamanho da emenda, então peça o trecho já com ela sobrando."""
    n = x.shape[0]
    m = min(int(round(emenda * SR)), n // 3)
    if m < 64:
        return x
    t = np.linspace(0.0, 1.0, m, endpoint=False).reshape(-1, 1)
    janela = 0.5 - 0.5 * np.cos(np.pi * t)                   # 0 -> 1, suave nas pontas
    corpo = x[:n - m].copy()
    corpo[:m] = x[n - m:] * (1.0 - janela) + corpo[:m] * janela
    return corpo


def aparar_silencio(x: np.ndarray, limiar_db: float = -55.0) -> np.ndarray:
    """Tira o silêncio das pontas (o que sobra antes do som começar e depois de acabar)."""
    env = np.abs(x).max(axis=1)
    acima = np.flatnonzero(env > 10.0 ** (limiar_db / 20.0))
    if acima.size == 0:
        return x
    a = max(0, acima[0] - int(0.005 * SR))
    b = min(x.shape[0], acima[-1] + int(0.05 * SR))
    return x[a:b]


def pontas_suaves(x: np.ndarray, entrada: float = 0.008, saida: float = 0.03) -> np.ndarray:
    """Entrada e saída curtas, para o som avulso não dar aquele clique."""
    y = x.copy()
    ne = min(int(entrada * SR), y.shape[0] // 2)
    ns = min(int(saida * SR), y.shape[0] // 2)
    if ne > 1:
        y[:ne] *= np.linspace(0.0, 1.0, ne).reshape(-1, 1)
    if ns > 1:
        y[-ns:] *= np.linspace(1.0, 0.0, ns).reshape(-1, 1)
    return y


def igualar_volume(x: np.ndarray, rms_alvo: float) -> tuple[np.ndarray, float, str]:
    """Põe o som no mesmo volume do arquivo que o jogo usa hoje, sem deixar estourar."""
    ganho = 10.0 ** ((rms_alvo - rms_db(x)) / 20.0)
    aviso = ""
    sobra = pico_db(x * ganho) - TETO_DB
    if sobra > 0.0:
        ganho *= 10.0 ** (-sobra / 20.0)
        aviso = "abaixado %.1f dB para não estourar (o som tem picos fortes; corte-os na origem se quiser mais corpo)" % sobra
    return x * ganho, 20.0 * np.log10(ganho), aviso


def preparar(caminho: Path, vaga: dict, inicio: float, fim: float) -> tuple[np.ndarray, float, list[str]]:
    avisos: list[str] = []
    tipo = vaga["tipo"]
    dur = vaga["dur"]
    # O laço precisa de material a mais para a emenda consumir.
    pedido_fim = fim
    if tipo == "laco" and dur is not None and fim > inicio and (fim - inicio) < dur + 2.0:
        pedido_fim = 0.0                                      # pega tudo e deixa o corte para depois
    x = tirar_dc(ler(caminho, vaga["canais"], inicio, pedido_fim))
    if tipo == "laco":
        x, aviso = ajustar_duracao(x, (dur or 0.0) + 2.0)
        if aviso:
            avisos.append(aviso)
        x = emendar_laco(x, 2.0)
    elif tipo == "avulso":
        x = aparar_silencio(x)
        if dur is not None and x.shape[0] > int(dur * 1.6 * SR):
            avisos.append("som longo (%.1f s) para a vaga (%.1f s): cortado" % (x.shape[0] / SR, dur))
            x = x[:int(dur * SR)]
        x = pontas_suaves(x)
    else:
        x = pontas_suaves(x, 0.05, 1.5)
    x, ganho, aviso = igualar_volume(x, vaga["rms"])
    if aviso:
        avisos.append(aviso)
    if abs(ganho) > 24.0:
        avisos.append("precisou de %+.1f dB: confira se é o som certo (muito baixo ou muito alto na origem)" % ganho)
    return x, ganho, avisos


# ------------------------------------------------------------------------------------------------ planilha

def escrever_modelo() -> None:
    BAIXADOS.mkdir(parents=True, exist_ok=True)
    if PLANILHA.exists():
        print("A planilha já existe: %s (nada foi mexido)" % PLANILHA)
        return
    with PLANILHA.open("w", encoding="utf-8", newline="") as f:
        e = csv.writer(f, delimiter=";")
        e.writerow(COLUNAS)
        for nome, vaga in VAGAS.items():
            dur = "" if vaga["dur"] is None else "%.2f" % vaga["dur"]
            e.writerow([nome, "", "", "", "cc0", "", "", "%s · %s · alvo %s s" % (vaga["tipo"], vaga["sobre"], dur or "livre")])
    print("Modelo em %s" % PLANILHA)
    print("Preencha só as linhas dos sons que você baixou; apague ou deixe em branco o resto.")


def ler_planilha() -> list[dict]:
    if not PLANILHA.exists():
        sys.exit("Não achei %s. Rode com --modelo para criar a planilha." % PLANILHA)
    linhas: list[dict] = []
    with PLANILHA.open(encoding="utf-8-sig", newline="") as f:
        for n, linha in enumerate(csv.DictReader(f, delimiter=";"), start=2):
            destino = (linha.get("destino") or "").strip()
            arquivo = (linha.get("arquivo") or "").strip()
            if not destino or not arquivo:
                continue
            if destino not in VAGAS:
                sys.exit("Linha %d: não existe som chamado \"%s\". Veja a lista em docs/SONS_DE_VERDADE.md." % (n, destino))
            licenca = (linha.get("licenca") or "").strip().lower()
            if licenca not in LIVRES:
                sys.exit("Linha %d (%s): licença \"%s\" não entra num repositório público. Use CC0, domínio público ou CC-BY com crédito." % (n, destino, licenca or "vazia"))
            autor = (linha.get("autor") or "").strip()
            if licenca in PEDEM_CREDITO and not autor:
                sys.exit("Linha %d (%s): licença %s exige o nome do autor na coluna autor." % (n, destino, licenca.upper()))
            def numero(chave: str) -> float:
                valor = (linha.get(chave) or "").strip().replace(",", ".")
                return float(valor) if valor else 0.0
            linhas.append({"linha": n, "destino": destino, "arquivo": arquivo, "inicio": numero("inicio"), "fim": numero("fim"),
                           "licenca": licenca, "autor": autor, "fonte": (linha.get("fonte") or "").strip(),
                           "observacao": (linha.get("observacao") or "").strip()})
    vistos: dict[str, int] = {}
    for it in linhas:
        if it["destino"] in vistos:
            sys.exit("O som \"%s\" aparece duas vezes (linhas %d e %d)." % (it["destino"], vistos[it["destino"]], it["linha"]))
        vistos[it["destino"]] = it["linha"]
    return linhas


def escrever_creditos(feitos: list[dict]) -> None:
    linhas = ["# Sons de verdade usados no Bruma", "",
              "Gerado por `ferramentas/sons/importar_sons.py`. Os sons que não estão aqui continuam sintetizados",
              "(`ferramentas/sons/gerar_*.py`), feitos para o jogo.", "",
              "| som | licença | autor | fonte |", "| --- | --- | --- | --- |"]
    for it in sorted(feitos, key=lambda d: d["destino"]):
        linhas.append("| %s | %s | %s | %s |" % (it["destino"], it["licenca"].upper(), it["autor"] or "—", it["fonte"] or "—"))
    pedem = [it for it in feitos if it["licenca"] in PEDEM_CREDITO]
    linhas += ["", "## Crédito na tela"]
    if pedem:
        nomes = ", ".join(sorted({it["autor"] for it in pedem}))
        linhas += ["", "Estes sons são CC-BY: o crédito **tem** que aparecer na tela de créditos do jogo.",
                   "Ponha esta linha em `CREDITOS`, no `scripts/interface.gd`:", "",
                   '    ["Sons", "%s · CC-BY"],' % nomes]
    else:
        linhas += ["", "Nenhum som exige crédito na tela (todos são CC0 ou domínio público). A linha abaixo fica como cortesia:", "",
                   '    ["Sons", "Gravações em domínio público (CC0)"],']
    CREDITOS.parent.mkdir(parents=True, exist_ok=True)
    CREDITOS.write_text("\n".join(linhas) + "\n", encoding="utf-8")


# ------------------------------------------------------------------------------------------------ principal

def main() -> int:
    ap = argparse.ArgumentParser(description="Troca os sons sintetizados do Bruma por gravações.")
    ap.add_argument("--modelo", action="store_true", help="cria a planilha fontes.csv e sai")
    ap.add_argument("--conferir", action="store_true", help="mostra o que faria, sem gravar nada")
    ap.add_argument("--qualidade", type=int, default=6, help="qualidade do Vorbis (0 a 10; padrão 6)")
    ap.add_argument("--so", default="", help="processa só este som (ex.: --so mar)")
    args = ap.parse_args()

    if args.modelo:
        escrever_modelo()
        return 0

    pedidos = ler_planilha()
    if args.so:
        pedidos = [p for p in pedidos if p["destino"] == args.so]
        if not pedidos:
            sys.exit("A planilha não tem o som \"%s\"." % args.so)
    if not pedidos:
        print("A planilha não tem nenhuma linha preenchida (destino + arquivo). Nada a fazer.")
        return 0

    GUARDADOS.mkdir(parents=True, exist_ok=True)
    print("%-22s %7s %7s %7s %7s %9s" % ("som", "dur s", "RMS", "pico", "ganho", "tamanho"))
    print("-" * 70)
    feitos: list[dict] = []
    problemas: list[str] = []
    for it in pedidos:
        vaga = VAGAS[it["destino"]]
        origem = BAIXADOS / it["arquivo"]
        if not origem.exists():
            problemas.append("%s: não achei %s" % (it["destino"], origem.name))
            continue
        try:
            x, ganho, avisos = preparar(origem, vaga, it["inicio"], it["fim"])
        except Exception as erro:                                  # arquivo quebrado não pode derrubar o resto
            problemas.append("%s: %s" % (it["destino"], erro))
            continue
        alvo = DESTINO / ("%s.ogg" % it["destino"])
        tamanho = 0
        if not args.conferir:
            if alvo.exists() and not (GUARDADOS / alvo.name).exists():
                shutil.copy2(alvo, GUARDADOS / alvo.name)          # guarda o sintetizado da primeira vez
            tamanho = gravar(alvo, x, args.qualidade)
        print("%-22s %7.2f %7.1f %7.1f %+7.1f %9s" % (it["destino"], x.shape[0] / SR, rms_db(x), pico_db(x),
                                                    ganho, ("%.0f kB" % (tamanho / 1024.0)) if tamanho else "—"))
        for aviso in avisos:
            print("    · %s" % aviso)
        feitos.append(it)

    print("-" * 70)
    if problemas:
        print("Não entraram:")
        for p in problemas:
            print("    · %s" % p)
    faltam = [n for n in VAGAS if n not in {f["destino"] for f in feitos}]
    if faltam:
        print("Continuam sintetizados (%d): %s" % (len(faltam), ", ".join(faltam)))
    if args.conferir:
        print("\n--conferir: nada foi gravado.")
        return 1 if problemas else 0
    if feitos:
        escrever_creditos(feitos)
        print("\nCréditos em %s" % CREDITOS.relative_to(RAIZ))
        print("Sons sintetizados guardados em %s" % GUARDADOS.relative_to(RAIZ))
        print("No jogo: abra a Mesa de som (F8) e confira cada canal; o volume já saiu igual ao de antes.")
    return 1 if problemas else 0


if __name__ == "__main__":
    sys.exit(main())
