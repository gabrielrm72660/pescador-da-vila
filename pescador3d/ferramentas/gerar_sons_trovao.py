#!/usr/bin/env python3
"""TESTE (14/12): trovões em 3 camadas, como no estudo de tempestades (claude/estudo_tempestade_raios.md, item C).
  trovao_estalo_1..3.ogg  - o estalo do canal (2 a 10 kHz): rasgo seco de estalidos cada vez mais densos (mono, 3D no jogo)
  trovao_corpo_1..3.ogg   - o corpo (100 a 450 Hz): a pancada surda que vem logo depois (mono)
  trovao_rumble_1..3.ogg  - o ronco (28 a 110 Hz): cauda de 4 a 8 s, rolando, em estéreo
O jogo (scripts/tempestade.gd) sorteia uma versão de cada camada, atrasa pela distância (d / 343 m/s), filtra o
estalo (passa-baixa 16000·e^(−d/420)) e põe mais reverb quanto mais longe.
Uso: python3 ferramentas/gerar_sons_trovao.py   (precisa de numpy, scipy e ffmpeg)"""
import pathlib, subprocess, wave
import numpy as np
from scipy import signal

RAIZ = pathlib.Path(__file__).resolve().parent.parent
SR = 44100
rng = np.random.default_rng(1412)


def salvar(nome, s):
    s = np.atleast_2d(s)
    if s.shape[0] < s.shape[1]:
        s = s.T
    s = s / (np.max(np.abs(s)) + 1e-9) * 0.89
    n = int(0.004 * SR)                                  # sem clique no fim
    s[-n:] *= np.linspace(1, 0, n)[:, None]
    wav = RAIZ / "ferramentas" / ("_%s.wav" % nome)
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(s.shape[1]); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((s * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "5",
                    str(RAIZ / "assets" / "sons" / (nome + ".ogg"))], check=True)
    wav.unlink()
    print("assets/sons/%s.ogg  %.2f s" % (nome, len(s) / SR))


def faixa(x, lo, hi, ordem=4):
    sos = signal.butter(ordem, [lo, hi], btype="bandpass", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def baixa(x, f, ordem=4):
    sos = signal.butter(ordem, f, btype="lowpass", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def envelope(t, ataque, queda):
    return (1 - np.exp(-t / ataque)) * np.exp(-t / queda)


def estalo(semente):
    r = np.random.default_rng(semente)
    dur = r.uniform(0.7, 1.15)
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    # o rasgo: estalidos cada vez mais densos nos primeiros ~120 ms, depois rareando
    pos = 0.0
    while pos < dur * 0.8:
        densidade = 2500 * np.exp(-((pos - 0.10) / 0.09) ** 2) + 160 * np.exp(-pos / 0.25) + 20
        pos += r.exponential(1.0 / densidade)
        i = int(pos * SR)
        if i >= n - 200:
            break
        larg = r.integers(6, 60)
        clique = r.normal(0, 1, larg) * np.exp(-np.arange(larg) / (larg / 3))
        x[i:i + larg] += clique * r.uniform(0.3, 1.0) * np.exp(-pos / 0.35)
    # a frente de choque: um estalo seco no começo
    k = int(0.012 * SR)
    x[:k] += r.normal(0, 1, k) * np.exp(-np.arange(k) / (k / 4)) * 2.2
    x = faixa(x, 1800, 10500, 3) + 0.25 * faixa(x, 600, 1800, 2)
    return x * envelope(t, 0.002, 0.30)


def corpo(semente):
    r = np.random.default_rng(semente)
    dur = r.uniform(1.4, 2.0)
    n = int(dur * SR)
    t = np.arange(n) / SR
    ruido = r.normal(0, 1, n)
    x = faixa(ruido, 90, 460, 3)
    # duas ou três pancadas encavaladas (o canal tem vários trechos a distâncias diferentes)
    env = np.zeros(n)
    for k in range(r.integers(2, 4)):
        t0 = 0.0 if k == 0 else r.uniform(0.05, 0.35)
        tt = np.clip(t - t0, 0, None)
        env += (t >= t0) * envelope(tt, 0.012, r.uniform(0.25, 0.5)) * (1.0 if k == 0 else r.uniform(0.4, 0.8))
    x = x * env
    x += 0.35 * baixa(r.normal(0, 1, n), 120, 2) * envelope(t, 0.02, 0.6)
    return x


def rumble(semente, fonte=None):
    r = np.random.default_rng(semente)
    dur = r.uniform(5.0, 8.0)
    n = int(dur * SR)
    t = np.arange(n) / SR
    canais = []
    rolo = np.zeros(n)
    for k in range(r.integers(4, 7)):                    # o ronco rola: ondas de volume que chegam e vão
        c = r.uniform(0.2, dur * 0.7)
        rolo += r.uniform(0.4, 1.0) * np.exp(-((t - c) / r.uniform(0.35, 1.1)) ** 2)
    rolo = rolo / rolo.max() * envelope(t, 0.15, dur * 0.35)
    for lado in range(2):
        marrom = np.cumsum(r.normal(0, 1, n))
        marrom -= baixa(marrom, 8, 2)                    # tira a deriva (sem DC)
        x = faixa(marrom, 28, 115, 3)
        x = x / (np.max(np.abs(x)) + 1e-9)
        x *= rolo * (1.0 + 0.15 * np.sin(2 * np.pi * r.uniform(0.3, 0.7) * t + lado))
        canais.append(x)
    s = np.stack(canais, axis=1)
    if fonte is not None:                                # mistura o trovão antigo, abafado, como textura
        f = fonte[: n] if len(fonte) >= n else np.pad(fonte, (0, n - len(fonte)))
        f = baixa(f, 160, 4)
        f = f / (np.max(np.abs(f)) + 1e-9)
        s[:, 0] += 0.45 * f
        s[:, 1] += 0.45 * np.roll(f, int(0.011 * SR))
    return s


def ler_ogg(caminho):
    wav = RAIZ / "ferramentas" / "_fonte.wav"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(caminho), "-ac", "1", "-ar", str(SR), str(wav)], check=True)
    with wave.open(str(wav)) as w:
        d = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32767
    wav.unlink()
    return d


if __name__ == "__main__":
    antigo = RAIZ / "assets" / "sons" / "trovao.ogg"
    fonte = ler_ogg(antigo) if antigo.exists() else None
    for i in range(3):
        salvar("trovao_estalo_%d" % (i + 1), estalo(100 + i))
        salvar("trovao_corpo_%d" % (i + 1), corpo(200 + i))
        salvar("trovao_rumble_%d" % (i + 1), rumble(300 + i, fonte if i == 2 else None))
