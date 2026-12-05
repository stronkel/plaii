"""Borra de la textura de una cabeza las manchas oscuras (ojos, cejas o boca que la IA pinta aunque se
le pida cara lisa) rellenándolas con la piel de alrededor. La cabeza se pinta del color de piel del
Piip conservando la luz de la textura, así que esas manchas se verían.

Uso: python3 limpiar_cabeza.py entrada.png salida.png
"""
import sys

import cv2
import numpy as np

img = cv2.imread(sys.argv[1])
px = img.astype(np.float32)
luz = px.mean(axis=2)
mx = px.max(axis=2)
mn = px.min(axis=2)
sat = (mx - mn) / np.maximum(mx, 1)
piel = (sat > 0.2) & (px[:, :, 2] > px[:, :, 0] + 20)
local = cv2.GaussianBlur(luz, (0, 0), 12)
manchas = piel & (luz < local * 0.85)
# Solo manchas pequeñas (rasgos), no las sombras grandes ni los bordes del atlas.
n, etiq, est, _ = cv2.connectedComponentsWithStats(manchas.astype(np.uint8), 8)
quitar = np.zeros(manchas.shape, np.uint8)
for i in range(1, n):
    if est[i, cv2.CC_STAT_AREA] < img.shape[0] * img.shape[1] * 0.002:
        quitar[etiq == i] = 255
quitar = cv2.dilate(quitar, np.ones((9, 9), np.uint8))
print("manchas borradas:", int((quitar > 0).sum()), "píxeles")
cv2.imwrite(sys.argv[2], cv2.inpaint(img, quitar, 12, cv2.INPAINT_TELEA))
