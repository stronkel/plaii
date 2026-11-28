#!/usr/bin/env python3
"""Códigos QR del asistente de primer arranque (para abrir en el móvil dónde sacar cada clave).
Uso: pip install segno; python3 herramientas/generar_qr.py → iconos/qr_*.svg"""
import os, segno
DEST = os.path.join(os.path.dirname(__file__), "..", "iconos")
for nombre, url in (("iidb", "https://accounts.iisu.network"), ("steam", "https://steamcommunity.com/dev/apikey")):
    segno.make(url, error="m").save(os.path.join(DEST, "qr_%s.svg" % nombre), scale=8, border=2, dark="#2b3140", light="#ffffff")
    print(nombre, url)
