# Piips (avatares) — rama `piips`

Fase 1 de los Piips (ver `piips-fase1-plan.md` en el Project). Aún no se usa desde la interfaz de Plaii.

## Qué hay

- `bases.gd` — paquetes de origen y nombres de sus huesos («papeles»: hombro, codo, mano, cabeza…).
- `piip.gd` — `Piip`: monta el cuerpo, material de vinilo, cara y postura. `await piip.construir({...})`.
- `proporciones.gd` — escala por hueso después de la animación (proporciones de juguete sin tocar el modelo).
- `cara_malla.gd` — malla de la cara proyectada de frente sobre la cabeza (cualquier cabeza).
- `cara_dibujo.gd` — dibujo de la cara (ojos, cejas, boca, mejillas, pegatinas) en un SubViewport de 512×512.
- `vinilo.gdshader` / `cara.gdshader` — vinilo mate (rugosidad 0,8, luz de borde) y capa de la cara. Sin decals ni SSAO (Compatibility).
- Posturas: neutra del paquete + IK de dos huesos (`TwoBoneIK3D`) con objetivos medidos en el propio cuerpo, así sirven para cualquier esqueleto.

## Paquetes (CC0)

- `fuentes/kaykit/` — KayKit Character Pack: Adventurers 1.0 (Kay Lousberg), con sus 76 animaciones. Base elegida.
- `fuentes/quaternius/` — maniquí de la Universal Animation Library (Quaternius), solo para la comparación del hito 1; fuera de la exportación.

## Probar

```sh
xvfb-run godot --path . --rendering-driver opengl3 --audio-driver Dummy res://piips/prueba/hito1.tscn
# láminas en user://piips_hito1_*.png
```
