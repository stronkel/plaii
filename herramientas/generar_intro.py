#!/usr/bin/env python3
"""Sonido de la intro de Plaii (sonidos/intro.wav): la misma síntesis que el prototipo de Antonio
(intro_animada_de_plaii.html, Web Audio) pasada a un solo archivo con los tiempos de la animación:
golpecitos de marimba al salir cada letra, rebotes de los puntos y el acorde final (Cmaj9).
Uso: python3 herramientas/generar_intro.py"""
import os
import numpy as np
from scipy.io import wavfile

FS = 44100
DUR = 4.4
DEST = os.path.join(os.path.dirname(__file__), "..", "sonidos", "intro.wav")


def env_exp(t, ataque, pico, fin, dur):
    """Ganancia: 0.001 → pico en `ataque` (lineal) → 0.001 en `dur` (exponencial)."""
    g = np.zeros_like(t)
    a = t < ataque
    g[a] = 0.001 + (pico - 0.001) * t[a] / ataque
    b = (t >= ataque) & (t < dur)
    k = np.log(fin / pico) / (dur - ataque)
    g[b] = pico * np.exp(k * (t[b] - ataque))
    return g


def barrido(t, f0, f1, t1, f2=None, t2=None):
    """Frecuencia instantánea con rampas exponenciales (como exponentialRampToValueAtTime)."""
    f = np.full_like(t, f0, dtype=float)
    m = t < t1
    f[m] = f0 * (f1 / f0) ** (t[m] / t1)
    f[~m] = f1
    if f2 is not None:
        m2 = t >= t1
        u = np.clip((t[m2] - t1) / (t2 - t1), 0, 1)
        f[m2] = f1 * (f2 / f1) ** u
    return f


def osc(f, forma="sine"):
    fase = 2 * np.pi * np.cumsum(f) / FS
    if forma == "triangle":
        return 2 / np.pi * np.arcsin(np.sin(fase))
    return np.sin(fase)


def pop(freq):
    t = np.arange(int(0.18 * FS)) / FS
    a = osc(barrido(t, freq * 0.85, freq, 0.035)) * env_exp(t, 0.01, 0.16, 0.001, 0.16)
    t2 = t[: int(0.06 * FS)]
    b = osc(np.full_like(t2, freq * 2.98), "triangle") * env_exp(t2, 0.005, 0.04, 0.001, 0.05)
    a[: len(b)] += b
    return a


def rebote(base, pico, dur):
    t = np.arange(int((dur + 0.02) * FS)) / FS
    f = barrido(t, base, pico, dur * 0.45, base * 1.15, dur)
    return osc(f) * env_exp(t, 0.015, 0.18, 0.001, dur)


def acorde():
    notas = [523.25, 659.25, 783.99, 987.77, 1174.66]
    sal = np.zeros(int(1.6 * FS))
    for i, f in enumerate(notas):
        ini = int(i * 0.032 * FS)
        t = np.arange(int(1.4 * FS)) / FS
        a = osc(np.full_like(t, f)) * env_exp(t, 0.025, 0.11, 0.0008, 1.35)
        t2 = t[: int(0.7 * FS)]
        b = osc(np.full_like(t2, f * 2), "triangle") * env_exp(t2, 0.02, 0.025, 0.0005, 0.65)
        a[: len(b)] += b
        sal[ini: ini + len(a)] += a[: len(sal) - ini]
    return sal


def main():
    pista = np.zeros(int(DUR * FS))

    def poner(x, t):
        i = int(t * FS)
        n = min(len(x), len(pista) - i)
        pista[i: i + n] += x[:n]

    for t, f in [(0.08, 392.00), (0.19, 440.00), (0.30, 493.88), (0.41, 523.25), (0.52, 587.33)]:
        poner(pop(f), t)
    poner(rebote(330, 520, 0.16), 1.15)
    poner(rebote(420, 680, 0.18), 1.50)
    poner(rebote(440, 740, 0.18), 1.88)
    poner(rebote(523, 784, 0.17), 1.92)
    poner(rebote(587, 880, 0.16), 2.48)
    poner(acorde(), 2.78)
    pista /= max(1e-9, np.max(np.abs(pista))) / 0.85
    wavfile.write(DEST, FS, (pista * 32767).astype(np.int16))
    print("Hecho:", DEST)


if __name__ == "__main__":
    main()
