"""Instala no seu PC o pacote MSIX do Bruma que o GitHub Actions gerou, para testar antes de mandar para a Store.

Pacote sem assinatura (é assim que a Store recebe) só instala com o Modo de Desenvolvedor do Windows ligado:
Configurações > Sistema > Para desenvolvedores > Modo de Desenvolvedor.

Uso:
    python instalar_teste.py "C:\\Users\\voce\\Downloads\\Bruma-Loja.zip"     (o .zip baixado do Actions, ou o .msix)
    python instalar_teste.py --remover                                        (desinstala o Bruma de teste)

O jogo aparece no menu Iniciar como "Bruma". Empacotado, ele guarda o save numa pasta própria do pacote: o save da
versão do itch não aparece nele, e desinstalar o pacote apaga o save dele.
"""
import argparse
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

PASTA = Path.home() / "AppData" / "Local" / "BrumaTeste"


def powershell(comando: str) -> int:
    return subprocess.run(["powershell", "-NoProfile", "-Command", comando]).returncode


def modo_desenvolvedor() -> bool:
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock") as k:
            return int(winreg.QueryValueEx(k, "AllowDevelopmentWithoutDevLicense")[0]) == 1
    except OSError:
        return False


def achar_msix(origem: Path) -> Path:
    if origem.suffix.lower() == ".msix":
        return origem
    if origem.suffix.lower() == ".zip":
        with zipfile.ZipFile(origem) as z:
            nomes = [n for n in z.namelist() if n.lower().endswith(".msix")]
            if not nomes:
                sys.exit("O .zip não tem nenhum .msix dentro.")
            PASTA.mkdir(parents=True, exist_ok=True)
            destino = PASTA / Path(nomes[0]).name
            destino.write_bytes(z.read(nomes[0]))
            return destino
    sys.exit("Passe o .msix ou o .zip baixado do GitHub Actions (artefato Bruma-Loja).")


def remover() -> None:
    codigo = powershell("Get-AppxPackage -Name '*Bruma*' | ForEach-Object { Write-Host ('removendo ' + $_.PackageFullName); "
                        "Remove-AppxPackage $_.PackageFullName }")
    shutil.rmtree(PASTA / "pacote", ignore_errors=True)
    print("Pronto." if codigo == 0 else "O Windows não conseguiu remover (veja a mensagem acima).")


def instalar(origem: Path) -> None:
    if not modo_desenvolvedor():
        sys.exit("Ligue o Modo de Desenvolvedor antes: Configurações > Sistema > Para desenvolvedores > Modo de "
                 "Desenvolvedor. Depois rode de novo.")
    msix = achar_msix(origem)
    pacote = PASTA / "pacote"
    shutil.rmtree(pacote, ignore_errors=True)
    with zipfile.ZipFile(msix) as z:                       # MSIX é um zip: instala a partir da pasta aberta
        z.extractall(pacote)
    for sobra in ("AppxBlockMap.xml", "[Content_Types].xml", "AppxSignature.p7x"):
        (pacote / sobra).unlink(missing_ok=True)
    powershell("Get-AppxPackage -Name '*Bruma*' | Remove-AppxPackage")   # tira um teste anterior
    print("Instalando %s ..." % msix.name)
    codigo = powershell("$ErrorActionPreference='Stop'; Add-AppxPackage -Register '%s'" % (pacote / "AppxManifest.xml"))
    if codigo != 0:
        sys.exit("O Windows recusou o pacote (veja a mensagem acima) e mande para a conversa.")
    print("Instalado. Abra pelo menu Iniciar: Bruma. Para desinstalar: python instalar_teste.py --remover")


def main() -> None:
    ap = argparse.ArgumentParser(description="Instala o MSIX de teste do Bruma (modo desenvolvedor).")
    ap.add_argument("arquivo", nargs="?", help="o .zip do artefato Bruma-Loja ou o .msix")
    ap.add_argument("--remover", action="store_true", help="desinstala o Bruma de teste")
    args = ap.parse_args()
    if sys.platform != "win32":
        sys.exit("Só funciona no Windows.")
    if args.remover:
        remover()
    elif args.arquivo:
        instalar(Path(args.arquivo).expanduser().resolve())
    else:
        ap.print_help()


if __name__ == "__main__":
    main()
