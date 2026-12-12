"""Monta o pacote MSIX do Bruma para a Microsoft Store (roda no Windows: no GitHub Actions ou no seu PC).

A Store assina o pacote ela mesma depois da certificação: por isso o .msix sai daqui SEM assinatura, e é assim que se
envia. Instalado pela Store, o jogo passa pelo Controle Inteligente de Aplicativos e pelo SmartScreen sem aviso.

Uso (na pasta pescador3d):
    python ferramentas/loja/montar_msix.py --exe build/Bruma.exe
    python ferramentas/loja/montar_msix.py --exe build/Bruma.exe --registrar     (confere instalando: modo desenvolvedor)

Lê a versão de project.godot e a identidade de loja/identidade.json. Sem a identidade da Partner Center preenchida,
gera um pacote de TESTE (nome ...Bruma.Teste): instala no modo desenvolvedor, mas a Store recusa.
Precisa do Windows SDK (makeappx.exe e makepri.exe); o runner windows-latest do GitHub já tem.
"""
import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path
from xml.sax.saxutils import escape

RAIZ = Path(__file__).resolve().parents[2]                  # .../pescador3d
LOJA = RAIZ / "loja"
TESTE = {"nome_pacote": "GabrielMedeiros.Bruma.Teste", "publicador": "CN=Gabriel Medeiros", "nome_publicador": "Gabriel Medeiros"}


def versao() -> str:
    texto = (RAIZ / "project.godot").read_text(encoding="utf-8")
    m = re.search(r'^config/version="(\d+)\.(\d+)\.(\d+)"', texto, re.M)
    if not m:
        sys.exit("project.godot: config/version precisa ser X.Y.Z (só números).")
    return "%s.%s.%s.0" % m.groups()                       # a Store exige o último número 0


def identidade() -> tuple[dict, bool]:
    dados = json.loads((LOJA / "identidade.json").read_text(encoding="utf-8"))
    campos = ("nome_pacote", "publicador", "nome_publicador")
    vazios = [c for c in campos if not str(dados.get(c, "")).strip()]
    if vazios:
        if len(vazios) < len(campos):
            sys.exit("loja/identidade.json está pela metade (faltam %s): preencha os três ou nenhum." % ", ".join(vazios))
        dados.update(TESTE)
        return dados, True
    if not re.fullmatch(r"[A-Za-z0-9.\-]{3,50}", dados["nome_pacote"]):
        sys.exit("nome_pacote estranho: %r. Copie exatamente o Package/Identity/Name da Partner Center." % dados["nome_pacote"])
    if not dados["publicador"].startswith("CN="):
        sys.exit("publicador estranho: %r. Copie exatamente o Package/Identity/Publisher (começa com CN=)." % dados["publicador"])
    return dados, False


def ferramenta(nome: str) -> Path:
    base = Path(r"C:\Program Files (x86)\Windows Kits\10\bin")
    achados = sorted(base.glob(r"10.*\x64\%s" % nome), key=lambda p: [int(x) for x in p.parts[-3].split(".")])
    if not achados:
        sys.exit("%s não encontrado em %s: instale o Windows SDK." % (nome, base))
    return achados[-1]


def _texto(dados: bytes) -> str:
    if dados.count(b"\x00") > len(dados) // 4:            # o makepri escreve em UTF-16
        return dados.decode("utf-16-le", errors="replace")
    return dados.decode("utf-8", errors="replace")


def rodar(cmd: list, rotulo: str, falhar: bool = True) -> bool:
    print("> " + " ".join(str(c) for c in cmd))
    r = subprocess.run([str(c) for c in cmd], capture_output=True)
    saida = (_texto(r.stdout) + _texto(r.stderr)).replace("\ufeff", "").strip()
    if saida:
        print("\n".join("    " + l for l in saida.splitlines()[-25:]))
    if r.returncode != 0:
        if falhar:
            sys.exit("%s falhou (código %d)." % (rotulo, r.returncode))
        print("    (%s falhou: seguindo sem ele)" % rotulo)
        return False
    return True


