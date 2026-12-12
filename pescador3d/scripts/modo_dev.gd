extends RefCounted
## v0.9.16: as ferramentas de desenvolvedor só existem no modo de teste.
##
## Ligado quando: o jogo roda pelo editor do Godot ou num build de depuração; o .exe é aberto com --dev
## (atalho com o destino "Bruma.exe --dev"); ou a variável de ambiente PESCADOR_DEV=1 existe
## (no Windows, uma vez só, no Prompt de Comando: setx PESCADOR_DEV 1).
## No jogo lançado (build de lançamento, sem nada disso) fica desligado.
##
## O que depende dele: painel do desenvolvedor (;), Modo Construtor (F9), Mesa de som (F8) e as teclas de teste
## T (avança 3 h no mar), K (clima), F4 (diagnóstico), F6 (estado do mar) e F7 (temporal).

static var _ligado: int = -1

static func ligado() -> bool:
    if _ligado < 0:
        var sim: bool = OS.is_debug_build() or OS.get_environment("PESCADOR_DEV") == "1" \
                or "--dev" in OS.get_cmdline_args() or "--dev" in OS.get_cmdline_user_args()
        _ligado = 1 if sim else 0
    return _ligado == 1

## Para as sondas: força o modo (true/false) sem depender de como o jogo foi aberto.
static func forcar(valor: bool) -> void:
    _ligado = 1 if valor else 0
