"""Pasa los mandos dibujados de mandos_clasicos.html (de Antonio) a imágenes para Plaii:
mandos/<consola>.png (1400×880, sin halos) y mandos/mandos.json (botones, cajas de cada botón en el
dibujo de 700×440 y color de su halo). Uso: python3 render.py  (necesita playwright y Chrome)."""
import json, os, pathlib
from playwright.sync_api import sync_playwright
ESC = 2  # 1400×880
AQUI = pathlib.Path(__file__).resolve().parent
SALIDA = AQUI.parent.parent / "mandos"
# Página mínima con las definiciones del archivo (SHARED_DEFS, ayudantes y CONSOLES), sin su interfaz.
html = (AQUI / "mandos_clasicos.html").read_text(encoding="utf-8")
ini = html.index("<script>\n", html.index("</head>")) + len("<script>\n")
fin = html.index("    ];", html.index("const CONSOLES")) + len("    ];")
pagina = AQUI / "pagina.html"
pagina.write_text("<!doctype html><html><head><meta charset='utf-8'><style>body{margin:0;background:transparent;"
    "font-family:'Open Sans',sans-serif}</style></head><body><div id='z'></div><script>\n" + html[ini:fin] +
    "\nwindow.CONSOLAS = CONSOLES; window.DEFS = SHARED_DEFS;\n</script></body></html>", encoding="utf-8")
with sync_playwright() as p:
    b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
    pg = b.new_page(viewport={"width": 700*ESC, "height": 440*ESC}, device_scale_factor=1)
    pg.goto(pagina.as_uri())
    ids = pg.evaluate("window.CONSOLAS.map(c => c.id)")
    datos = {}
    for cid in ids:
        info = pg.evaluate("""(cid) => {
            const c = window.CONSOLAS.find(x => x.id === cid);
            const z = document.getElementById('z');
            z.innerHTML = `<svg id="s" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 700 440" width="${700*%d}" height="${440*%d}">${window.DEFS}${c.svg()}</svg>`;
            const s = document.getElementById('s');
            s.querySelectorAll('.brillo').forEach(e => e.style.display = 'none');
            const cajas = {}, halos = {};
            s.querySelectorAll('[data-ctrl]').forEach(g => {
                const id = g.getAttribute('data-ctrl');
                const h = g.querySelector('.brillo');
                if (h) halos[id] = h.getAttribute('fill') && h.getAttribute('fill') !== 'none' ? h.getAttribute('fill') : (h.getAttribute('stroke') || '#9c9aff');
                let x0=1e9,y0=1e9,x1=-1e9,y1=-1e9;
                g.querySelectorAll('*').forEach(e => {
                    if (e.classList.contains('brillo') || !e.getBBox || e.tagName === 'text') return;
                    let bb; try { bb = e.getBBox(); } catch(err) { return; }
                    if (!bb.width && !bb.height) return;
                    // con transform: usar la caja en coordenadas del svg
                    const m = e.getCTM(), r = s.getCTM().inverse().multiply(m);
                    const pts = [[bb.x,bb.y],[bb.x+bb.width,bb.y],[bb.x,bb.y+bb.height],[bb.x+bb.width,bb.y+bb.height]].map(([x,y]) => { const pt = s.createSVGPoint(); pt.x=x; pt.y=y; return pt.matrixTransform(r); });
                    pts.forEach(pt => { x0=Math.min(x0,pt.x); y0=Math.min(y0,pt.y); x1=Math.max(x1,pt.x); y1=Math.max(y1,pt.y); });
                });
                if (x1 > x0) cajas[id] = [x0, y0, x1-x0, y1-y0].map(v => Math.round(v*10)/10);
            });
            return { nombre: c.name, anio: c.year, categoria: c.categoryLabel, botones: c.buttons, cajas, halos };
        }""" % (ESC, ESC), cid)
        pg.locator("#s").screenshot(path=str(SALIDA / f"{cid}.png"), omit_background=True)
        datos[cid] = info
        print(cid, len(info["cajas"]), "cajas")
    json.dump(datos, open(SALIDA / "mandos.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    b.close()
os.remove(pagina)
