#!/usr/bin/env python3
"""Música de Plaii: temas originales por sección, sintetizados aquí (sin muestras de terceros).

Uso: python3 herramientas/generar_musica.py  →  sonidos/musica_*.ogg e intro.wav
     python3 herramientas/generar_musica.py variantes [carpeta]  →  variaciones de Plaza
     python3 herramientas/generar_musica.py ambientes  →  capas y notas de los paquetes Cristal y Piano
Necesita numpy, scipy y ffmpeg (para Ogg Vorbis).

Temas (todos compuestos para Plaii; el aire de cada uno, no la melodía, recuerda a la música
de menús de consola de los 2000 y al jazz de centro comercial):
  plaza     Inicio y Juegos: bossa ligera con marimba, guitarra y piano eléctrico.
  galerias  Ajustes: jazz de centro comercial, vibráfono y contrabajo andando.
  vitrina   Trofeos: campanitas y pad, alegre y tranquilo.
  estudio   Galería: ambiental, kalimba y pad.
  intro     Jingle de arranque: los dos puntos de las íes caen y botan (sincronizado con intro.gd).
"""
import os, subprocess, tempfile, wave
import numpy as np
from scipy.signal import lfilter, butter

SR = 44100
DEST = os.path.join(os.path.dirname(__file__), "..", "sonidos")
rng = np.random.default_rng(7)

NOMBRES = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}


def n(s):
    """«F#4» → semitonos desde La 4."""
    base = NOMBRES[s[0]]
    i = 1
    while i < len(s) and s[i] in "#b":
        base += 1 if s[i] == "#" else -1
        i += 1
    return base + (int(s[i:]) - 4) * 12


def hz(x):
    return 440.0 * 2 ** ((n(x) if isinstance(x, str) else x) / 12)


def env(t, a, d, s=0.0, sus=None):
    e = np.minimum(t / max(a, 1e-4), 1.0) * (s + (1 - s) * np.exp(-t / d))
    if sus is not None:   # nota soltada en «sus» segundos
        e *= np.clip(1 - (t - sus) / 0.08, 0, 1)
    return e


# ---------- Instrumentos (mono, devuelven un array) ----------

def rhodes(f, dur, vol=0.5):
    t = np.arange(int(SR * (dur + 1.2))) / SR
    idx = 1.6 * np.exp(-t / 0.25)
    o = np.sin(2 * np.pi * f * t + idx * np.sin(2 * np.pi * f * t))
    o += 0.25 * np.sin(2 * np.pi * f * 7.0 * t) * np.exp(-t / 0.03)   # «tine»
    o *= 1 + 0.15 * np.sin(2 * np.pi * 4.8 * t)
    return vol * o * env(t, 0.003, 0.9, 0.0, dur)


def marimba(f, dur, vol=0.5):
    t = np.arange(int(SR * 0.9)) / SR
    o = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.28) + 0.35 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t / 0.06) \
        + 0.12 * np.sin(2 * np.pi * f * 9.2 * t) * np.exp(-t / 0.015)
    return vol * o * np.minimum(t / 0.002, 1)


def vibes(f, dur, vol=0.5):
    t = np.arange(int(SR * (dur + 1.5))) / SR
    o = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * f * 4.0 * t) * np.exp(-t / 0.2)
    o *= 1 + 0.35 * np.sin(2 * np.pi * 5.5 * t)
    return vol * o * env(t, 0.002, 1.4, 0.0, dur + 0.4)


def campana(f, dur, vol=0.5):
    t = np.arange(int(SR * 2.0)) / SR
    o = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.9) + 0.4 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t / 0.3) \
        + 0.2 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / 0.1)
    return vol * o * np.minimum(t / 0.002, 1)


def kalimba(f, dur, vol=0.5):
    t = np.arange(int(SR * 1.6)) / SR
    o = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.6) + 0.3 * np.sin(2 * np.pi * f * 5.95 * t) * np.exp(-t / 0.05)
    return vol * o * np.minimum(t / 0.003, 1)


def cuadrada(f, dur, vol=0.5, ciclo=0.5):
    """Onda de pulso suavizada (aire 8 bits, sin aliasing feo)."""
    t = np.arange(int(SR * (dur + 0.05))) / SR
    o = np.sign(np.sin(2 * np.pi * f * t) - np.cos(np.pi * ciclo))
    b, a = butter(1, 6000 / (SR / 2))
    o = lfilter(b, a, o)
    return vol * 0.5 * o * env(t, 0.002, 0.25, 0.55, dur)


def triangular(f, dur, vol=0.5):
    t = np.arange(int(SR * (dur + 0.05))) / SR
    o = 2 / np.pi * np.arcsin(np.sin(2 * np.pi * f * t))
    return vol * o * env(t, 0.002, 0.4, 0.7, dur)


