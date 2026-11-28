#!/usr/bin/env python3
"""Genera los sonidos y la música de menú de Plaii (síntesis propia, sin muestras de terceros).
Uso: python3 herramientas/generar_sonidos.py  →  sonidos/*.wav y sonidos/musica_calma.ogg"""
import numpy as np, wave, os

SR = 44100
DEST = os.path.join(os.path.dirname(__file__), "..", "sonidos")


def nota(n):  # n = semitonos desde La 440
    return 440.0 * 2 ** (n / 12)


def env(t, a=0.005, d=0.2):
    return np.minimum(t / a, 1.0) * np.exp(-t / d)


def tono(f, dur, a=0.005, d=0.15, forma="seno", vol=0.5):
    t = np.arange(int(SR * dur)) / SR
    if forma == "seno":
        o = np.sin(2 * np.pi * f * t)
    elif forma == "campana":  # seno + parciales inarmónicas suaves
        o = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t / 0.08) \
            + 0.2 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / 0.04)
    elif forma == "tri":
        o = 2 / np.pi * np.arcsin(np.sin(2 * np.pi * f * t))
    return o * env(t, a, d) * vol


def mezcla(*partes):
    n = max(len(p) + int(o * SR) for o, p in partes)
    s = np.zeros(n)
    for o, p in partes:
        i = int(o * SR)
        s[i:i + len(p)] += p
    return s


def guardar(nombre, s, sr=SR):
    s = s / max(1e-9, np.max(np.abs(s))) * 0.8
    datos = (s * 32767).astype(np.int16)
    with wave.open(os.path.join(DEST, nombre + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(datos.tobytes())


# Efectos de navegación
guardar("mover", tono(nota(15), 0.06, d=0.025, vol=0.35))
guardar("aceptar", mezcla((0, tono(nota(10), 0.12, d=0.05, forma="campana")), (0.055, tono(nota(17), 0.2, d=0.08, forma="campana"))))
guardar("atras", mezcla((0, tono(nota(12), 0.1, d=0.04)), (0.05, tono(nota(5), 0.16, d=0.06))))
guardar("seccion", mezcla(*[(i * 0.03, tono(nota(n), 0.25, d=0.09, forma="tri", vol=0.3)) for i, n in enumerate([3, 7, 10])]))
guardar("error", mezcla((0, tono(nota(-2), 0.12, d=0.06, forma="tri")), (0.09, tono(nota(-3), 0.2, d=0.08, forma="tri"))))
guardar("logro", mezcla(*[(i * 0.07, tono(nota(n), 0.6, d=0.25, forma="campana")) for i, n in enumerate([3, 7, 10, 15, 19])]))
# (La intro y los temas de cada sección están en generar_musica.py.)

# Música de menú: bucle tranquilo de 16 compases a 84 ppm (pad + arpegio + bajo), 22 050 Hz.
SRM = 22050
bpm = 84; negra = 60 / bpm; compas = 4 * negra
acordes = [[-9, -5, -2, 2], [-14, -10, -7, -3], [-11, -7, -4, 0], [-16, -12, -9, -5]]  # Do maj7, la m7, Fa maj7, Sol 7 (aprox.)
total = int(SRM * compas * 16)
musica = np.zeros(total)
t_all = np.arange(total) / SRM
for c in range(16):
    acorde = acordes[(c // 2) % 4]
    ini = int(c * compas * SRM); fin = int((c + 1) * compas * SRM)
    t = np.arange(fin - ini) / SRM
    lento = np.minimum(t / 0.6, 1.0) * np.minimum((compas - t) / 0.4, 1.0)
    for n in acorde:  # pad
        f = nota(n)
        musica[ini:fin] += 0.10 * lento * (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 2.003 * t))
    musica[ini:fin] += 0.16 * lento * np.sin(2 * np.pi * nota(acorde[0] - 12) * t)  # bajo
    for k in range(8):  # arpegio en corcheas
        n = acorde[[0, 1, 2, 3, 2, 1, 2, 3][k]] + 12
        i0 = ini + int(k * negra / 2 * SRM)
        dur = int(negra * 1.2 * SRM)
        tt = np.arange(dur) / SRM
        nota_s = 0.09 * np.sin(2 * np.pi * nota(n) * tt) * env(tt, 0.01, 0.35)
        j = min(i0 + dur, total)
        musica[i0:j] += nota_s[:j - i0]
# Fundido circular para que el bucle no dé salto
x = int(0.05 * SRM)
musica[:x] *= np.linspace(0, 1, x); musica[-x:] *= np.linspace(1, 0, x)
guardar("menu", musica, SRM)
# Tema «Calma» (el primero de Plaii), en Ogg Vorbis para la carpeta de música.
import subprocess
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(DEST, "menu.wav"), "-c:a", "libvorbis", "-q:a", "4",
                os.path.join(DEST, "musica_calma.ogg")], check=True)
os.remove(os.path.join(DEST, "menu.wav"))
print("ok")


# ---------- Juegos de efectos de los paquetes «Cristal» y «8 bits» ----------
def cuadrada(f, dur, d=0.08, vol=0.3):
    t = np.arange(int(SR * dur)) / SR
    return np.sign(np.sin(2 * np.pi * f * t)) * env(t, 0.001, d) * vol


def cristal(f, dur, d=0.3, vol=0.4):
    t = np.arange(int(SR * dur)) / SR
    o = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t / 0.05)
    eco = np.zeros_like(o)
    k = int(0.09 * SR)
    eco[k:] = o[:-k] * 0.3
    return (o + eco) * env(t, 0.002, d) * vol


for sufijo, inst in (("_cristal", cristal), ("_8bits", cuadrada)):
    guardar("mover" + sufijo, inst(nota(19), 0.12 if sufijo == "_cristal" else 0.05, 0.04 if sufijo == "_cristal" else 0.02, 0.25))
    guardar("aceptar" + sufijo, mezcla((0, inst(nota(14), 0.25, 0.1)), (0.06, inst(nota(21), 0.4, 0.15))))
    guardar("atras" + sufijo, mezcla((0, inst(nota(16), 0.2, 0.06)), (0.06, inst(nota(9), 0.3, 0.1))))
    guardar("seccion" + sufijo, mezcla(*[(i * 0.04, inst(nota(n), 0.4, 0.12, 0.25)) for i, n in enumerate([7, 11, 14, 19])]))
    guardar("error" + sufijo, mezcla((0, inst(nota(1), 0.2, 0.08)), (0.1, inst(nota(0), 0.3, 0.1))))
    guardar("logro" + sufijo, mezcla(*[(i * 0.08, inst(nota(n), 0.8, 0.3)) for i, n in enumerate([7, 11, 14, 19, 23, 26])]))
print("efectos de paquetes ok")
