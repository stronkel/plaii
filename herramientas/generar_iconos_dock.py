#!/usr/bin/env python3
"""Genera los iconos del dock de Plaii en estilo "relieve brillante".

Estilo propio (no copia glifos de iiSU ni de Wii U): silueta gruesa y redondeada,
cara superior con degradado vivo, canto inferior extruido en un tono más oscuro,
brillo suave en la mitad de arriba y detalles blancos en relieve.

Solo usa lo que el importador SVG de Godot 4 (ThorVG) entiende bien:
rect, circle, ellipse, path, polygon, linearGradient, radialGradient y clipPath.
Nada de filtros (feGaussianBlur no se importa).

Uso (desde la raíz del repo):  python3 herramientas/generar_iconos_dock.py iconos/dock
"""
import math
import os
import sys

S = 128          # lado del viewBox
EXTR = 9         # profundidad del canto (px a 128)
EXTR_DET = 3     # profundidad de los detalles blancos


# ---------- primitivas ----------
def rect(x, y, w, h, rx=0):
    return ("rect", dict(x=x, y=y, width=w, height=h, rx=rx))


def circ(cx, cy, r):
    return ("circle", dict(cx=cx, cy=cy, r=r))


def poly(pts, round_=0):
    return ("polygon", dict(points=" ".join(f"{x},{y}" for x, y in pts)), round_)


def path(d, round_=0, stroke_only=0):
    """round_: grosor de trazo redondo para suavizar esquinas.
    stroke_only: si >0, es un trazo (asa, arco) de ese grosor sin relleno."""
    return ("path", dict(d=d), round_, stroke_only)


def gear_path(cx, cy, r_out, r_in, teeth, tooth_frac=0.42):
    pts = []
    step = 2 * math.pi / teeth
    half = step * tooth_frac / 2
    for i in range(teeth):
        a = i * step - math.pi / 2
        for ang, r in ((a - step / 2 + half * 0.2, r_in), (a - half * 1.25, r_in),
                       (a - half, r_out), (a + half, r_out),
                       (a + half * 1.25, r_in)):
            pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    return "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + " Z"


def star_pts(cx, cy, r_out, r_in, n=5):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = -math.pi / 2 + i * math.pi / n
        pts.append((round(cx + r * math.cos(a), 2), round(cy + r * math.sin(a), 2)))
    return pts


# ---------- dibujo ----------
def prim_svg(p, fill, dy=0, extra=""):
    kind = p[0]
    attrs = dict(p[1])
    round_ = p[2] if len(p) > 2 else 0
    stroke_only = p[3] if len(p) > 3 else 0
    t = f' transform="translate(0 {dy})"' if dy else ""
    a = " ".join(f'{k}="{v}"' for k, v in attrs.items())
    if stroke_only:
        return (f'<{kind} {a} fill="none" stroke="{fill}" stroke-width="{stroke_only}" '
                f'stroke-linecap="round" stroke-linejoin="round"{t}{extra}/>')
    if round_:
        return (f'<{kind} {a} fill="{fill}" stroke="{fill}" stroke-width="{round_}" '
                f'stroke-linejoin="round"{t}{extra}/>')
    return f'<{kind} {a} fill="{fill}"{t}{extra}/>'


def bbox_y(prims):
    ys = []
    for p in prims:
        k, a = p[0], p[1]
        pad = max((p[2] if len(p) > 2 else 0), (p[3] if len(p) > 3 else 0)) / 2
        if k == "rect":
            ys += [a["y"] - pad, a["y"] + a["height"] + pad]
        elif k == "circle":
            ys += [a["cy"] - a["r"], a["cy"] + a["r"]]
        elif k == "polygon":
            for xy in a["points"].split():
                ys.append(float(xy.split(",")[1]))
            ys = [min(ys) - pad, max(ys) + pad]
        elif k == "path":
            import re
            nums = [float(n) for n in re.findall(r"-?\d+\.?\d*", a["d"])]
            yy = nums[1::2]
            ys += [min(yy) - pad, max(yy) + pad]
    return min(ys), max(ys)


