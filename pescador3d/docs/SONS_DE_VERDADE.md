# Sons de verdade no Bruma — o que baixar e como entrar no jogo

Hoje todo som do jogo é sintetizado (`ferramentas/sons/gerar_*.py`): feito por código, sem gravação de ninguém.
Funciona, mas gravação de verdade tem detalhe que síntese não alcança — principalmente o mar, o vento, a chuva e o
motor, que ficam tocando o tempo todo.

A troca é som por som: dá para trocar só o mar e deixar o resto como está. O que não for trocado continua sintetizado.

## 1. A regra da licença (o repositório é público)

O código está num repositório público no GitHub, então os arquivos de som são **redistribuídos** junto. Isso descarta
muita coisa que à primeira vista parece livre:

| Pode | Não pode |
| --- | --- |
| **CC0** / domínio público (pode redistribuir, sem crédito obrigatório) | **Pixabay**, Mixkit e afins: proíbem redistribuir o arquivo de som |
| **CC-BY** com o autor creditado na tela (a ferramenta cobra o nome) | **BBC Sound Effects**: só uso pessoal e educativo |
| Gravação sua, feita com o seu celular | Som tirado de vídeo, jogo ou filme |
| Som sintetizado (o que já existe aqui) | **CC-BY-NC** e **CC-BY-SA** (o NC proíbe uso comercial; o SA contamina o projeto) |

Onde achar CC0:

- **freesound.org** — a maior fonte. Busque e filtre por licença **Creative Commons 0**. Precisa de conta (grátis) para baixar.
- **archive.org** — gravações antigas em domínio público.
- **commons.wikimedia.org** — procure por "sound" / "recording"; a página de cada arquivo diz a licença.
- **opengameart.org** — filtro de licença CC0; mais sons de interface que de mar.

Na dúvida, não baixe: um som sintetizado que já está no jogo é melhor do que um problema de licença no lançamento.

## 2. O que baixar

Busque em **inglês** (o acervo é quase todo em inglês). Os termos abaixo são os que trazem o som certo mais rápido.

### Os cinco que mais importam (tocam sem parar)

| som do jogo | o que procurar | tem que ter | não pode ter |
| --- | --- | --- | --- |
| `mar` | `open ocean ambience`, `sea swell boat deck` | marulho largo, 40 s ou mais, estéreo | onda quebrando na praia, gaivota, vozes, música |
| `vento` | `wind at sea`, `offshore wind` | vento limpo, 20 s ou mais | assobio de fresta, folhas, árvore, microfone batendo |
| `chuva` | `heavy rain on water`, `rain on sea` | chuva na água, 30 s ou mais | telhado, calçada, trovão (o trovão é um som à parte) |
| `motor_diesel` | `small boat diesel engine idle`, `fishing boat engine loop` | rotação constante, de fora do motor, 12 s ou mais | acelerada, marcha, buzina, rádio |
| `agua_casco` | `water against hull`, `boat bow wave` | água correndo rente ao casco | hélice, motor, mergulho |

Esses cinco rodam em laço. Pegue sempre **mais tempo do que o alvo**: a ferramenta usa 2 s a mais para emendar o laço
sem clique. Gravação curta ela repete, mas repetição se nota.

### Os avulsos (tocam uma vez)

| som do jogo | o que procurar |
| --- | --- |
| `onda`, `onda_2`, `onda_3` | `wave breaking shore` — três gravações **diferentes**, senão a costa fica robótica |
| `trovao` | `distant thunder rumble` |
| `sino_bordo` | `ship bell single strike` |
| `sino_bruma` | `buoy bell distant`, `bell buoy fog` |
| `aviso` | `cockpit warning beep`, `panel alarm beep` |
| `buzina` | `boat horn short` |
| `estalo` | `fishing line snap`, `rope snap` |
| `tensao` | `rope creak`, `fishing reel drag` |
| `captura` | `fish dropped on deck`, `wet slap` |
| `peixe` | `fish splashing water` |
| `acerto`, `perfeito` | `soft wooden click`, `marimba note` — curtinhos, nada de som de app |
| `pesca_lancar` | `fishing cast whoosh water` |
| `baleia_sopro` | `whale blow spout` |
| `sussurro`, `canto`, `grave`, `batida` | horror leve: `female humming distant`, `low rumble drone`, `hull knock`. Veja a nota abaixo |

Nota sobre o horror: `sussurro`, `canto`, `grave` e `batida` são os únicos em que a síntese está **melhor** do que a
maioria das gravações — gravação de voz fica reconhecível e tira o medo. Deixe para o fim, ou nem troque.

### As trilhas

`musica_tarde`, `musica_final_do_dia` e `musica_noite` são músicas, não efeitos. Se um dia entrar música de verdade,
tem que ser CC0 ou composta para o jogo; a ferramenta aceita as três vagas do mesmo jeito.

## 3. Como entrar no jogo

```
python ferramentas/sons/importar_sons.py --modelo     # cria a planilha
python ferramentas/sons/importar_sons.py --conferir   # mostra o que faria, sem gravar
python ferramentas/sons/importar_sons.py              # grava
python ferramentas/sons/importar_sons.py --so mar     # só um som, para ir testando aos poucos
```

1. Ponha os arquivos baixados (`.wav`, `.mp3`, `.flac`, `.ogg`, qualquer um) em `arte_original/sons_baixados/`.
2. `--modelo` cria `arte_original/sons_baixados/fontes.csv`, com uma linha por som do jogo. Preencha **só** as linhas
   dos sons que você baixou:

   | coluna | o que vai |
   | --- | --- |
   | `destino` | o nome do som no jogo (já vem preenchido) |
   | `arquivo` | o nome do arquivo que você baixou |
   | `inicio`, `fim` | segundos do trecho que você quer (vazio = o arquivo todo) |
   | `licenca` | `cc0`, `pd` ou `cc-by-4.0` |
   | `autor` | obrigatório no CC-BY |
   | `fonte` | o endereço de onde veio |

3. `--conferir` mostra duração, volume e os avisos. Se disser que precisou de mais de 24 dB de ganho, quase sempre é o
   som errado (ou um trecho em silêncio).
4. Sem `--conferir`, ela grava `assets/sons/<nome>.ogg`, guarda o som sintetizado antigo em
   `arte_original/sons_sintetizados/` (não se perde) e escreve `docs/CREDITOS_SONS.md`.
5. No jogo, abra a **Mesa de som (F8)** e ouça canal por canal. O volume de cada arquivo novo já sai igual ao do
   antigo, então a mixagem continua valendo — o que sobra é o ajuste fino de ouvido.

## 4. O que a ferramenta faz com cada arquivo

- Decodifica para 44,1 kHz e para o número de canais que a vaga usa (mono ou estéreo).
- Tira o nível contínuo (aquele deslocamento que alguns gravadores deixam).
- Nos laços: corta no tamanho alvo com 2 s sobrando e emenda o fim por cima do começo em curva de cosseno.
- Nos avulsos: tira o silêncio das pontas e põe entrada de 8 ms e saída de 30 ms (sem isso, dá clique).
- Iguala o volume ao do arquivo que o jogo usa hoje (RMS), com teto de −1 dBFS para não estourar.
- Grava em Vorbis (`-q 6`), que é o formato que o resto dos sons já usa.

Se um arquivo não entrar (nome errado, licença não aceita, formato quebrado), ela diz qual e segue com os outros.
