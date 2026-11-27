# Plaii — prototipo 4

Frontend de emulación con estética de consola. Godot 4.7 (renderer Compatibility).
Probado con Godot 4.7.2 (headless y con render real a 1280×800).

## Secciones (barra inferior)

Se cambia de sección con **LT / RT** (teclado: Z / C). **B** vuelve a Inicio; en Inicio, B dos veces sale.

- **Inicio**: «Seguir jugando» (últimos juegos de este dispositivo, con tiempo jugado), «Favoritos» y
  «Sistemas y streaming». A en un juego lo lanza; A en un sistema abre su biblioteca en Juegos; A en
  PC · Moonlight o PS5 · Chiaki-ng abre el streaming. Sin configurar, muestra cómo empezar.
- **Juegos**: cuadrícula de carátulas del sistema. A juega, X marca favorito (pestaña dorada en la
  esquina), Y abre la ficha, LB / RB cambia de sistema, View / Select reescanea.
- **Ficha del juego** (Y en Juegos o Inicio): carátula grande, emulador, tiempo jugado, número de
  partidas y última partida, con botones Jugar y Favorito. B la cierra.
- **Ajustes**: carpeta de ROMs y de medios, claves de iiDB y SteamGridDB, región de carátulas y rutas
  de los emuladores. Todo se guarda al momento en `dispositivo.json` de este equipo (nunca en el repo).
  - **A** escribe (en la Steam Deck, Steam + X abre el teclado), **X pega del portapapeles**, **Y borra**.
  - Pegar es la forma cómoda de poner la clave de iiDB: cópiala de accounts.iisu.network y pulsa X.
  - Las rutas copiadas en Windows con «Copiar como ruta de acceso» se limpian solas (comillas y barras).
  - Cada ruta indica si existe (✓) o no se encuentra.
  - Streaming: ejecutable de Moonlight (equipo e app de Sunshine; vacía = Desktop) y de Chiaki-ng
    (apodo de la consola registrada e IP). Solo aparecen en Inicio los que tienen ejecutable.

## Streaming

`config/streaming.json` define cómo se lanza cada cliente; los datos de cada equipo van en
`dispositivo.json → streaming`:

- Moonlight: `Moonlight stream <equipo> <app>`. Sunshine trae siempre la app «Desktop».
- Chiaki-ng: `chiaki --fullscreen stream <apodo> <ip>`. La consola tiene que estar registrada antes en Chiaki-ng.
- En la Steam Deck (flatpak), ejecutable `/usr/bin/flatpak` con `args_previos` (ver `dispositivo.example.json`).

Las sesiones de streaming no cuentan en el tiempo de juego ni en «Seguir jugando».

## Carátulas

1. `cover.png/jpg/webp` en `/retro/media/<sistema>/<archivo sin extensión>/` (NAS).
2. **iiDB** (base de datos de iiSU): identifica el juego por **hash** — MD5 del archivo o, en los ZIP,
   el CRC32 del juego de dentro, leído sin descomprimir — y por título como apoyo. Los 7z, CHD, RVZ e ISO
   se buscan solo por título.
3. **SteamGridDB** por nombre, si iiDB no lo tiene.

Lo descargado se guarda en la carpeta de medios del NAS (si no se puede escribir, en `user://medios`).
Solo se piden las carátulas visibles. Si ninguna fuente tiene un juego, se apunta para no volver a preguntar
(Ajustes → «Volver a buscar las carátulas que faltan» lo deshace); si falla la red, se reintenta.
**Ritmo de iiDB**: la cuenta normal admite 1 petición por segundo; las consultas salen espaciadas (~1,1 s)
y tras un 429 se espera 3 s y se reintenta. La primera carga va a unas 60 carátulas por minuto.

## Puesta en marcha (PC Windows)

1. Instala Godot 4.7 (versión estándar, no hace falta la .NET).
2. Monta el NAS como unidad de red (p. ej. `R:` → `\\NAS\retro`).
3. Configura desde **Ajustes** al arrancar (lo más cómodo), o a mano: copia
   `config/dispositivo.example.json` como `config/dispositivo.json` y ajusta:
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
| A | Intro | Jugar / abrir / editar / pulsar botón |
| B | Esc | Cerrar ficha · volver a Inicio · en Inicio, dos veces: salir · al escribir: cancelar |
| Cruceta / stick (mantener para repetir) | Flechas | Moverse |
| LT / RT | Z / C | Cambiar de sección |
| LB / RB | Q / E | Cambiar de sistema (Juegos) |
| X | V | Favorito (Juegos, Inicio, ficha) · pegar del portapapeles (Ajustes) |
| Y | I | Ficha del juego (Juegos, Inicio) · borrar (Ajustes) |
| View / Select | F5 | Reescanear (Juegos) |

