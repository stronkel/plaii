"""Limpia la textura del Piip base (generada por IA): piel de vinilo lisa y uniforme.

- Toda la cabeza (triángulos por encima del cuello) se rellena con un único tono de piel,
  tomado de la piel limpia de la propia cabeza (mediana, sin las manchas oscuras).
- El resto de la piel (brazos, piernas, cuello) también pasa a ese tono; la ropa gris se deja.
- Guarda además una máscara de piel (blanco = piel) para cambiar el tono desde Plaii.

Con --matices (base de Hunyuan, 5-12): la piel conserva la textura (degradados, mejillas); solo se
borran las manchas oscuras de la cabeza (los ojos que la IA pinta aunque se le pida cara lisa),
rellenándolas con la piel de alrededor.

Uso: python3 piips/herramientas/limpiar_piel.py piips/fuentes/plaii/piip_base.glb [--matices]
Salida: <misma carpeta>/piip_base_piel.png y piip_base_mascara.png
"""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CUELLO_Y = 0.13  # en coordenadas de la malla (va de y=-1 a y=0,97): por encima, cabeza


def leer_glb(ruta):
    d = Path(ruta).read_bytes()
    largo = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + largo])
    b = d[20 + largo + 8:]

    def acc(i):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        t = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a["componentType"]]
        x = np.frombuffer(b[o:o + a["count"] * n * np.dtype(t).itemsize], dtype=t)
        return x.reshape(-1, n) if n > 1 else x

    p = j["meshes"][0]["primitives"][0]
    img_i = j["textures"][j["materials"][p["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]
    bv = j["bufferViews"][j["images"][img_i]["bufferView"]]
    tex = Image.open(io.BytesIO(b[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]])).convert("RGB")
    return acc(p["attributes"]["POSITION"]), acc(p["attributes"]["TEXCOORD_0"]), acc(p["indices"]).reshape(-1, 3), tex


def main(ruta):
    v, uv, tris, tex = leer_glb(ruta)
    w, h = tex.size
    px = np.asarray(tex).astype(np.float32)

    # Máscara de la cabeza en el espacio de la textura (triángulos enteros por encima del cuello).
    cab = Image.new("L", (w, h), 0)
    dib = ImageDraw.Draw(cab)
    for t in tris[v[tris][:, :, 1].min(axis=1) > CUELLO_Y]:
        dib.polygon([(uv[k, 0] * w, uv[k, 1] * h) for k in t], fill=255)
    cab = cab.filter(ImageFilter.MaxFilter(7))  # cubre costuras entre islas
    m_cab = np.asarray(cab) > 127

    # Piel = color cálido y saturado; la ropa es gris.
    mx = px.max(axis=2)
    mn = px.min(axis=2)
    sat = (mx - mn) / np.maximum(mx, 1)
    calida = px[:, :, 0] > px[:, :, 2] + 25
    m_piel = (sat > 0.22) & calida

    # Tono de piel: mediana de la piel de la cabeza sin manchas oscuras.
    luz = px.mean(axis=2)
    muestra = px[m_cab & m_piel & (luz > np.percentile(luz[m_cab & m_piel], 30))]
    tono = np.median(muestra, axis=0)
    print("tono de piel:", "#%02x%02x%02x" % tuple(int(c) for c in tono), "(", len(muestra), "píxeles )")

    # Máscara final de piel: cabeza entera + piel del cuerpo, con bordes suaves.
    piel = Image.fromarray(((m_piel | m_cab) * 255).astype(np.uint8))
    piel = piel.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1.5))
    a = np.asarray(piel).astype(np.float32)[:, :, None] / 255.0
    if MATICES:
        import cv2
        # Manchas: en la cabeza, bastante más oscuras que la piel de alrededor (no las sombras suaves).
        local = cv2.GaussianBlur(luz, (0, 0), 12)
        manchas = m_cab & ((luz < local * 0.9) | (sat < 0.25))
        manchas = cv2.dilate(manchas.astype(np.uint8) * 255, np.ones((25, 25), np.uint8))
        print("manchas borradas:", int((manchas > 0).sum()), "píxeles")
        limpia = cv2.inpaint(px.clip(0, 255).astype(np.uint8)[:, :, ::-1], manchas, 15, cv2.INPAINT_TELEA)[:, :, ::-1]
        limpia = limpia.astype(np.float32)
    else:
        limpia = px * (1 - a) + tono[None, None, :] * a

    carpeta = Path(ruta).parent
    base = Path(ruta).stem
    Image.fromarray(limpia.clip(0, 255).astype(np.uint8)).save(carpeta / f"{base}_piel.png")
    piel.save(carpeta / f"{base}_mascara.png")
    print("guardado", carpeta / f"{base}_piel.png", "y", carpeta / f"{base}_mascara.png")


MATICES = "--matices" in sys.argv

if __name__ == "__main__":
    main(sys.argv[1])