def icon_svg(name, objects):
    defs, body = [], []
    uid = 0
    # sombra en el suelo
    defs.append('<radialGradient id="suelo" cx="0.5" cy="0.5" r="0.5">'
                '<stop offset="0" stop-color="#1a1030" stop-opacity="0.22"/>'
                '<stop offset="1" stop-color="#1a1030" stop-opacity="0"/></radialGradient>')
    body.append(f'<ellipse cx="64" cy="{S - 9}" rx="46" ry="7" fill="url(#suelo)"/>')

    for ob in objects:
        uid += 1
        c = ob["color"]
        prims = ob["prims"]
        y0, y1 = bbox_y(prims)
        gf, gs, gb, cp = f"cara{uid}", f"canto{uid}", f"brillo{uid}", f"silueta{uid}"
        defs.append(f'<linearGradient id="{gf}" x1="0" y1="{y0}" x2="0" y2="{y1}" gradientUnits="userSpaceOnUse">'
                    f'<stop offset="0" stop-color="{c[0]}"/><stop offset="1" stop-color="{c[1]}"/></linearGradient>')
        defs.append(f'<linearGradient id="{gs}" x1="0" y1="{y0}" x2="0" y2="{y1 + EXTR}" gradientUnits="userSpaceOnUse">'
                    f'<stop offset="0" stop-color="{c[2]}"/><stop offset="1" stop-color="{c[3]}"/></linearGradient>')
        mid = y0 + (y1 - y0) * 0.55
        defs.append(f'<linearGradient id="{gb}" x1="0" y1="{y0}" x2="0" y2="{mid}" gradientUnits="userSpaceOnUse">'
                    f'<stop offset="0" stop-color="#ffffff" stop-opacity="0.55"/>'
                    f'<stop offset="1" stop-color="#ffffff" stop-opacity="0"/></linearGradient>')
        defs.append(f'<clipPath id="{cp}">' + "".join(prim_svg(p, "#000") for p in prims) + "</clipPath>")

        # canto extruido (copias desplazadas)
        for dy in range(EXTR, 0, -1):
            for p in prims:
                body.append(prim_svg(p, f"url(#{gs})", dy))
        # cara
        for p in prims:
            body.append(prim_svg(p, f"url(#{gf})"))
        # brillo
        body.append(f'<g clip-path="url(#{cp})"><rect x="0" y="{y0 - 2}" width="{S}" height="{mid - y0 + 2}" fill="url(#{gb})"/></g>')

        # detalles en relieve
        for det in ob.get("details", []):
            fill = det.get("fill", "#ffffff")
            shade = det.get("shade", c[2])
            clip = det.get("clip")
            g_open = f'<g clip-path="url(#{clip})">' if clip else "<g>"
            if clip and clip not in "".join(defs):
                pass
            if det.get("raised", True):
                body.append(g_open + "".join(prim_svg(p, shade, d, ' opacity="0.55"')
                                             for d in range(EXTR_DET, 0, -1) for p in det["prims"]) + "</g>")
            body.append(g_open + "".join(prim_svg(p, fill) for p in det["prims"]) + "</g>")
        for extra_def in ob.get("defs", []):
            defs.append(extra_def)

    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {S} {S}" width="{S}" height="{S}">'
            f'<title>{name}</title><defs>{"".join(defs)}</defs>{"".join(body)}</svg>\n')


# ---------- paleta: (cara arriba, cara abajo, canto arriba, canto abajo) ----------
NARANJA = ("#FFC066", "#FF7F1F", "#E0600E", "#B8460A")
TURQUESA = ("#7FF0F5", "#1BB4DA", "#1290B5", "#0B6C8C")
ROSA = ("#FFA3C6", "#F2477F", "#CF2E63", "#A51F4C")
AMBAR = ("#FFE98A", "#FFB21F", "#E58E00", "#B86C00")
AZUL = ("#8FCBFF", "#3279F2", "#2259CC", "#173FA0")
VIOLETA = ("#C9BBFF", "#7A5CF2", "#5D40CF", "#4429A6")
VERDE = ("#ADF07A", "#3FBF3C", "#2C9A2A", "#1E7420")
VERDE_OSC = ("#8EDC62", "#2FA52E", "#237F22", "#175F17")
ROJO = ("#FF9F8F", "#F0493B", "#C9302A", "#9E201C")


