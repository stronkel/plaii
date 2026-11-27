# Plaii — prototipo 2.2

Frontend de emulación con estética de consola. Este prototipo muestra la biblioteca de cada sistema
como una cuadrícula de carátulas navegable con mando y lanza el juego elegido con su emulador.
Godot 4.7 (renderer Compatibility). Probado con Godot 4.7.2 (headless y con render real a 1280×800).

## Novedades respecto al prototipo 1

- **Cuadrícula de carátulas** centrada; el número de columnas se adapta al ancho (6 en la Deck).
- **Navegación con repetición**: mantener la cruceta, el stick o las flechas recorre la cuadrícula.
  La tarjeta seleccionada crece y se enmarca; el desplazamiento es animado.
- **Carátulas**, por este orden:
  1. `cover.png/jpg/webp` en `/retro/media/<sistema>/<archivo sin extensión>/` (NAS).
  2. **iiDB** (base de datos de iiSU): identifica el juego por **hash** — MD5 del archivo o, en los ZIP,
     el CRC32 del juego de dentro, leído sin descomprimir — y por título como apoyo. Los 7z, CHD, RVZ e ISO
     se buscan solo por título.
  3. **SteamGridDB** por nombre, si iiDB no lo tiene.

  Lo descargado se guarda en la carpeta de medios del NAS, así se descarga una vez para todos los dispositivos
  (si no se puede escribir en el NAS, va a `user://medios`). Solo se piden las carátulas de las filas visibles.
  Si ninguna fuente tiene un juego, se apunta para no volver a preguntar; si falla la red, se reintenta en el siguiente arranque.
- **Ritmo de iiDB**: la cuenta normal admite 1 petición por segundo, así que las consultas a iiDB salen espaciadas
  (~1,1 s) aunque haya varias descargas en curso. Si iiDB responde 429 (demasiadas peticiones), espera 3 s y reintenta.
  Con una biblioteca grande, la primera carga de carátulas tarda (unos 60 juegos por minuto); después salen del NAS al instante.
- **Índice en caché**: al abrir un sistema se muestra al instante la última lista guardada y el NAS
  se reescanea en segundo plano. Si el NAS no responde, se sigue viendo la copia guardada.

## Puesta en marcha (PC Windows)

1. Instala Godot 4.7 (versión estándar, no hace falta la .NET).
2. Monta el NAS como unidad de red (p. ej. `R:` → `\\NAS\retro`).
3. Copia `config/dispositivo.example.json` como `config/dispositivo.json` y ajusta:
   - `rutas.roms` y `rutas.media`.
   - `claves.iidb`: tu clave de iiDB (accounts.iisu.network → perfil). Es la fuente principal.
   - `claves.steamgriddb` (opcional, respaldo): steamgriddb.com → Preferences → API.
   - `region_preferida` (opcional): p. ej. `Europe` o `USA`, para elegir la carátula de esa región.
   - Los ejecutables de `mgba` y/o `retroarch` (+ `dir_cores`), y `preferido` si quieres.
4. Abre el proyecto en Godot y pulsa F5.

Para probar sin ROMs comerciales, usa homebrew de GBA libre (gbadev, itch.io).
Si una carátula descargada no es la correcta, sustituye el archivo `cover.*` en la carpeta de medios.

## Controles

| Mando | Teclado | Acción |
| --- | --- | --- |
| A | Intro | Jugar |
| Cruceta / stick (mantener para repetir) | Flechas | Moverse |
| Y | F5 | Reescanear |
| LB / RB | Q / E | Cambiar de sistema |
| B (dos veces) | Esc (dos veces) | Salir |

## Estructura

```
config/sistemas.json            # compartida: sistemas, extensiones y comandos (inspirado en ES-DE, MIT)
config/dispositivo.example.json # por dispositivo: rutas, clave de API y ejecutables (incluye ejemplo de Steam Deck)
scripts/config.gd               # autoload: carga ambas configuraciones
scripts/biblioteca.gd           # escaneo en hilo y nombres limpios («Golden_Sun (USA) [!]» → «Golden Sun»)
scripts/indice.gd               # caché del índice por sistema (JSON; pasará a SQLite con filtros y favoritos)
scripts/medios.gd               # carátulas: NAS → iiDB (hash) → SteamGridDB (nombre), decodificadas en hilos
scripts/hashes.gd               # MD5 de la ROM o CRC32 de dentro del ZIP (reutilizable para RetroAchievements)
scripts/tarjeta.gd              # tarjeta de carátula con animación de selección
scripts/lanzador.gd             # elige comando, sustituye %ROM% / %CORE% y lanza el proceso
scripts/main.gd                 # pantalla de sistema: cuadrícula, navegación, lanzar y medir partida
```

Archivos en `user://` (en Windows: `%APPDATA%\Godot\app_userdata\Plaii\`):
`indice_<sistema>.json`, `actividad.json` (tiempo de cada partida), `sin_caratula.json`
(juegos que SteamGridDB no tiene, para no volver a buscarlos) y `medios/` (carátulas si el NAS no es escribible).

## Limitaciones conocidas

- Si iiDB no reconoce el juego y entra SteamGridDB, este toma el primer resultado por nombre: algún juego puede salir con la carátula equivocada.
- iiDB por título (7z, CHD…) no filtra por plataforma: un título genérico podría traer la carátula de otro sistema.
- El hash se calcula al pedir la carátula y no se guarda; cuando lleguen los RetroAchievements habrá que cachearlo.
- Las texturas cargadas no se liberan al salir de pantalla; con bibliotecas de miles de juegos habrá que hacerlo.
- Las descargas se han probado contra un servidor que imita iiDB y SteamGridDB (hash MD5, CRC32 de ZIP, solo título,
  respaldo, no encontrado y red caída), no contra los servicios reales: falta probarlo con tus claves.

## Créditos y condiciones

- Carátulas y datos de [iiDB](https://iidb.iisu.network) y SteamGridDB. Plaii no está afiliado a iiSU.
- Uso personal: iiDB no exige reconocimiento público. Si se publica, hay que enlazar a iiDB en Créditos;
  las imágenes son de sus autores (no las cubre la licencia CC BY-SA de los metadatos).
- No se usan iconos, marcos, sonidos ni marca de la app de iiSU.

## Siguiente: prototipo 3

Barra de secciones inferior con Inicio / Juegos / Ajustes.
