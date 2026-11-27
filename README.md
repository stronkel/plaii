# Plaii — prototipo 3

Frontend de emulación con estética de consola. Godot 4.7 (renderer Compatibility).
Probado con Godot 4.7.2 (headless y con render real a 1280×800).

## Secciones (barra inferior)

Se cambia de sección con **LT / RT** (teclado: Z / C). **B** vuelve a Inicio; en Inicio, B dos veces sale.

- **Inicio**: «Seguir jugando» (últimos juegos de este dispositivo, con tiempo jugado) y accesos a cada
  sistema. A en un juego lo lanza; A en un sistema abre su biblioteca en Juegos. Sin configurar, muestra
  cómo empezar.
- **Juegos**: cuadrícula de carátulas del sistema (LB / RB cambia de sistema, Y reescanea, A juega).
- **Ajustes**: carpeta de ROMs y de medios, claves de iiDB y SteamGridDB, región de carátulas y rutas
  de los emuladores. Todo se guarda al momento en `dispositivo.json` de este equipo (nunca en el repo).
  - **A** escribe (en la Steam Deck, Steam + X abre el teclado), **X pega del portapapeles**, **Y borra**.
  - Pegar es la forma cómoda de poner la clave de iiDB: cópiala de accounts.iisu.network y pulsa X.
  - Las rutas copiadas en Windows con «Copiar como ruta de acceso» se limpian solas (comillas y barras).
  - Cada ruta indica si existe (✓) o no se encuentra.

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
| A | Intro | Jugar / abrir / editar |
| B | Esc | Volver a Inicio · en Inicio, dos veces: salir · al escribir: cancelar |
| Cruceta / stick (mantener para repetir) | Flechas | Moverse |
| LT / RT | Z / C | Cambiar de sección |
| LB / RB | Q / E | Cambiar de sistema (Juegos) |
| X | V | Pegar del portapapeles (Ajustes) |
| Y | F5 | Reescanear (Juegos) · borrar (Ajustes) |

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
scripts/barra_secciones.gd      # barra inferior
scripts/fila.gd                 # fila horizontal de tarjetas (Inicio)
scripts/tarjeta.gd              # tarjeta de carátula o de sistema, con animación de selección
scripts/mando.gd                # acciones de mando y teclado
scripts/config.gd               # autoload: carga, lee, escribe y guarda la configuración
scripts/actividad.gd            # registro de partidas y «seguir jugando»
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

## Créditos y condiciones

- Carátulas y datos de [iiDB](https://iidb.iisu.network) y SteamGridDB. Plaii no está afiliado a iiSU.
- Uso personal: iiDB no exige reconocimiento público. Si se publica, hay que enlazar a iiDB en Créditos;
  las imágenes son de sus autores (no las cubre la licencia CC BY-SA de los metadatos).
- No se usan iconos, marcos, sonidos ni marca de la app de iiSU.

## Siguiente

Ficha del juego, favoritos y entradas de streaming (Moonlight / Chiaki-ng) en Inicio.