## Estructura

```
config/sistemas.json            # compartida: sistemas, extensiones y comandos (inspirado en ES-DE, MIT)
config/dispositivo.example.json # por dispositivo: rutas, claves de API y ejecutables (incluye ejemplo de Steam Deck)
escenas/main.tscn               # escena principal (script app.gd)
scripts/app.gd                  # barra de secciones, reparto de la entrada, lanzar juegos y medir partidas
scripts/seccion.gd              # base de las secciones
scripts/seccion_inicio.gd       # Inicio: seguir jugando + sistemas
scripts/seccion_juegos.gd       # Juegos: cuadrícula, navegación, escaneo en segundo plano
scripts/seccion_ajustes.gd      # Ajustes: edición con mando, pegar, guardar en dispositivo.json
scripts/ficha.gd                # ficha del juego (ventana superpuesta)
scripts/favoritos.gd            # favoritos de este dispositivo (user://favoritos.json)
scripts/streaming.gd            # entradas de streaming: Moonlight y Chiaki-ng
config/streaming.json           # compartida: cómo se lanza cada cliente de streaming
scripts/barra_secciones.gd      # barra inferior
scripts/fila.gd                 # fila horizontal de tarjetas (Inicio)
scripts/tarjeta.gd              # tarjeta de carátula o de sistema, con animación de selección
scripts/mando.gd                # acciones de mando y teclado
scripts/config.gd               # autoload: carga, lee, escribe y guarda la configuración
scripts/actividad.gd            # registro de partidas, «seguir jugando» y estadísticas por juego
scripts/biblioteca.gd           # escaneo en hilo y nombres limpios («Golden_Sun (USA) [!]» → «Golden Sun»)
scripts/indice.gd               # caché del índice por sistema (JSON; pasará a SQLite con filtros y favoritos)
scripts/medios.gd               # carátulas: NAS → iiDB (hash) → SteamGridDB (nombre), decodificadas en hilos
scripts/hashes.gd               # MD5 de la ROM o CRC32 de dentro del ZIP (reutilizable para RetroAchievements)
scripts/lanzador.gd             # elige comando, sustituye %ROM% / %CORE% y lanza el proceso
```

`dispositivo.json` se busca en este orden: `user://`, junto al ejecutable exportado, `res://config/`.
Ajustes lo guarda donde lo encontró (o en `user://` si allí no se puede escribir).

Archivos en `user://` (en Windows: `%APPDATA%\Godot\app_userdata\Plaii\`):
`indice_<sistema>.json`, `actividad.json` (tiempo de cada partida), `sin_caratula.json`
(juegos que SteamGridDB no tiene, para no volver a buscarlos) y `medios/` (carátulas si el NAS no es escribible).

## Limitaciones conocidas

- Si iiDB no reconoce el juego y entra SteamGridDB, este toma el primer resultado por nombre: algún juego puede salir con la carátula equivocada.
- iiDB por título (7z, CHD…) no filtra por plataforma: un título genérico podría traer la carátula de otro sistema.
- El hash se calcula al pedir la carátula y no se guarda; cuando lleguen los RetroAchievements habrá que cachearlo.
- Las texturas cargadas no se liberan al salir de pantalla; con bibliotecas de miles de juegos habrá que hacerlo.
- Las descargas se han probado contra un servidor que imita iiDB y SteamGridDB (hash, solo título, respaldo,
  no encontrado, red caída y límite 429). Contra iiDB real solo se ha comprobado la clave y una búsqueda.
- Escribir con el mando no tiene teclado propio: en el PC se usa el teclado y en la Steam Deck el de Steam
  (Steam + X). Para claves y rutas largas, lo práctico es copiar y pegar con X.
- Al cambiar un ajuste se vuelve a escanear el sistema abierto en Juegos.
- Favoritos y actividad son de cada dispositivo; compartirlos entre equipos llega con los perfiles (fase 2).
- La ficha muestra la carátula a la resolución de la cuadrícula (200×300, ampliada): se ve algo blanda.
- La línea de comandos de Moonlight y Chiaki-ng se ha probado con un ejecutable simulado, no con los reales.

## Créditos y condiciones

- Carátulas y datos de [iiDB](https://iidb.iisu.network) y SteamGridDB. Plaii no está afiliado a iiSU.
- Uso personal: iiDB no exige reconocimiento público. Si se publica, hay que enlazar a iiDB en Créditos;
  las imágenes son de sus autores (no las cubre la licencia CC BY-SA de los metadatos).
- No se usan iconos, marcos, sonidos ni marca de la app de iiSU.

## Siguiente

Lo que queda del MVP: filtros en Juegos (favoritos, no jugados, género), probarlo todo en el PC con el NAS
real y después en la Steam Deck (puerta de la fase 1: uso diario en ambos).