ICONOS = {
    "inicio": [dict(
        color=NARANJA,
        prims=[poly([(64, 18), (106, 54), (22, 54)], round_=14),
               rect(30, 46, 68, 58, rx=12)],
        details=[dict(prims=[rect(53, 70, 22, 34, rx=10)])],
    )],
    "juegos": [dict(
        color=TURQUESA,
        prims=[rect(12, 34, 104, 54, rx=27), circ(33, 74, 20), circ(95, 74, 20)],
        details=[dict(prims=[rect(31, 46, 12, 34, rx=4), rect(20, 57, 34, 12, rx=4)]),
                 dict(prims=[circ(96, 52, 7.5), circ(84, 70, 7.5)]),
                 dict(prims=[rect(56, 52, 16, 7, rx=3.5)], fill="#ffffff", raised=False)],
    )],
    "galeria": [dict(
        color=ROSA,
        prims=[rect(16, 24, 96, 78, rx=20)],
        details=[dict(prims=[rect(28, 36, 72, 54, rx=11)]),
                 dict(prims=[poly([(26, 92), (52, 60), (68, 78), (78, 68), (102, 92)])],
                      fill="#F2477F", raised=False, clip="foto"),
                 dict(prims=[circ(84, 51, 7)], fill="#FFB21F", raised=False)],
        defs=['<clipPath id="foto"><rect x="28" y="36" width="72" height="54" rx="11"/></clipPath>'],
    )],
    "trofeo": [dict(
        color=AMBAR,
        prims=[path("M36 30 H24 C14 30 14 50 34 54", stroke_only=9),
               path("M92 30 H104 C114 30 114 50 94 54", stroke_only=9),
               path("M32 18 H96 V44 C96 68 82 80 64 80 C46 80 32 68 32 44 Z", round_=6),
               rect(57, 74, 14, 16, rx=2),
               rect(38, 88, 52, 16, rx=7)],
        details=[dict(prims=[poly(star_pts(64, 46, 15, 6.5), round_=3)])],
    )],
    "descargas": [dict(
        color=AZUL,
        prims=[rect(18, 76, 92, 30, rx=13)],
        details=[dict(prims=[rect(42, 92, 44, 6, rx=3)], fill="#2259CC", raised=False)],
    ), dict(
        color=AZUL,
        prims=[rect(51, 14, 26, 38, rx=8),
               poly([(34, 50), (94, 50), (64, 82)], round_=10)],
    )],
    "ajustes": [dict(
        color=VIOLETA,
        prims=[path(gear_path(64, 60, 47, 37, 8), round_=6)],
        details=[dict(prims=[circ(64, 60, 16)])],
    )],
    "usuario": [dict(
        color=VERDE_OSC,
        prims=[circ(82, 34, 15), path("M60 96 V80 C60 64 70 56 82 56 C94 56 106 64 106 80 V96 Z", round_=8)],
    ), dict(
        color=VERDE,
        prims=[circ(48, 44, 17), path("M22 106 V90 C22 72 34 64 48 64 C62 64 74 72 74 90 V106 Z", round_=8)],
    )],
    "play": [dict(
        color=ROJO,
        prims=[rect(14, 24, 100, 80, rx=20)],
        details=[dict(prims=[poly([(55, 48), (55, 80), (83, 64)], round_=10)])],
    )],
}

# Los nombres de archivo coinciden con los de iconos/ (ICONOS de app.gd).
ETIQUETAS = {
    "inicio": "Inicio", "juegos": "Biblioteca", "galeria": "Galería",
    "trofeo": "Trofeos", "descargas": "Descargas", "ajustes": "Ajustes",
    "usuario": "Amigos", "play": "Vídeo y apps",
}


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "svg"
    os.makedirs(out, exist_ok=True)
    for name, objs in ICONOS.items():
        with open(os.path.join(out, f"{name}.svg"), "w", encoding="utf-8") as f:
            f.write(icon_svg(ETIQUETAS[name], objs))
    print("ok:", ", ".join(ICONOS))


if __name__ == "__main__":
    main()
