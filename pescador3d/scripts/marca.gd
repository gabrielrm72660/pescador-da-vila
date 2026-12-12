extends RefCounted
## Nome, ícone e versão do jogo num lugar só (tela inicial, janela, menu).
const NOME := "Bruma"
const ICONE := "res://assets/marca/icone.png"
## v0.9.16: a versão vem do project.godot (config/version), o único lugar onde se escreve à mão.
## O GitHub Actions copia a mesma versão para o .exe (export_presets) e o instalador.
static var VERSAO: String = "v" + String(ProjectSettings.get_setting("application/config/version", "0.0.0"))