def pizzicato(f, dur, vol=0.5):
    t = np.arange(int(SR * 0.5)) / SR
    o = np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t / 0.05) + 0.2 * np.sin(2 * np.pi * 3 * f * t) * np.exp(-t / 0.03)
    return vol * o * np.exp(-t / 0.16) * np.minimum(t / 0.003, 1)


def ruido_8bits(dur, vol=0.2):
    t = np.arange(int(SR * dur)) / SR
    x = np.repeat(rng.uniform(-1, 1, int(SR * dur / 8) + 1), 8)[:len(t)]
    return vol * x * np.exp(-t / (dur / 3))


def cuerda(f, dur, vol=0.5, brillo=0.5):
    """Guitarra de nailon (Karplus-Strong)."""
    largo = int(SR * (dur + 0.6))
    p = int(round(SR / f))
    ruido = rng.uniform(-1, 1, p)
    ruido = lfilter([brillo, 1 - brillo], [1], ruido)
    x = np.zeros(largo)
    x[:p] = ruido
    b = [0.0] * p + [0.5, 0.5]
    y = lfilter([1.0], np.r_[1.0, np.zeros(p - 1), -0.497, -0.497], x)
    t = np.arange(largo) / SR
    return vol * y * env(t, 0.001, 9.0, 0.0, dur + 0.15)


def bajo(f, dur, vol=0.6):
    t = np.arange(int(SR * (dur + 0.3))) / SR
    o = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t / 0.1)
    return vol * o * env(t, 0.004, 0.7, 0.35, dur)


def pad(fs, dur, vol=0.25):
    t = np.arange(int(SR * (dur + 1.0))) / SR
    o = np.zeros_like(t)
    for f in fs:
        for d in (-0.12, 0.0, 0.13):
            ff = f * 2 ** (d / 12)
            o += 2 * ((ff * t) % 1.0) - 1
    b, a = butter(2, 1400 / (SR / 2))
    o = lfilter(b, a, o) / (3 * len(fs))
    e = np.minimum(t / 0.6, 1.0) * np.clip(1 - (t - dur) / 1.0, 0, 1)
    return vol * o * e


def ruido(dur, corte_bajo, corte_alto=None):
    x = rng.uniform(-1, 1, int(SR * dur))
    if corte_alto:
        b, a = butter(2, [corte_bajo / (SR / 2), corte_alto / (SR / 2)], btype="band")
    else:
        b, a = butter(2, corte_bajo / (SR / 2), btype="high")
    return lfilter(b, a, x)


def bombo(vol=0.7):
    t = np.arange(int(SR * 0.35)) / SR
    f = 50 + 70 * np.exp(-t / 0.03)
    return vol * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.12)


def aro(vol=0.35):
    t = np.arange(int(SR * 0.05)) / SR
    return vol * (ruido(0.05, 1500, 4000) * np.exp(-t / 0.006) + 0.6 * np.sin(2 * np.pi * 1700 * t) * np.exp(-t / 0.01))


def maraca(vol=0.12):
    t = np.arange(int(SR * 0.08)) / SR
    return vol * ruido(0.08, 6000) * np.exp(-t / 0.02) * np.minimum(t / 0.01, 1)


def ride(vol=0.12):
    t = np.arange(int(SR * 1.2)) / SR
    o = sum(np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) for f in (3200, 4710, 5930, 7250)) / 4
    return vol * (0.3 * o + 0.8 * ruido(1.2, 6000)) * np.exp(-t / 0.28)


def escobilla(vol=0.1):
    t = np.arange(int(SR * 0.22)) / SR
    return vol * ruido(0.22, 2500, 9000) * np.minimum(t / 0.05, 1) * np.exp(-t / 0.08)


def palmas(vol=0.25):
    t = np.arange(int(SR * 0.2)) / SR
    e = sum(np.exp(-np.maximum(t - k * 0.011, 0) / 0.012) * (t >= k * 0.011) for k in range(3))
    return vol * ruido(0.2, 900, 3000) * e


# ---------- Mezcla ----------

class Pista:
    def __init__(self, segundos):
        self.l = np.zeros(int(SR * segundos) + SR * 3)
        self.r = np.zeros_like(self.l)
        self.largo = int(SR * segundos)

    def poner(self, t, sonido, pan=0.0):
        i = int(t * SR)
        j = min(i + len(sonido), len(self.l))
        g_l, g_r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        self.l[i:j] += sonido[:j - i] * g_l
        self.r[i:j] += sonido[:j - i] * g_r

    def terminar(self, reverb=0.25, bucle=True):
        st = []
        for canal, desfase in ((self.l, 0), (self.r, 37)):
            seco = canal
            humedo = np.zeros_like(seco)
            for retardo, g in ((1557 + desfase, 0.82), (1617 + desfase, 0.8), (1491 + desfase, 0.81), (1422 + desfase, 0.79)):
                humedo += lfilter([1.0], np.r_[1.0, np.zeros(retardo - 1), -g], seco)
            for retardo in (225, 556):
                humedo = lfilter(np.r_[-0.5, np.zeros(retardo - 1), 1.0], np.r_[1.0, np.zeros(retardo - 1), -0.5], humedo)
            b, a = butter(1, 5000 / (SR / 2))
            humedo = lfilter(b, a, humedo) / 4
            mezcla = seco + reverb * humedo
            # La cola que pasa del final se suma al principio: el bucle no corta la reverberación.
            if bucle:
                cola = mezcla[self.largo:]
                parte = mezcla[:self.largo].copy()
                parte[:len(cola)] += cola[:self.largo]
            else:
                parte = mezcla[:self.largo]
            st.append(parte)
        s = np.stack(st, axis=1)
        return s / np.max(np.abs(s)) * 0.85


