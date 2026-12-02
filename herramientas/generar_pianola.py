#!/usr/bin/env python3
"""Muestras de piano de «Pianola» (música generativa de Plaii), sintetizadas por nosotros.

Uso: python3 herramientas/generar_pianola.py  →  sonidos/pianola_NN.ogg (NN = nota MIDI)

Una muestra cada tres semitonos de C2 a C6; Plaii cubre las de en medio con pitch_scale.
Síntesis: parciales con inarmonicidad de cuerda (f_k = k·f0·√(1+B·k²)), tres cuerdas un poco
desafinadas entre sí (coro), caída en dos tramos (golpe y sostenido), parciales agudos que se
apagan antes, ruido corto de macillo y un cuerpo resonante suave. Sin muestras de nadie.
"""
import os
import subprocess
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

FS = 44100
DEST = os.path.join(os.path.dirname(__file__), "..", "sonidos")
NOTAS = list(range(36, 85, 3))   # C2 … C6


def nota(midi: int, dur: float = 6.0) -> np.ndarray:
    f0 = 440.0 * 2 ** ((midi - 69) / 12)
    n = int(FS * dur)
    t = np.arange(n) / FS
    B = 0.00012 * (2 ** ((midi - 60) / 24))           # más inarmonía en los agudos
    grave = np.clip((72 - midi) / 36, 0, 1)            # 1 en los graves, 0 en los agudos
    sal = np.zeros(n)
    rng = np.random.default_rng(midi)
    k_max = int(min(28, 9000 / f0))
    for desafino in (-0.7, 0.0, 0.8):                  # cents: tres cuerdas
        fd = f0 * 2 ** (desafino / 1200)
        for k in range(1, k_max + 1):
            fk = k * fd * np.sqrt(1 + B * k * k)
            if fk > 16000:
                break
            amp = (1.0 / k ** (1.15 + 0.25 * (1 - grave))) * (1.0 if k == 1 else 0.9)
            # posición del macillo (~1/8 de la cuerda): algunos parciales más flojos
            amp *= 0.35 + 0.65 * abs(np.sin(np.pi * k / 8.3))
            golpe = 0.9 + 0.12 * k + 1.8 * (1 - grave)       # caída rápida del golpe
            sost = 0.35 + 0.05 * k + 0.9 * (1 - grave)       # caída lenta del sostenido
            env = 0.55 * np.exp(-golpe * t) + 0.45 * np.exp(-sost * t)
            fase = rng.uniform(0, 2 * np.pi)
            sal += amp * env * np.sin(2 * np.pi * fk * t + fase)
    # ataque de 2 ms y apagado suave al final
    ataque = np.minimum(1.0, t / 0.002)
    final = np.clip((dur - t) / 1.2, 0, 1) ** 2
    sal *= ataque * final
    # macillo: ruido filtrado muy corto
    b, a = butter(2, [min(0.99, 900 / (FS / 2)), min(0.99, 5000 / (FS / 2))], btype="band")
    ruido = lfilter(b, a, rng.normal(0, 1, n)) * np.exp(-t * 90) * 0.06
    sal += ruido
    # cuerpo: un poco de grave cálido y menos brillo arriba
    b2, a2 = butter(1, min(0.99, (2500 + 4000 * (1 - grave)) / (FS / 2)))
    sal = 0.75 * lfilter(b2, a2, sal) + 0.25 * sal
    return sal / (np.max(np.abs(sal)) + 1e-9) * 0.8


def main() -> None:
    os.makedirs(DEST, exist_ok=True)
    for m in NOTAS:
        x = nota(m)
        wav = os.path.join(DEST, "pianola_%d.wav" % m)
        wavfile.write(wav, FS, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
                        os.path.join(DEST, "pianola_%d.ogg" % m)], check=True)
        os.remove(wav)
    print("Hecho:", len(NOTAS), "notas")


if __name__ == "__main__":
    main()