def montar(exe: Path, registrar: bool) -> Path:
    if not exe.is_file():
        sys.exit("Não achei o jogo em %s." % exe)
    ver = versao()
    ident, teste = identidade()
    saida = LOJA / "saida"
    pacote = saida / "pacote"
    if saida.exists():
        shutil.rmtree(saida)
    pacote.mkdir(parents=True)

    modelo = (LOJA / "AppxManifest.modelo.xml").read_text(encoding="utf-8")
    trocas = {"{NOME_PACOTE}": ident["nome_pacote"], "{PUBLICADOR}": ident["publicador"], "{VERSAO}": ver,
              "{NOME_EXIBICAO}": ident.get("nome_exibicao") or "Bruma", "{NOME_PUBLICADOR}": ident["nome_publicador"]}
    for chave, valor in trocas.items():
        modelo = modelo.replace(chave, escape(valor, {'"': "&quot;"}))
    if "{" in modelo.split("-->", 1)[1]:
        sys.exit("Sobrou campo sem preencher no manifesto.")
    (pacote / "AppxManifest.xml").write_text(modelo, encoding="utf-8")
    shutil.copytree(LOJA / "Assets", pacote / "Assets")
    print("Bruma %s | %s | %s%s" % (ver, ident["nome_pacote"], ident["publicador"], "  (PACOTE DE TESTE)" if teste else ""))

    # resources.pri: diz ao Windows qual ícone usar em cada escala e tamanho. Gerado numa cópia só com o manifesto e
    # os ícones (sem o .exe de 100 MB), depois copiado para o pacote.
    makepri = ferramenta("makepri.exe")
    indice = saida / "indice"
    indice.mkdir()
    shutil.copy2(pacote / "AppxManifest.xml", indice / "AppxManifest.xml")
    shutil.copytree(LOJA / "Assets", indice / "Assets")
    config = saida / "priconfig.xml"
    ok = rodar([makepri, "createconfig", "/cf", config, "/dq", "pt-BR", "/pv", "10.0.0", "/o"], "makepri createconfig", False)
    if ok:
        # Sem <packaging>, o makepri põe todas as escalas num resources.pri só (o padrão divide por escala, que é
        # o formato de "bundle"; num .msix único só o arquivo principal entraria).
        xml = config.read_text(encoding="utf-8-sig", errors="replace")
        xml = re.sub(r"<packaging>.*?</packaging>", "", xml, flags=re.S)
        config.write_text(xml, encoding="utf-8")
        ok = rodar([makepri, "new", "/pr", indice, "/cf", config, "/mn", indice / "AppxManifest.xml",
                    "/of", indice / "resources.pri", "/o"], "makepri new", False)
    if ok:
        divididos = sorted(p.name for p in indice.glob("resources.*.pri"))
        if divididos:
            print("    atenção: o índice saiu dividido (%s)" % ", ".join(divididos))
        shutil.copy2(indice / "resources.pri", pacote / "resources.pri")
        if rodar([makepri, "dump", "/if", indice / "resources.pri", "/of", saida / "indice.xml", "/o"], "makepri dump", False):
            dump = (saida / "indice.xml").read_text(encoding="utf-8-sig", errors="replace")
            n = dump.count("<Candidate ")
            print("Ícones no índice: %d de %d%s" % (n, len(list((LOJA / "Assets").glob("*.png"))),
                                                    "" if n >= 25 else "  (FALTAM: confira o índice)"))
    else:
        # Sem o índice, os nomes sem qualificador precisam existir (ícone único em cada lugar).
        for base in ("Square44x44Logo", "Square150x150Logo", "StoreLogo"):
            shutil.copy2(pacote / "Assets" / ("%s.scale-100.png" % base), pacote / "Assets" / ("%s.png" % base))
        for q in (pacote / "Assets").glob("*.*-*.png"):
            q.unlink()
    shutil.copy2(exe, pacote / "Bruma.exe")

    makeappx = ferramenta("makeappx.exe")
    nome = "Bruma_v%s%s.msix" % (ver.rsplit(".", 1)[0], "_TESTE" if teste else "")
    msix = saida / nome
    rodar([makeappx, "pack", "/o", "/h", "SHA256", "/d", pacote, "/p", msix], "makeappx pack")
    print("Pacote: %s (%.1f MB)" % (msix, msix.stat().st_size / 1048576.0))

    if registrar:
        # Instala a partir da pasta (precisa do modo desenvolvedor), confere e desinstala.
        ps = ("$ErrorActionPreference='Stop'; Add-AppxPackage -Register '%s'; "
              "$p = Get-AppxPackage -Name '%s'; if (-not $p) { throw 'não registrou' }; "
              "Write-Host ('registrado: ' + $p.PackageFullName + ' em ' + $p.InstallLocation); "
              "Remove-AppxPackage $p.PackageFullName; Write-Host 'removido'") % (pacote / "AppxManifest.xml", ident["nome_pacote"])
        rodar(["powershell", "-NoProfile", "-Command", ps], "registro de teste")
    return msix


def main() -> None:
    ap = argparse.ArgumentParser(description="Monta o MSIX do Bruma para a Microsoft Store.")
    ap.add_argument("--exe", default=str(RAIZ / "build" / "Bruma.exe"), help="o Bruma.exe exportado")
    ap.add_argument("--registrar", action="store_true", help="instala a partir da pasta e desinstala, para conferir")
    args = ap.parse_args()
    if sys.platform != "win32":
        sys.exit("Este script precisa do Windows (makeappx e makepri vêm do Windows SDK).")
    montar(Path(args.exe).resolve(), args.registrar)


if __name__ == "__main__":
    main()