def guardar_ogg(nombre, estereo, calidad=4):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        ruta = tmp.name
    guardar_wav(ruta, estereo)
    salida = os.path.join(DEST, nombre + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", ruta, "-c:a", "libvorbis", "-q:a", str(calidad), salida], check=True)
    os.remove(ruta)
    print(nombre, "%.1f s" % (len(estereo) / SR), "%d kB" % (os.path.getsize(salida) // 1024), flush=True)


def guardar_wav(ruta, estereo):
    datos = (np.clip(estereo, -1, 1) * 32767).astype(np.int16)
    with wave.open(ruta, "wb") as w:
        w.setnchannels(2 if estereo.ndim == 2 else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(datos.tobytes())


def acorde(nombres):
    return [hz(x) for x in nombres.split()]


# ---------- Plaza (Inicio y Juegos): bossa ligera, 116 ppm, Fa mayor ----------

VARIANTES_PLAZA = {
    # nombre: (ppm, swing, melodía, acompañamiento, percusión, transporte, reverb)
    "original":  (116, 0.5, "marimba", "guitarra", "bossa", 0, 0.22),
    "salon":     (96, 0.5, "vibes", "rhodes", "escobillas", 0, 0.32),
    "saltarina": (132, 0.5, "kalimba", "pizzicato", "palmas", 2, 0.18),
    "8bits":     (120, 0.5, "cuadrada", "arpegio8", "ruido8", 0, 0.1),
    "swing":     (108, 0.64, "rhodes", "piano_swing", "ride", -2, 0.25),
}


def plaza(variante="original"):
    bpm, sw, lider, acomp, perc, transp, verb = VARIANTES_PLAZA[variante]
    def tp(x):
        return hz(n(x) + transp) if isinstance(x, str) else x * 2 ** (transp / 12)
    def tiempo(b):
        """Corchea a contratiempo con swing (b en negras)."""
        frac = b % 1
        return (b - frac + (sw if abs(frac - 0.5) < 1e-6 else frac))
    q = 60 / bpm
    compases = [
        # A
        ("F2", "E4 A4 C5 E5"), ("G2", "F4 Bb4 D5 F5"), ("A2", "E4 G4 C5 E5"), ("D2", "F4 A4 C5 E5"),
        ("G2", "F4 Bb4 D5 F5"), ("C2", "E4 Bb4 D5 A5"), ("F2", "E4 A4 C5 E5"), ("C2", "E4 G4 Bb4 D5"),
        # A'
        ("F2", "E4 A4 C5 E5"), ("G2", "F4 Bb4 D5 F5"), ("A2", "E4 G4 C5 E5"), ("D2", "F#4 A4 C5 Eb5"),
        ("G2", "F4 Bb4 D5 F5"), ("C2", "E4 Bb4 D5 A5"), ("F2", "E4 A4 C5 E5"), ("F2", "Eb4 A4 C5 E5"),
        # B
        ("Bb2", "D4 F4 A4 C5"), ("A2", "E4 G4 C5 E5"), ("G2", "F4 Bb4 D5 F5"), ("C2", "E4 Bb4 D5 G5"),
        ("Bb2", "D4 F4 A4 D5"), ("A2", "C#4 G4 B4 E5"), ("D2", "F4 A4 C5 E5"), ("C2", "E4 G4 Bb4 D5"),
    ]
    # Melodía (marimba): [compás, tiempo, duración, nota]; frases propias.
    frase_a = [(0, 0.5, "C5"), (1, 0.5, "A4"), (1.5, 0.5, "C5"), (2.5, 1, "F5"),
               (4.5, 0.5, "D5"), (5, 0.5, "F5"), (5.5, 0.5, "A5"), (6.5, 1.5, "G5"),
               (8, 0.5, "E5"), (8.5, 0.5, "C5"), (9.5, 0.5, "E5"), (10, 1, "G5"), (11.5, 0.5, "F5"),
               (12, 0.5, "E5"), (12.5, 0.5, "D5"), (13, 1.5, "A4"),
               (16.5, 0.5, "Bb4"), (17, 0.5, "D5"), (17.5, 0.5, "F5"), (18, 1, "A5"),
               (20.5, 0.5, "G5"), (21, 0.5, "E5"), (21.5, 0.5, "D5"), (22, 1, "Bb4"),
               (24, 0.5, "A4"), (24.5, 0.5, "C5"), (25, 0.5, "E5"), (25.5, 1.5, "F5"),
               (28.5, 0.5, "E5"), (29, 0.5, "D5"), (29.5, 0.5, "Bb4"), (30, 1.5, "G4")]
    frase_b = [(0, 1, "D5"), (1, 0.5, "F5"), (1.5, 1.5, "A5"), (4, 0.5, "G5"), (4.5, 0.5, "E5"), (5, 1.5, "C5"),
               (8, 0.5, "F5"), (8.5, 0.5, "D5"), (9, 0.5, "Bb4"), (9.5, 1, "D5"), (12, 0.5, "E5"), (12.5, 0.5, "G5"), (13, 2, "D5"),
               (16, 1, "F5"), (17, 0.5, "A5"), (17.5, 1.5, "D6"), (20, 0.5, "C#6"), (20.5, 0.5, "B5"), (21, 1.5, "G5"),
               (24, 0.5, "F5"), (24.5, 0.5, "A5"), (25, 1, "C6"), (28, 0.5, "Bb5"), (28.5, 0.5, "G5"), (29, 2, "E5")]
    total = len(compases) * 4 * q
    p = Pista(total)
    instrumento = {"marimba": lambda f, d: marimba(f, d, 0.32), "vibes": lambda f, d: vibes(f, d, 0.24),
                   "kalimba": lambda f, d: kalimba(f, d, 0.3) + 0 * f, "cuadrada": lambda f, d: cuadrada(f, d * 0.9, 0.16, 0.25),
                   "rhodes": lambda f, d: rhodes(f, d, 0.22)}[lider]
    for c, (raiz, voces) in enumerate(compases):
        t0 = c * 4 * q
        notas = [tp(f) for f in acorde(voces)]
        r = tp(raiz)
        quinta = r * 2 ** (7 / 12)
        # Bajo
        if acomp == "piano_swing":
            sig = tp(compases[(c + 1) % len(compases)][0])
            for k, f in enumerate((r, r * 2 ** (4 / 12), quinta, sig * 2 ** (-1 / 12))):
                p.poner(t0 + k * q, bajo(f, 0.85 * q, 0.5), -0.1)
        elif acomp == "arpegio8":
            for (b, f, d) in ((0, r, 0.9), (1, quinta, 0.9), (2, r * 2, 0.9), (3, quinta, 0.9)):
                p.poner(t0 + b * q, triangular(f, d * q, 0.4))
        elif acomp == "pizzicato":
            for (b, f) in ((0, r), (1, quinta), (2, r), (3, quinta)):
                p.poner(t0 + b * q, pizzicato(f, q, 0.45), -0.1)
        else:
            for (b, f, d) in ((0, r, 1.4), (1.5, r, 0.4), (2, quinta, 1.4), (3.5, quinta, 0.4)):
                p.poner(t0 + tiempo(b) * q, bajo(f, d * q, 0.5), -0.05)
        # Acompañamiento
        if acomp == "guitarra":
            for b in (0, 1, 1.5, 2.5, 3, 3.5) if c % 2 == 0 else (0, 0.5, 1.5, 2.5, 3.5):
                for k, f in enumerate(notas):
                    p.poner(t0 + b * q + k * 0.006, cuerda(f, 0.35 * q, 0.12, 0.15), -0.35)
            if c % 2 == 0:
                for f in notas:
                    p.poner(t0, rhodes(f / 2 if f > 700 else f, 7.5 * q, 0.06), 0.3)
        elif acomp == "rhodes":
            for b in (0, 1.5, 2.5) if c % 2 == 0 else (0.5, 2):
                for f in notas:
                    p.poner(t0 + b * q, rhodes(f, 1.2 * q, 0.07), 0.25)
        elif acomp == "pizzicato":
            for b in (0.5, 1.5, 2.5, 3.5):
                for k, f in enumerate(notas):
                    p.poner(t0 + b * q + k * 0.004, pizzicato(f, q, 0.09), -0.3 + 0.2 * k)
        elif acomp == "arpegio8":
            for k in range(8):
                f = notas[[0, 1, 2, 3, 2, 1, 2, 3][k]]
                p.poner(t0 + k * q / 2, cuadrada(f, 0.4 * q, 0.05, 0.125), -0.3)
        elif acomp == "piano_swing":
            for b in (0, 1 + sw):
                for f in notas:
                    p.poner(t0 + b * q, rhodes(f, 0.6 * q, 0.07), 0.35)
        # Percusión
        if perc == "bossa":
            for b in ((0, 1.5, 3) if c % 2 == 0 else (1, 2.5)):
                p.poner(t0 + b * q, aro(0.25), 0.25)
            for k in range(8):
                p.poner(t0 + k * q / 2 + (0.02 if k % 2 else 0), maraca(0.06 if k % 2 else 0.035), 0.5)
            p.poner(t0, bombo(0.45))
            p.poner(t0 + 2 * q, bombo(0.3))
        elif perc == "escobillas":
            for k in range(4):
                p.poner(t0 + k * q, escobilla(0.08 if k % 2 else 0.05), 0.2)
            p.poner(t0, bombo(0.3))
        elif perc == "palmas":
            p.poner(t0, bombo(0.5))
            p.poner(t0 + 2 * q, bombo(0.4))
            for b in (1, 3):
                p.poner(t0 + b * q, palmas(0.2), 0.15)
            for k in range(8):
                p.poner(t0 + k * q / 2, maraca(0.05 if k % 2 else 0.025), 0.5)
        elif perc == "ruido8":
            p.poner(t0, bombo(0.4))
            p.poner(t0 + 2 * q, bombo(0.3))
            for b in (1, 3):
                p.poner(t0 + b * q, ruido_8bits(0.12, 0.18), 0.1)
            for k in range(8):
                p.poner(t0 + k * q / 2, ruido_8bits(0.03, 0.05), 0.3)
        elif perc == "ride":
            for k in range(4):
                p.poner(t0 + k * q, ride(0.06), -0.4)
                if k % 2 == 1:
                    p.poner(t0 + (k + sw) * q, ride(0.035), -0.4)
                    p.poner(t0 + k * q, escobilla(0.08), 0.2)
    def tocar(b, d, nota):
        p.poner(tiempo(b) * q, instrumento(tp(nota), d * q), 0.1)
        if lider == "kalimba":   # en la saltarina, doblada una octava arriba con campana suave
            p.poner(tiempo(b) * q, campana(tp(nota) * 2, d * q, 0.05), -0.2)
    for frase, desde in ((frase_a, 0), (frase_a, 8), (frase_b, 16)):
        for (b, d, nota) in frase:
            if desde == 8 and b >= 28:   # final distinto en A'
                continue
            tocar(desde * 4 + b, d, nota)
    for (b, d, nota) in [(28, 0.5, "A4"), (28.5, 0.5, "C5"), (29, 0.5, "E5"), (29.5, 2, "F5")]:
        tocar(8 * 4 + b, d, nota)
    return p.terminar(verb)


# ---------- Galerías (Ajustes): jazz de centro comercial, swing 100 ppm, Mi bemol ----------

def galerias():
    bpm = 100
    q = 60 / bpm
    sw = 0.62   # corchea con swing
    compases = [
        ("Eb2", "D4 G4 Bb4 F5"), ("C2", "Eb4 G4 Bb4 D5"), ("F2", "Eb4 Ab4 C5 G5"), ("Bb1", "D4 Ab4 C5 G5"),
        ("G2", "F4 Bb4 D5 A5"), ("C2", "E4 Bb4 D5 G5"), ("F2", "Eb4 Ab4 C5 G5"), ("Bb1", "D4 Ab4 C5 F5"),
        ("Ab2", "G4 C5 Eb5 Bb5"), ("Db2", "F4 B4 Eb5 Ab5"), ("G2", "F4 Bb4 D5 F5"), ("C2", "E4 Bb4 Db5 G5"),
        ("F2", "Eb4 Ab4 C5 G5"), ("Bb1", "D4 Ab4 C5 G5"), ("Eb2", "D4 G4 Bb4 F5"), ("Bb1", "D4 Ab4 C5 F5"),
    ]
    melodia = [  # vibráfono (tiempo absoluto en negras, duración, nota)
        (0.5, 0.5, "Bb4"), (1, 0.5, "C5"), (1.5, 0.5, "D5"), (2, 2, "G5"), (4.5, 0.5, "F5"), (5, 0.5, "Eb5"), (5.5, 2, "C5"),
        (8, 0.5, "Ab4"), (8.5, 0.5, "C5"), (9, 0.5, "Eb5"), (9.5, 1.5, "G5"), (12, 1, "F5"), (13, 0.5, "D5"), (13.5, 2, "Bb4"),
        (16.5, 0.5, "D5"), (17, 0.5, "F5"), (17.5, 0.5, "A5"), (18, 1.5, "G5"), (20, 0.5, "E5"), (20.5, 0.5, "D5"), (21, 2, "Bb4"),
        (24, 1, "C5"), (25, 0.5, "Eb5"), (25.5, 1, "G5"), (27, 0.5, "F5"), (28, 3, "D5"),
        (32.5, 0.5, "Eb5"), (33, 0.5, "G5"), (33.5, 0.5, "Bb5"), (34, 2, "C6"), (36, 0.5, "Bb5"), (36.5, 0.5, "Ab5"), (37, 2, "Eb5"),
        (40, 1, "D5"), (41, 0.5, "F5"), (41.5, 1.5, "Bb5"), (44, 0.5, "Ab5"), (44.5, 0.5, "G5"), (45, 2, "E5"),
        (48, 0.5, "C5"), (48.5, 0.5, "Eb5"), (49, 0.5, "G5"), (49.5, 1.5, "Ab5"), (52, 1, "G5"), (53, 0.5, "F5"), (53.5, 1.5, "D5"),
        (56, 3, "Eb5"), (60, 0.5, "D5"), (60.5, 0.5, "Bb4"), (61, 2, "F5"),
    ]
    total = len(compases) * 4 * q
    p = Pista(total)
    for c, (raiz, voces) in enumerate(compases):
        t0 = c * 4 * q
        r = n(raiz)
        siguiente = n(compases[(c + 1) % len(compases)][0])
        # Contrabajo andando: raíz, tercera/quinta y nota de paso hacia el siguiente acorde
        pasos = [r, r + 4 if c % 3 else r + 3, r + 7, siguiente + (1 if siguiente < r + 7 else -1)]
        for k, s in enumerate(pasos):
            p.poner(t0 + k * q, bajo(hz(s), 0.85 * q, 0.55), -0.1)
        # Piano eléctrico: «charleston» (1 y la «y» del 2)
        for b in (0, 1 + sw):
            for f in acorde(voces):
                p.poner(t0 + b * q, rhodes(f, 0.6 * q, 0.07), 0.35)
        # Ride con swing + escobilla en 2 y 4
        for k in range(4):
            p.poner(t0 + k * q, ride(0.07), -0.4)
            if k % 2 == 1:
                p.poner(t0 + k * q + sw * q, ride(0.04), -0.4)
                p.poner(t0 + k * q, escobilla(0.09), 0.2)
    for (b, d, nota) in melodia:
        frac = b % 1
        t = (b - frac + (sw if frac == 0.5 else 0)) * q
        p.poner(t, vibes(hz(nota), d * q, 0.22), 0.05)
    return p.terminar(0.3)


# ---------- Vitrina (Trofeos): campanitas, 88 ppm, Re mayor ----------

def vitrina():
    bpm = 88
    q = 60 / bpm
    compases = [("D3", "D4 F#4 A4 E5"), ("B2", "D4 F#4 A4 B4"), ("G2", "D4 F#4 B4 E5"), ("A2", "D4 E4 G4 C#5"),
                ("D3", "D4 F#4 A4 E5"), ("F#2", "C#4 F#4 A4 E5"), ("G2", "D4 G4 B4 F#5"), ("A2", "C#4 E4 G4 B4"),
                ("Bb2", "D4 F4 A4 C5"), ("C3", "E4 G4 C5 D5"), ("D3", "D4 F#4 A4 E5"), ("G2", "D4 G4 B4 E5"),
                ("Em", "E4 G4 B4 D5"), ("A2", "C#4 E4 G4 A4"), ("D3", "D4 F#4 A4 D5"), ("A2", "C#4 E4 A4 B4")]
    arpegio = [0, 1, 2, 3, 2, 1, 2, 3]
    melodia = [(0, 1.5, "F#5"), (1.5, 0.5, "A5"), (2, 2, "E5"), (4, 1, "D5"), (5, 1, "F#5"), (6, 2, "B5"),
               (8, 1.5, "A5"), (9.5, 0.5, "G5"), (10, 2, "F#5"), (12, 1, "E5"), (13, 1, "C#5"), (14, 2, "E5"),
               (16, 1.5, "F#5"), (17.5, 0.5, "A5"), (18, 2, "D6"), (20, 1, "C#6"), (21, 1, "A5"), (22, 2, "E5"),
               (24, 1.5, "D5"), (25.5, 0.5, "F#5"), (26, 2, "B5"), (28, 1, "A5"), (29, 1, "G5"), (30, 2, "C#5"),
               (32, 1.5, "F5"), (33.5, 0.5, "A5"), (34, 2, "C6"), (36, 1, "G5"), (37, 1, "E5"), (38, 2, "D5"),
               (40, 2, "F#5"), (42, 2, "A5"), (44, 1, "B5"), (45, 1, "G5"), (46, 2, "E5"),
               (48, 1.5, "G5"), (49.5, 0.5, "F#5"), (50, 2, "E5"), (52, 1, "C#5"), (53, 1, "E5"), (54, 2, "A5"),
               (56, 3, "F#5"), (59, 1, "E5"), (60, 4, "D5")]
    total = len(compases) * 4 * q
    p = Pista(total)
    for c, (raiz, voces) in enumerate(compases):
        t0 = c * 4 * q
        notas = acorde(voces)
        p.poner(t0, pad(notas, 4 * q, 0.18))
        raiz_n = n("E2") if raiz == "Em" else n(raiz)
        p.poner(t0, bajo(hz(raiz_n), 1.8 * q, 0.5))
        p.poner(t0 + 2.5 * q, bajo(hz(raiz_n), 1.2 * q, 0.4))
        for k, i in enumerate(arpegio):
            p.poner(t0 + k * q / 2, kalimba(notas[i] * 2, 0.4, 0.08), -0.4 + 0.1 * (k % 4))
        p.poner(t0, bombo(0.4))
        p.poner(t0 + 1.5 * q, bombo(0.25))
        p.poner(t0 + 2 * q, palmas(0.18), 0.15)
        for k in range(8):
            p.poner(t0 + k * q / 2, maraca(0.05 if k % 2 else 0.03), 0.4)
    for (b, d, nota) in melodia:
        p.poner(b * q, campana(hz(nota), d * q, 0.26), 0.1)
    return p.terminar(0.35)


# ---------- Estudio (Galería): ambiental, 72 ppm, Do lidio ----------

def estudio():
    bpm = 72
    q = 60 / bpm
    compases = [("C3", "C4 E4 G4 B4"), ("D3", "D4 F#4 A4 C5"), ("A2", "C4 E4 G4 B4"), ("F2", "C4 E4 A4 B4")] * 3 \
        + [("E2", "D4 G4 B4 E5"), ("A2", "C4 E4 A4 B4"), ("D3", "C4 F#4 A4 D5"), ("G2", "D4 F#4 A4 B4")]
    total = len(compases) * 4 * q
    p = Pista(total)
    patron = [0, 2, 1, 3, 2, 0, 3, 1]
    for c, (raiz, voces) in enumerate(compases):
        t0 = c * 4 * q
        notas = acorde(voces)
        p.poner(t0, pad(notas, 4 * q, 0.22))
        p.poner(t0, bajo(hz(raiz), 3.6 * q, 0.35))
        for k, i in enumerate(patron):
            if (k + c) % 3 == 2:
                continue   # huecos: que respire
            p.poner(t0 + k * q / 2, kalimba(notas[i] * 2, 0.6, 0.13), [-0.5, 0.5][k % 2])
        if c % 4 == 3:
            p.poner(t0 + 3 * q, campana(notas[3] * 2, q, 0.08), 0.3)
    return p.terminar(0.5)


# ---------- Intro: los puntos de las íes caen y botan ----------
# Mismos tiempos que scripts/intro.gd (BOTES y RETRASO_AMBAR).
BOTES = [0.55, 0.93, 1.19, 1.36, 1.46]
RETRASO_AMBAR = 0.16
FINAL = 1.75


def intro():
    p = Pista(FINAL + 2.6)
    for k, t in enumerate(BOTES):
        fuerza = 1.0 - k * 0.18
        p.poner(t, marimba(hz(n("E5") + [0, 2, 4, 7, 9][k]), 0.3, 0.35 * fuerza), -0.35)
        p.poner(t + RETRASO_AMBAR, marimba(hz(n("B5") + [0, 2, 4, 7, 9][k]), 0.3, 0.3 * fuerza), 0.35)
    # Al asentarse: acorde abierto y brillo de campanas
    for f in acorde("F3 C4 G4 A4 E5"):
        p.poner(FINAL, rhodes(f, 1.6, 0.1))
    for k, nota in enumerate(["C6", "E6", "G6", "C7"]):
        p.poner(FINAL + 0.05 + k * 0.07, campana(hz(nota), 0.5, 0.12), -0.3 + 0.2 * k)
    p.poner(FINAL, bajo(hz("F2"), 1.5, 0.35))
    s = p.terminar(0.3, bucle=False)
    final = np.zeros((int(SR * (FINAL + 2.6)), 2))
    final[:len(s)] = s
    t = np.arange(len(final)) / SR
    final *= np.clip((FINAL + 2.6 - t) / 0.4, 0, 1)[:, None]   # sin bucle: se apaga
    return final


# ---------- Ambientales generativos (Cristal y Calma) ----------
# Se generan capas (fondos de acorde de ~24 s) y notas sueltas; scripts/ambiente.gd las combina al azar,
# así la música no se repite nunca. «cristal»: aire de menú de los 2000, brillante y con eco.
# «calma»: piano suave y cuerdas cálidas.
AMBIENTES = {
    "cristal": {
        "acordes": ["E3 B3 F#4 G#4 D#5", "C#3 G#3 B3 E4 F#4", "A2 E3 B3 C#4 G#4", "B2 F#3 C#4 E4 A4",
                    "F#2 C#3 A3 E4 G#4", "G#2 D#3 B3 F#4 A#4"],
        "notas": ["B4", "C#5", "E5", "F#5", "G#5", "B5", "C#6", "E6", "F#6", "G#6", "B6", "D#6"],
    },
    "calma": {
        "acordes": ["Db3 Ab3 C4 F4 Bb4", "Bb2 F3 Ab3 Db4 Eb4", "Gb2 Db3 F3 Bb3 Eb4", "Ab2 Eb3 Gb3 Bb3 Db4",
                    "F2 C3 Ab3 Eb4 Bb4", "Eb2 Bb2 Db3 Gb3 Ab3"],
        "notas": ["Ab3", "Bb3", "Db4", "Eb4", "F4", "Ab4", "Bb4", "Db5", "Eb5", "F5", "Ab5", "C5"],
    },
}


def capa_cristal(fs, dur=24.0):
    t = np.arange(int(SR * dur)) / SR
    o = np.zeros_like(t)
    for k, f in enumerate(fs):
        lfo = 1 + 0.004 * np.sin(2 * np.pi * (0.07 + 0.03 * k) * t)
        o += (np.sin(2 * np.pi * f * lfo * t) + 0.3 * np.sin(2 * np.pi * 2.0 * f * t + k)) * (0.6 + 0.4 * np.sin(2 * np.pi * (0.05 + 0.02 * k) * t + k))
    viento = ruido(dur, 1800, 5200) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.06 * t)) * 0.15
    o = o / len(fs) + viento
    e = np.minimum(t / 5.0, 1.0) * np.clip((dur - t) / 5.0, 0, 1)
    return 0.5 * o * e


def capa_calma(fs, dur=24.0):
    t = np.arange(int(SR * dur)) / SR
    o = pad([f for f in fs], dur - 1.0, 0.6)[:len(t)]
    o = np.pad(o, (0, max(0, len(t) - len(o))))
    b, a = butter(2, 900 / (SR / 2))
    o = lfilter(b, a, o)
    o += 0.25 * np.sin(2 * np.pi * fs[0] / 2 * t)
    e = np.minimum(t / 5.0, 1.0) * np.clip((dur - t) / 5.0, 0, 1)
    return 0.8 * o * e


def piano_suave(f, vol=0.5):
    t = np.arange(int(SR * 5.0)) / SR
    o = sum(np.sin(2 * np.pi * f * k * (1 + 0.0004 * k * k) * t) * np.exp(-t * (0.5 + 0.9 * k)) / k ** 1.3 for k in range(1, 8))
    b, a = butter(1, 2500 / (SR / 2))
    o = lfilter(b, a, o)
    return vol * o * np.minimum(t / 0.006, 1)


def celesta(f, vol=0.5):
    t = np.arange(int(SR * 5.0)) / SR
    o = np.sin(2 * np.pi * f * t) * np.exp(-t / 1.6) + 0.25 * np.sin(2 * np.pi * f * 4.0 * t) * np.exp(-t / 0.4) \
        + 0.12 * np.sin(2 * np.pi * f * 6.1 * t) * np.exp(-t / 0.15)
    return vol * o * np.minimum(t / 0.002, 1)


def ambientes(destino):
    for nombre, d in AMBIENTES.items():
        for i, ac in enumerate(d["acordes"]):
            fs = acorde(ac)
            mono = capa_cristal(fs) if nombre == "cristal" else capa_calma(fs)
            p = Pista(len(mono) / SR)
            p.poner(0, mono * 0.9, -0.2)
            p.poner(0.013, mono * 0.9, 0.2)
            st = p.terminar(0.45, bucle=False)
            guardar_ogg_en(destino, "amb_%s_capa%d" % (nombre, i), st, 3)
        for i, nota in enumerate(d["notas"]):
            m = celesta(hz(nota), 0.5) if nombre == "cristal" else piano_suave(hz(nota), 0.6)
            p = Pista(5.0)
            p.poner(0, m, [-0.5, 0.5, -0.2, 0.3][i % 4])
            if nombre == "cristal":   # eco
                p.poner(0.375, m * 0.35, [0.5, -0.5, 0.3, -0.2][i % 4])
                p.poner(0.75, m * 0.15, [-0.5, 0.5, -0.2, 0.3][i % 4])
            st = p.terminar(0.5, bucle=False)
            guardar_ogg_en(destino, "amb_%s_nota%d" % (nombre, i), st, 3)


def guardar_ogg_en(destino, nombre, estereo, calidad=4):
    global DEST
    antes, DEST = DEST, destino
    guardar_ogg(nombre, estereo, calidad)
    DEST = antes


if __name__ == "__main__" and len(__import__("sys").argv) > 1 and __import__("sys").argv[1] == "ambientes":
    ambientes(DEST)
    raise SystemExit


if __name__ == "__main__" and len(__import__("sys").argv) > 1 and __import__("sys").argv[1] == "variantes":
    # Variaciones de Plaza para escuchar y elegir: python3 generar_musica.py variantes [carpeta]
    import sys
    destino = sys.argv[2] if len(sys.argv) > 2 else DEST
    for v in VARIANTES_PLAZA:
        if v == "original":
            continue
        DEST, antes = destino, DEST
        guardar_ogg("musica_plaza_" + v, plaza(v))
        DEST = antes
    raise SystemExit


if __name__ == "__main__":
    for nombre, f in (("plaza", plaza), ("galerias", galerias), ("vitrina", vitrina), ("estudio", estudio)):
        guardar_ogg("musica_" + nombre, f())
    guardar_wav(os.path.join(DEST, "intro.wav"), intro())
    print("intro.wav")
