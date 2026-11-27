# plaii_libretro

Extensión GDExtension de Plaii: carga un núcleo libretro (p. ej. `mgba_libretro`) y lo expone como la
clase `NucleoLibretro` (imagen en `ImageTexture`, sonido en frames estéreo, botones como máscara).
Prueba de concepto, sin aceleración por GPU: sirve para núcleos 2D por software (GBA, GB, SNES…).

El código fuente (C++ con godot-cpp) está en `fuente/`. Compilar:

```sh
git clone --depth 1 https://github.com/godotengine/godot-cpp ../godot-cpp   # junto a fuente/
cd fuente
scons platform=linux target=template_debug api_version=4.7
scons platform=windows use_mingw=yes target=template_debug api_version=4.7
cp bin/* ../bin/
```

Los núcleos no van aquí: Plaii los busca en `nucleos/` junto al ejecutable, en `user://nucleos/` o
en la carpeta de `integrado.dir_nucleos` de `dispositivo.json`.
