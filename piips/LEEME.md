# Piips (avatares) — rama `piips`

Fase 1 de los Piips (ver `piips-fase1-plan.md` en el Project). Aún no se usa desde la interfaz de Plaii:
el editor se abre suelto (abajo) y está listo para meterlo en Mi perfil.

## Qué hay

- `bases.gd` — cuerpos de origen y nombres de sus huesos. La base buena es **plaii** (el Piip de Antonio,
  rigado con el esqueleto de KayKit por `herramientas/rigar_base.gd`).
- `piip.gd` — `Piip`: monta el cuerpo, material de vinilo, cara y postura. `await piip.construir({...})`.
  Prendas por hueco (`poner_prenda`), cabeza intercambiable (`poner_cabeza`), piel (`poner_color_piel`),
  deslizadores (`poner_cuerpo`), cara (`poner_cara`) y posturas (`poner_postura`).
- `catalogo.gd` — `PiipCatalogo`: todas las opciones del editor (piezas, cabezas, ojos, bocas, posturas, pieles).
- `editor/editor_piip.gd` — `PiipEditor`: el editor (pantalla 20). Guarda un `piip.json`;
  `PiipEditor.conf_de(json)` lo convierte en la configuración de `Piip.construir`.
- `proporciones.gd`, `cara_malla.gd`, `cara_dibujo.gd`, `vinilo*.gdshader`, `cara.gdshader`, `estudio.gd`.

## Catálogo de piezas

Las piezas salen de los `.glb` que Antonio genera con IA: cada uno es el Piip base entero (ropa interior
gris, en T) con una sola cosa añadida. `herramientas/catalogo.gd` los monta todos sin ajustes a mano:

1. Encaja el modelo sobre la base (escala y traslación por ICP con el cuerpo; las cabezas, además, por el cráneo).
2. Es pieza lo que se aparta de la piel de la base o no tiene el color de piel / gris de ese modelo
   (en el pelo, además, lo que se parece a la coronilla). Cierre morfológico, fuera islas y láminas.
3. Se guarda como las prendas: pesos y forma «peso» copiados de la base, lo que tapa de la base y su textura
   (`piezas/tex/`, comprimida con pérdida).

Los atuendos se parten en atuendo + calzado. Los sombreros cerrados esconden el cráneo y cortan el pelo por la
línea del ala. Las cabezas sustituyen a la de la base desde bajo la mandíbula y se pintan del color de piel.

```sh
# Montar (los .glb no van en el repo; la carpeta tiene piip_face_/, piip_hair_/, piip_hat_/, piip_accesories_/, piip_clothes_/)
godot --headless --path . -s res://piips/herramientas/catalogo.gd -- /ruta/a/las/carpetas [id ...]
# Miniaturas del editor (necesita pantalla)
xvfb-run godot --path . res://piips/herramientas/miniaturas.tscn [-- id ...]
```

La lista de qué entra está en `herramientas/catalogo.json` (archivo, id, tipo, nombre). Fuera, por ahora:
los trajes y sombreros de personajes de otras marcas (regla de identidad propia) y dos sombreros que no se
separan bien (orejas de gato, casco de hoplita).

## Narices

Mismo sistema (`piip_nose/`, tipo «nariz»), pero la IA deja la cara muy basta, así que no se recortan
triángulos: se mide cuánto sale la cara del modelo sobre la de la base en una rejilla delante de la cara
(`nariz.gd`, `PiipNariz`), se queda el bulto de la nariz (simétrico, algo más pequeño y bajo para que quepa
entre los ojos y la boca del Piip) y se hace una malla limpia con ese relieve. En el Piip se recoloca sobre la
cabeza puesta, a la misma altura sobre su cara, y usa el material del cuerpo (va del color de la piel).
Bajo un casco que tapa la cara no se ve. En el editor va en Cara → Nariz.

## Pegatinas (pantalla 21)

Apartado «Pegatinas» del editor: 14 pegatinas (`PiipCatalogo.PEGATINAS`), hasta 12 en la cara. A pone una
y entra a colocarla: stick izquierdo o flechas la mueven (o arrastrar con el ratón), stick derecho o LB/RB la
giran, stick derecho o LT/RT (rueda) cambian su tamaño, Y la voltea, X la quita, A o B la dejan. La cámara se
pone de frente y de cerca mientras tanto. Se guardan en `piip.json` («pegatinas»: id, x, y, giro, escala,
espejo) y se dibujan en la textura de la cara (`PiipCaraDibujo`). Falta el pincel y la goma (trazos).

## Visor web de revisión

`herramientas/exportar_visor.tscn -- <carpeta> [tipo ...]` hornea el Piip en reposo con cada atuendo (y su
calzado, el cuerpo recortado igual) en un formato pequeño para una página three.js donde revisarlos girándolos.

## Telas

Las piezas llevan relieve de tejido dibujado en el shader (sin texturas): algodón, punto, vaquero, peluche,
cuero, metal o satén, cada una con su brillo (`piips/telas.gd`). El catálogo las pone al montar; para
cambiarlas sin montar de nuevo: `godot --headless --path . -s res://piips/herramientas/telas.gd`
(«tela» en `catalogo.json` fuerza la de una pieza). El tejido solo se ve de cerca y se apaga de lejos.

## Probar

```sh
godot --path . res://piips/editor/editor_piip.tscn                 # el editor, con mando o ratón
xvfb-run godot --path . --rendering-driver opengl3 --audio-driver Dummy res://piips/prueba/editor_capturas.tscn
xvfb-run godot --path . ... res://piips/prueba/catalogo_hoja.tscn -- pelo sombrero accesorio atuendo
xvfb-run godot --path . ... res://piips/prueba/cabezas.tscn
xvfb-run godot --path . ... res://piips/prueba/narices.tscn [-- nariz1,nariz2 cabeza1,cabeza2]
```
