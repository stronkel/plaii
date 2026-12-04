"""Aplana la textura de una pieza generada con IA para que parezca vinilo pintado: pocos colores
planos y sin el ruido ni los manchurrones de la generación (sobre todo en la espalda).
Uso: python3 aplanar_textura.py entrada.png salida.png [colores]"""
import sys
from PIL import Image, ImageFilter

ent, sal = sys.argv[1], sys.argv[2]
n = int(sys.argv[3]) if len(sys.argv) > 3 else 14
im = Image.open(ent).convert("RGB")
# Quita el ruido fino conservando bordes, reduce a una paleta corta y limpia los píxeles sueltos.
im = im.filter(ImageFilter.MedianFilter(5))
q = im.quantize(colors=n, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
q = q.convert("RGB").filter(ImageFilter.ModeFilter(5))
q.save(sal)
