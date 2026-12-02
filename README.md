# Plaii — interfaz clara

Frontend de emulación con estética de consola. Godot 4.7 (renderer Compatibility).
Probado con Godot 4.7.2 (headless y con render real a 1280×800).

## Aspecto

Tema claro de consola: fondo con trama de puntos, tarjetas blancas redondeadas con sombra, halo de color
al seleccionar e iconos propios (`iconos/*.svg`, dibujados para Plaii; nada de Nintendo, Sony ni iiSU).
Arriba: avatar, píldora con el título del elemento seleccionado y reloj. Abajo: pistas de botones a los
lados y el dock de secciones en el centro. Los avisos aparecen como una píldora bajo el título.
El estilo sale de `scripts/tema.gd`, para poder ofrecer temas en la fase 2.

## Secciones (dock inferior)

Seis secciones, como en las consolas: **Inicio · Biblioteca · Galería · Trofeos · Descargas ·
Ajustes**. Se cambia con **LB / RB** (teclado: Q / E). Tres más se abren desde dentro y el dock marca
a su «madre»: **Vídeo y apps** (tarjeta en Inicio), **Amigos** (Start en Trofeos) y **Mandos y
jugadores** (primera fila de Ajustes). **B** vuelve atrás (desde esas tres, a su madre); en Inicio,
dos veces sale. **LT / RT** cambian de página en Inicio, de consola en la Biblioteca y de pestaña en
Descargas.

- **Inicio**, primera página automática: «Seguir jugando» en grande (último juego, con su fondo), al
  lado recientes o favoritos (4 en 16:9; más en pantallas anchas) y, abajo, tarjetas anchas que
  cambian solas: disco, USB, «Jugar a continuación», último logro, Vídeo y apps, la Plaza, streaming.
  Cruceta por el mosaico (▲ arriba del todo: tu perfil), A abre, X apunta/quita de «Jugar a
  continuación», Y busca en toda la biblioteca, Start opciones del juego.
- **Tus páginas de Inicio** (LT/RT, o ◀ ▶ al llegar al borde, o las flechas laterales con el ratón): rejilla de 6 × 3 con tarjetas de 1×1, 2×1, 1×2, 2×2, 3×1, 3×2,
  1×3 o 2×3: juegos, consolas, apps de vídeo y «Vídeo y apps». Se anclan con Start → «Anclar a Inicio»
  (en un juego, en el menú de una consola) o Y en una app de Vídeo y apps. **View** edita la página:
  A coge y suelta, la cruceta mueve, Y cambia el tamaño, X quita, LT/RT con una cogida la lleva a la
  página de al lado y **Start encuadra su arte**: eliges la imagen (banner, fondo, caja, icono o tus
  capturas) y la parte que se ve, con el marco de la forma exacta de la tarjeta; se guarda en la
  carpeta del juego (NAS). View en la página automática crea tu primera página. Se guardan en el
  perfil (viajan con su nube). En pantallas anchas las tarjetas se estiran a lo ancho.
- **Disco y USB siempre a la vista** en la primera página de Inicio, al lado de los juegos: si no hay
  nada, en transparente («Sin disco», «Sin USB»). Con un juego de PlayStation o PS2 metido, Plaii lee su
  número de serie y saca su nombre y su caja de la base de libretro (sin claves). El USB incluye pen
  drives y discos duros externos (en Windows, los discos por USB que se ven como fijos).
- **Arte sin deformar**: cualquier imagen que no tenga la forma de su hueco (una caja alta en una
  tarjeta ancha…) se pone entera sobre su propia copia desenfocada, en lugar de recortarla o estirarla.
- **Descargas** (Centro de descargas): emuladores (núcleos de libretro, BIOS), paquetes de consola
  (el incluido, importar un .zip o carpeta, o de un repositorio con autor y licencia), sonidos y música
  de los menús, y actualizaciones de Plaii. Abajo, lo que se está descargando. Todo lo de fondo
  (descargas, lector de discos, USB, vigilancia de carpetas) se para mientras juegas.
- **La Plaza**: dibujos e ilustraciones de los perfiles de la biblioteca (en `<biblioteca>/plaza/`, así
  los ven todos los equipos de casa). X abre el **estudio de dibujo**, Y sube una imagen tuya, Start la
  pone de foto de perfil.
- **Estudio de dibujo** (mando, ratón, táctil o tableta con presión): pincel, lápiz, acuarela, aerógrafo,
  ceras, plumilla, goma, bote de relleno (mira todas las capas), cuentagotas, línea, rectángulo y
  elipse (contorno o relleno), selección (copiar, cortar, pegar, mover, voltear), hasta 8 capas (ocultar,
  opacidad, subir, bajar, combinar), color por paleta o tono/intensidad/luz, deshacer y rehacer, zoom.
  Mando: stick mueve el pincel, A pinta, X deshacer, View rehacer, LB/RB grosor, LT/RT zoom, stick
  derecho desplaza, Y herramientas, Start publica. Al salir sin publicar se guarda un borrador. En
  portátiles de doble pantalla, las herramientas van en la otra pantalla.
- **Juegos** (biblioteca): primero el **selector de consolas** (carrusel con el arte de cada consola,
  iiDB o el tuyo; ▲ filtra todas/sobremesa/portátiles/PC; A entra; Start cambia su icono y su marco
  entre las alternativas de iiDB, vuelve al dibujo de Plaii o abre la carpeta para poner los tuyos). Dentro del catálogo, arriba va la
  **tira de consolas** con sus iconos (▲ hasta ella y ◀▶, o **LT / RT** sin moverte; un solo paso por
  pulsación) y **B** vuelve al selector. Vistas (View / Select): **Juego**, carrusel o cuadrícula.
  A juega, X favorito, Y ficha, Start opciones.
- **Vista Juego** (la de por defecto, al estilo de las consolas actuales): el juego elegido a toda
  pantalla con su imagen (el banner de iiDB si lo hay; si no, el héroe, una captura o la caja), que
  llega hasta los bordes y se difumina por arriba, la fila de juegos arriba (◀▶), **Jugar** y **Seguir donde lo dejé**, y debajo
  sus tarjetas: **Trofeos** (progreso y últimas insignias), **Capturas**, **Partidas** y **Datos**.
  A en una tarjeta la abre con pestañas (LB/RB): Trofeos con filtro (X) y la lista de la web,
  Capturas (A las ve), Partidas (A sigue desde esa ranura) y Comunidad (llegará con la nueva Plaza).
- **USB y discos externos**: al conectar uno sale en Inicio con cuántos juegos tiene. A abre su
  explorador: carpetas y archivos con la consola de cada juego reconocido. A en un juego lo **juega
  desde el USB** sin copiarlo; X marca archivos o carpetas, Y los copia (o mueve) a la biblioteca, cada
  uno a su consola, y Start copia todo el USB. No cuenta la microSD de la Deck ni la unidad de la
  biblioteca. Para probar sin USB: `"usb_simulado": {"ruta": "...", "etiqueta": "..."}` en `dispositivo.json`.
- **Ficha del juego** (Y, en cualquier vista, también en cuadrícula): caja, emulador, tiempo jugado,
  partidas, últimas capturas y logros (cuántos y los últimos); Jugar y Favorito.
- **Galería**: capturas de los juegos integrados (clic en el stick derecho o F12 mientras juegas, o
  «Hacer captura» en el menú de pausa), de la más reciente a la más antigua. A las ve a pantalla
  completa (◀▶ pasa, Y dos veces borra). Se guardan en `<biblioteca>/capturas/<sistema>/<juego>/`.
- **Trofeos**: logros de RetroAchievements y Steam (ver «Trofeos»). A en un juego entra en su lista de
  logros (conseguidos primero, con fecha); A en un logro abre su detalle (descripción, puntos, fecha,
  progreso y rareza). X juega.
- **Ajustes**: carpeta de ROMs y de medios, claves de iiDB y SteamGridDB, región, emuladores y streaming.
  Columna de apartados a la izquierda (▲▼ elige, A o ▶ entra, B vuelve) y, a la derecha, tarjetas
  por grupo con filas «nombre · valor»: interruptor en las de sí/no, ◀ opción ▶ en las de varias,
  «›» en las acciones. Abajo, la explicación de la fila elegida.
  Todo se guarda al momento en `dispositivo.json` de este equipo (nunca en el repo).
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

## Emulación integrada (experimental)

**Game Boy, Game Boy Color, Game Boy Advance, NES, Super Nintendo, Master System, Game Gear, Mega
Drive, PC Engine y PlayStation** se juegan *dentro* de Plaii con núcleos libretro (mGBA, FCEUmm,
Snes9x, Genesis Plus GX, Beetle PCE Fast y PCSX ReARMed), sin abrir otro programa: imagen
escalada sin suavizado y con la proporción de cada consola (4:3 en SNES y Mega Drive), sonido, mando o
teclado, y la partida (SRAM) se guarda en `<biblioteca>/saves/<sistema>/` (cada 30 s y al salir).
**Guía**, **Select + Start** o **Esc** abren el **menú de pausa**, una cinta horizontal abajo
(◀▶ elige, A o ▲ abre): continuar, estados (4 ranuras con miniatura y fecha, más uno automático al
salir), **trofeos** del juego sin salir (filtro con LB/RB), capturas, imagen, mandos, emulador,
y un último botón **Salir** que despliega salir del juego, reiniciar el juego, modo reposo, apagar o
reiniciar el equipo y cerrar Plaii (lo que no se deshace pide confirmar). Al conseguir un trofeo se hace una **captura automática** con el
aviso dentro (Ajustes → Interfaz para quitarla). Las capturas se guardan con el nombre catalogado
del juego, no el de la ROM. La
ficha del juego ofrece «Seguir donde lo dejé» (carga el estado automático). Los estados van en
`<biblioteca>/saves/<sistema>/estados/<juego>/`. El ritmo lo marca el sonido; sin tarjeta de sonido,
el reloj. Los `.zip` se descomprimen al vuelo. Se puede desactivar en Ajustes → «Emulación integrada»;
sin extensión o sin núcleo, Plaii usa el emulador externo configurado.

**Mandos.** Plaii reconoce el tipo de mando (Xbox, PlayStation, Nintendo, Steam Deck o genérico) y
rotula las pistas como tu mando (A, ✕, B…). En Ajustes → «Mandos: botones de cada consola» hay un
esquema dibujado del mando de cada consola (Game Boy / Color, GBA, NES, Super Nintendo, Mega Drive) con
el botón de tu mando asignado a cada uno: LB / RB cambia de consola, ▲▼◀▶ elige botón, **A y luego el
botón de tu mando** lo reasigna (se intercambian, ninguno queda sin uso), Y restaura. Hay un perfil por
consola **y por tipo de mando**. Sin perfil propio se usa «Botones por defecto»: por letra (A = A) o por
posición (como RetroArch); en mandos Nintendo, «por letra» respeta su A a la derecha. Teclado: flechas,
Z = B, X = A, A = Y, S = X, Q / W = L / R, Intro = Start, Retroceso = Select.

Piezas: `addons/plaii_libretro` (GDExtension propia en C++, con su código en `fuente/`) y el núcleo
`nucleos/mgba_libretro.(dll|so)` junto al ejecutable (MPL-2.0, ver `LEEME-nucleos.txt`). Plaii no
incluye BIOS ni juegos: las BIOS van en `<biblioteca>/bios/<sistema>/`.

**Durante el juego:** stick derecho **→ avance rápido** (×4) y **← rebobinar** (hasta ~15 s; en
teclado, Tab y R). En el menú de pausa:
- **Imagen y formato** (◀▶): filtro (Nítido, Píxel suave, Suave, TV, CRT curvo, Portátil), formato
  (Original, 4:3, 16:9, Píxel exacto, Estirar) y escala entera. También en Ajustes.
- **Opciones del emulador** (◀▶): todas las que ofrece cada núcleo (región, resolución interna, BIOS,
  velocidad…), guardadas para ese núcleo en este dispositivo (`nucleos.<núcleo>` en dispositivo.json).
- **Cambiar disco** en juegos de varios discos (`.m3u`); avisa también a RetroAchievements.
En Ajustes, además: rebobinar (sí/no; el búfer usa como mucho 64 MB). En hardcore no se puede rebobinar.

**PlayStation:** carpeta `roms/psx`, en `.cue` (con sus `.bin`), `.chd`, `.pbp`, `.iso` o `.m3u` para
varios discos. Funciona sin BIOS (PCSX ReARMed trae una sustituta), pero con la BIOS original
(`scph1001.bin`, `scph5501.bin`…) en `<biblioteca>/bios/ps1/` va mejor. Los gatillos son L2/R2.
Logros en PS1 con `.cue`/`.bin`, `.iso` y `.chd` (Plaii lee los CHD con libchdr). Los juegos de varios
discos van en un `.m3u` (una línea por disco); sus `.cue`, `.bin` y `.chd` no salen sueltos en la lista.

## PS2, GameCube, Wii y PSP (emuladores oficiales)

Se juegan con sus emuladores oficiales, que Plaii abre a pantalla completa; al cerrarlos se vuelve a
Plaii. Plaii los busca solo donde se instalan normalmente (`config/emuladores.json`): en Windows,
Archivos de programa; en la Steam Deck, los flatpak de Discover (o los AppImage de EmuDeck). Si están en
otro sitio, se indica en Ajustes. Las BIOS de PS2 que pongas en `<biblioteca>/bios/ps2/` se copian a la
carpeta de PCSX2. Los logros de RetroAchievements de estos sistemas se activan en cada emulador.

| Sistema | Carpeta | Emulador | Formatos |
|---|---|---|---|
| PlayStation 2 | `roms/ps2` | PCSX2 (`-fullscreen -nogui -batch`) | iso, chd, cso, gz, cue |
| GameCube | `roms/gc` | Dolphin (`-b -e`, pantalla completa) | iso, gcm, rvz, ciso, gcz |
| Wii | `roms/wii` | Dolphin | iso, rvz, wbfs, wia, wad |
| PSP | `roms/psp` | PPSSPP (`--fullscreen --escape-exit`) | iso, cso, chd, pbp |

Más adelante (fase 2) irán integrados dentro de Plaii, con gráficos 3D.

## Trofeos (RetroAchievements)

Logros de [RetroAchievements](https://retroachievements.org) en los juegos integrados (GB, GBC, GBA,
NES, SNES y Mega Drive), con la biblioteca oficial **rcheevos** (MIT) dentro de la extensión.

- **Conectar:** sección Trofeos → A, o Ajustes → «RetroAchievements: conectar cuenta». La contraseña solo
  se usa para pedir la clave de sesión; Plaii guarda esa clave (`claves.ra_token`), no la contraseña.
- **Al jugar:** el juego se reconoce por su hash; aviso «N de M logros»; al conseguir uno sale una
  ventana con su insignia, título y puntos, y suena. Si no hay red, los desbloqueos se reintentan.
- **Trofeos:** tu cuenta y puntos, los juegos con logros que has jugado en Plaii (con su progreso) y
  sus logros (conseguidos y pendientes, con progreso cuando el logro lo mide). A juega al elegido.
- **Hardcore** (Ajustes, desactivado por defecto): sin cargar estados, como pide RetroAchievements. En
  modo normal, al cargar un estado se restaura también el progreso de los logros (`.rap` junto al estado).

## Filtros y datos del juego

En Juegos, **Start** (tecla F) recorre los filtros: Todos → Favoritos → Jugados → Sin jugar. El filtro
se recuerda y una etiqueta arriba a la derecha dice cuántos juegos muestra. Con las imágenes, iiDB da
también año, desarrolladora y distribuidora: se guardan en `media/<sistema>/<juego>/info.json` y salen
en el panel y en la ficha. (iiDB no da género; el filtro por género queda para más adelante.)

## Perfiles de usuario

Varias personas en la misma consola. Cada perfil tiene nombre y color (el círculo de arriba a la
izquierda; pulsarlo, o Ajustes → «Perfiles», abre «¿Quién juega?»), y sus propios **favoritos,
actividad, cuenta de RetroAchievements, botones del mando, partidas, estados y capturas**. Al arrancar,
si hay más de un perfil, Plaii pregunta quién juega.

- Se guardan en `<biblioteca>/perfiles/` (así el PC y la Deck comparten perfiles si la biblioteca está
  en el NAS) o, sin biblioteca, en el equipo. Al crear la biblioteca, los perfiles pasan a ella.
- El primer perfil se queda con lo que ya había (favoritos, actividad, logros, cuenta, botones) y con
  las carpetas de partidas y capturas de siempre; los demás usan `saves/<perfil>/` y `capturas/<perfil>/`.
- En «¿Quién juega?»: A elige, «+» crea uno (nombre con el teclado; ◀▶ color), X edita, Y dos veces
  quita un perfil (sus partidas no se borran). El primer perfil no se puede quitar.

- **Foto de perfil desde tus juegos**: Mi perfil → «Imagen de un juego»: solo salen las imágenes de los
  juegos de tu biblioteca, con LB/RB por consola e Y para buscar un juego (como los avatares de las apps
  de series).
- **Perfil infantil**: Mi perfil → «Perfil infantil» con PIN (se guarda solo su huella SHA-256). Minutos
  al día, juegos permitidos (Start → «Permitir» en cada juego desde un perfil adulto), sin Ajustes ni Media.

## Datos de los juegos sin clave

La base de datos de libretro (la de RetroArch, un `.rdb` por consola en GitHub) se baja una vez por
consola a `user://libretro_db/` y se renueva al mes. Por hash (o nombre) da el nombre exacto
No-Intro/Redump, año, desarrolladora, distribuidora, género, saga, jugadores y región; la ficha los
enseña y las carátulas de libretro-thumbnails aciertan más con el nombre exacto. iiDB sigue siendo
opcional (iconos cuadrados y fondos) y, si está, sus datos mandan.

## Iconos de juego (sin claves)

Ajustes → Pantalla → «Estilo de los iconos de juego» (`interfaz.estilo_iconos`, `scripts/arte.gd`):
- **auto** (por defecto): la caja recortada en cuadrado, venga de libretro, iiDB o SteamGridDB. Si la
  caja es apaisada (SNES, N64…), el logo del juego sobre la caja desenfocada; sin logo, la pantalla de
  título; sin nada, la caja entera. Logo y título se bajan de libretro-thumbnails solo cuando hacen
  falta (`Named_Logos`, `Named_Titles`).
- **caja** (entera sobre su desenfoque), **logo**, **titulo** o **icono** (el de iiDB/SteamGridDB).
Los iconos de iiDB se siguen bajando: sirven de foto de perfil (Mi perfil → imagen de un juego).

## Iconos, marcos y fondos de consola

Vienen dentro de Plaii (`incluido/consolas/`, ver su LEEME): el paquete que eligió Antonio entre los
de iiDB, para 25 consolas, a 512 px. Orden: tus imágenes (`<biblioteca>/temas/…`) > las incluidas >
las de iiDB por la API > los dibujos de Plaii. En el selector de consolas, Start → icono y marco deja
elegir otra alternativa de iiDB (y entonces manda esa).

**Repositorio de arte** (`stronkel/plaii-arte`, público): `sistemas/`, `marcos/`, `heroes/` con
`<consola>.png|jpg` e `indice.json` (huellas SHA-256, lo rehace su acción). `ArteRemoto` lo baja al
arrancar a `<datos>/arte_consolas`, solo lo nuevo o cambiado, como las carátulas de libretro; nada va
dentro del programa. Orden: biblioteca del usuario > paquete completo (privadas) > repositorio >
marcos públicos incluidos. Ajustes → Pantalla lo apaga. Otro servidor: `"servicios": {"arte_consolas": "…"}`.
También `logos/<consola>.svg` (`ArteRemoto.logo_consola`) y arte de juego: `juegos/<consola>/cajas|iconos|logos/
<Nombre No-Intro>.png` con `juegos/<consola>/lista.json` (y `juegos/todas/…` sin separar por consola, después de la suya). Medios lo pide antes que libretro (nombre exacto y,
si no, parecido + región), lo guarda junto al juego como `cover_plaii` / `icono_plaii` / `logo_plaii`
y lo usa salvo que haya `<tipo>.mano` (elegida a mano en Plaii). El icono del repositorio manda en el
estilo automático y sale en el selector de foto de perfil.

También se puede importar otro paquete: selector de consolas → Start → «Importar un paquete de iconos y marcos (.zip o carpeta)». Lee archivos
como `Platform icon 692 (GameCube).png`, `Platform border 4725 (GameCube).png` o
`Platform hero 1195 (Valve Steam).jpg` y los pone en `<biblioteca>/temas/sistemas`, `temas/marcos` y
`temas/heroes`, que mandan sobre todo. El paquete entero queda en `temas/paquete/` para las consolas
que Plaii aún no tiene. Al terminar dice qué consolas se quedan sin icono o sin marco.

## Tu perfil en otros equipos

Las claves de servicios (iiDB, SteamGridDB, Steam, RetroAchievements, Discord) viajan con el perfil
en `claves.json` (carpeta del perfil: en el NAS si hay biblioteca, y en la nube del perfil); nunca en
la cuenta de Plaii (Matrix no cifra). Gana la última cambiada (`scripts/claves_viajeras.gd`).

Apps registradas para la nube: Google (proyecto «Plaii», cliente «TVs y dispositivos de entrada
limitada», permiso `drive.file`, en producción) y Dropbox (app «Plaii», carpeta de aplicación, PKCE,
vuelta a `http://127.0.0.1:53682/`). Sus datos van en el secreto `PLAII_NUBE_JSON` de GitHub Actions,
que genera `config/nube.json` al compilar. Página y privacidad: https://stronkel.github.io/plaii-versiones/

Con la cuenta de Plaii viajan también las páginas de Inicio y dónde está la biblioteca: cada equipo
trae al arrancar lo que se cambió en otro (gana lo último guardado). Si este equipo no tiene biblioteca
y la ruta de la cuenta existe aquí (el NAS montado igual), se usa sola. El arte de consola de un
equipo se copia a `<biblioteca>/temas`, así lo ven todos los equipos de esa biblioteca: copia lo que
falta y sustituye lo que copió Plaii antes (`temas/.plaii_copiado.json` y las huellas del paquete
anterior en `config/arte_reemplazable.json`); lo puesto a mano no se toca.

Dos formas de que, al instalar Plaii en un equipo nuevo, aparezca tu perfil con su foto, nombre,
favoritos y la nube donde están tus partidas:

- **Cuenta de Plaii** («¿Quién juega?» → «Mi cuenta», o en el asistente X): una cuenta de Matrix
  (matrix.org por defecto; la misma que usará la Plaza). Se entra con un QR que se escanea con el
  móvil (OAuth «código de dispositivo»; sin escribir contraseñas con el mando). En la cuenta se guarda
  lo ligero del perfil (datos de cuenta `net.plaii.perfil`, solo los ve el dueño): nombre, color, foto,
  tema, favoritos, «Jugar a continuación» y **dónde** está su nube. Nunca claves ni permisos: en el
  equipo nuevo Plaii dice «Tus partidas están en Google Drive · Conectar ahora», la autorizas una vez y
  se bajan. Se sube sola cada pocos minutos si cambió. En servidores sin OAuth, usuario y contraseña
  (la contraseña no se guarda). `servicios.matrix` en `dispositivo.json` cambia el servidor (pruebas).
- **Desde otro equipo de casa** (Mi perfil → «Pasar mi perfil a otro equipo»; en el nuevo, «¿Quién
  juega?» → «De otro equipo»): un código de 8 letras, válido 10 minutos y para un solo envío. Va por
  la red local (UDP 47290 para encontrarse, TCP 47291), cifrado con AES-256 y una clave sacada del
  código, y lleva todo, también la nube ya conectada y `nube.json`, porque va de un equipo tuyo a otro
  sin pasar por nadie. La sesión de la cuenta de Plaii no se copia (cada equipo entra con la suya).
  Windows puede pedir permiso en el cortafuegos la primera vez. También lleva las claves de servicios
  (iiDB, SteamGridDB, Steam, RetroAchievements web), que no viajan con la cuenta: al entrar con la
  cuenta en un equipo sin claves, Plaii ofrece «Traer claves» con este mismo código.

Con la biblioteca en el NAS no hace falta ninguna de las dos: los perfiles ya están ahí.

Nube sin configurar nada: si la nube del perfil es una carpeta que sincroniza el propio sistema (app
de escritorio de Google Drive, OneDrive, Dropbox, iCloud o una carpeta del NAS), en el equipo nuevo
Plaii la busca sola al entrar con la cuenta y baja las partidas.

## Experiencia de consola

Al arrancar, una intro con el logo de Plaii (cualquier botón la salta). Sonidos al moverse, aceptar,
volver y cambiar de sección, y música tranquila en los menús (se calla al jugar). Todo generado por
nosotros (`herramientas/generar_sonidos.py`). Se ajusta en Ajustes: intro, sonidos, música y volumen.

## Elegir carpetas

En Ajustes, A sobre cualquier ruta abre el **selector de carpetas** (mando, ratón o teclado): empieza
en «Este equipo» (carpetas ya configuradas, carpeta personal, Escritorio/Documentos/Descargas, unidades
en Windows, microSD y USB en la Steam Deck) y se navega con ▲▼, A/▶ entra, B/◀ sube, **Y elige la
carpeta**, **X crea una carpeta nueva** y **Start permite escribir la ruta** (útil para el NAS en
Windows: `\\NAS\retro`). Para los ejecutables también muestra archivos. X sigue pegando del portapapeles.

## Biblioteca y bandeja «Soltar aquí»

En Ajustes: «Biblioteca (carpeta principal)» → elige o crea la carpeta, y Plaii la monta al momento:

```
<biblioteca>/
  Soltar aquí/        ← bandeja: suelta aquí las ROMs (o arrástralas a la ventana de Plaii)
  roms/<sistema>/     bios/<sistema>/     media/     saves/
```

y configura solo las carpetas de ROMs y medios. Cada pocos segundos (y al arrastrar archivos a la
ventana) Plaii ordena la bandeja: reconoce el sistema por la extensión (en los `.zip`, por el juego de
dentro) y **mueve** cada ROM a `roms/<sistema>/`. No sobrescribe (añade « (2)»); si el mismo archivo ya
estaba, quita el repetido de la bandeja; lo que no sabe clasificar (los `.7z`, por ejemplo) lo deja en
`Soltar aquí/Sin clasificar`; espera a que terminen las descargas y copias. Lo arrastrado a la ventana
se **copia** (el original no se toca). Ajustes → «Abrir la carpeta «Soltar aquí»» la abre en el Explorador.

## Carpeta de ROMs

Dos formas, y Plaii usa la que encuentre:

- **Una subcarpeta por sistema** (`<raíz>/gba`, `<raíz>/snes`…), como `/retro/roms` del NAS.
- **ROMs sueltas** en la raíz (p. ej. Descargas): cada archivo se asigna a su sistema por la extensión;
  en los `.zip`, por la extensión del juego de dentro (leída sin descomprimir). Solo se mira un nivel
  de subcarpetas. Los `.7z` sueltos no se pueden asignar.

## Imágenes

Dos tipos por juego: **icono** cuadrado (Inicio, listas y cuadrícula; el que iiDB prepara para pantallas
de inicio) y **caja** (ficha y panel de la lista). Si falta uno, se usa el otro recortado.

1. `icon.*` / `cover.*` (png, jpg o webp) en `/retro/media/<sistema>/<archivo sin extensión>/` (NAS).
2. **iiDB** (base de datos de iiSU): una sola consulta trae icono y caja. Identifica el juego por **hash**
   — MD5 del archivo o, en los ZIP, el CRC32 del juego de dentro, leído sin descomprimir — y por título
   como apoyo. Los 7z, CHD, RVZ e ISO se buscan solo por título.
3. **SteamGridDB** por nombre (solo caja), si iiDB no lo tiene.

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

## Ejecutable

`export_presets.cfg` trae dos perfiles: **Windows** (`build/windows/Plaii.exe`, con `Plaii.console.exe`
para ver errores) y **Linux** (`build/linux/Plaii.x86_64`, para la Steam Deck). Requiere las plantillas
de exportación de Godot 4.7.2.

```sh
godot --headless --path . --export-debug "Windows" build/windows/Plaii.exe
godot --headless --path . --export-release "Linux" build/linux/Plaii.x86_64
```

Arranca a pantalla completa (F11 o Alt+Intro: ventana) y guarda sus datos en `%APPDATA%\Plaii`
(Linux: `~/.local/share/Plaii`).

**Descargas de cada versión** (GitHub Actions; en el repo público `stronkel/plaii-versiones`):
- `Plaii-instalador-windows-NN.exe`: instalador NSIS (`herramientas/instalador.nsi`). Instala para el
  usuario, sin administrador, en `%LOCALAPPDATA%\Plaii`, con accesos directos y desinstalador en
  «Aplicaciones». Desinstalar deja partidas, perfiles y ajustes.
- `Plaii-portatil-win64-NN.zip`: lleva `portable.txt`. Con ese archivo junto al .exe, todos los
  datos van a la carpeta `datos` de al lado (`scripts/datos.gd`; toda ruta de datos pasa por
  `Datos.u()`, nunca `user://` directo). Sirve igual en Linux creando `portable.txt` a mano.
  El nombre no lleva «windows» a propósito: el actualizador de la v46/v47 coge el último zip con
  «windows» y, si trajera `portable.txt`, cambiaría dónde se guardan los datos.
- `Plaii-windows-NN.zip` / `Plaii-linux-steamdeck-NN.zip`: lo que baja el actualizador de Plaii.

## Ratón

Todo se puede hacer también con ratón: clic para elegir y clic sobre lo ya elegido para abrir o jugar;
rueda para moverse (en carruseles, de lado); clic derecho = B. Las pistas de botones de la barra
inferior y los iconos del dock se pueden pulsar.

## Controles

| Mando | Teclado | Acción |
| --- | --- | --- |
| A | Intro | Jugar / abrir / editar / pulsar botón |
| B | Esc | Cerrar ficha · volver (juegos → sistemas → Inicio) · en Inicio, dos veces: salir · al escribir: cancelar |
| Cruceta / stick (mantener para repetir) | Flechas | Moverse |
| LB / RB | Q / E | Cambiar de sección |
| LT / RT | Z / C | Cambiar de sistema (atajo en Juegos) |
| X | V | Favorito (Juegos, Inicio, ficha) · pegar del portapapeles (Ajustes) |
| Y | I | Ficha del juego (Juegos, Inicio) · borrar (Ajustes) |
| View / Select | F5 | Cambiar de vista juego / carrusel / cuadrícula (Juegos) |

## Estructura

```
config/sistemas.json            # compartida: sistemas, extensiones y comandos (inspirado en ES-DE, MIT)
config/dispositivo.example.json # por dispositivo: rutas, claves de API y ejecutables (incluye ejemplo de Steam Deck)
escenas/main.tscn               # escena principal (script app.gd)
scripts/app.gd                  # barras superior e inferior, avisos, reparto de la entrada, lanzar y medir partidas
scripts/tema.gd                 # colores, cajas con sombra, textos e iconos del tema claro
scripts/fondo.gd                # fondo con trama de puntos
scripts/pista_boton.gd          # pista de mando («Ⓐ Jugar»)
scripts/carrusel.gd             # carrusel horizontal en bucle (Inicio)
scripts/fila_iconos.gd          # fila de iconos redondos (sistemas y streaming en Inicio)
scripts/lista_vertical.gd       # lista vertical estilo XMB (sistemas y juegos)
iconos/*.svg                    # iconos propios
iconos/dock/*.svg               # iconos en relieve del dock (herramientas/generar_iconos_dock.py)
scripts/seccion.gd              # base de las secciones
scripts/seccion_inicio.gd       # Inicio: carrusel + iconos de sistemas y streaming
scripts/seccion_juegos.gd       # Juegos: sistemas → juegos, vistas lista y cuadrícula, escaneo en segundo plano
scripts/seccion_ajustes.gd      # Ajustes: edición con mando, pegar, guardar en dispositivo.json
scripts/ficha.gd                # ficha del juego (ventana superpuesta)
scripts/favoritos.gd            # favoritos de este dispositivo (user://favoritos.json)
scripts/streaming.gd            # entradas de streaming: Moonlight y Chiaki-ng
config/streaming.json           # compartida: cómo se lanza cada cliente de streaming
scripts/barra_secciones.gd      # dock de secciones
scripts/tarjeta.gd              # tarjeta de juego o sistema: redondeada (recorta la imagen), halo al seleccionar
scripts/mando.gd                # acciones de mando y teclado
scripts/config.gd               # autoload: carga, lee, escribe y guarda la configuración
scripts/actividad.gd            # registro de partidas, «seguir jugando» y estadísticas por juego
scripts/integrado.gd            # emulación integrada: núcleos, rutas de BIOS y partidas
scripts/juego_integrado.gd      # pantalla de juego con el núcleo libretro
addons/plaii_libretro/          # GDExtension (C++) que carga núcleos libretro
scripts/seccion_galeria.gd      # Galería de capturas (y scripts/visor_captura.gd)
scripts/perfiles.gd             # perfiles de usuario (y scripts/selector_perfil.gd, «¿Quién juega?»)
scripts/logros.gd               # RetroAchievements: sesión, HTTP, registro e insignias
scripts/seccion_trofeos.gd      # sección Trofeos (y scripts/sesion_ra.gd, conectar cuenta)
scripts/mandos.gd               # tipos de mando, rótulos y perfiles de botones por consola
scripts/config_mandos.gd        # Ajustes → Mandos (con scripts/esquema_mando.gd, el dibujo)
scripts/sonidos.gd              # sonidos y música de menú (herramientas/generar_sonidos.py)
scripts/intro.gd                # intro con el logo
scripts/selector_carpetas.gd    # elegir carpetas y archivos con mando (y crear carpetas)
scripts/organizador.gd          # crear la biblioteca y ordenar la bandeja «Soltar aquí»
scripts/biblioteca.gd           # escaneo en hilo y nombres limpios («Golden_Sun (USA) [!]» → «Golden Sun»)
scripts/indice.gd               # caché del índice por sistema (JSON; pasará a SQLite con filtros y favoritos)
scripts/medios.gd               # iconos y cajas: NAS → iiDB (hash) → SteamGridDB (nombre), decodificados en hilos
scripts/hashes.gd               # MD5 de la ROM o CRC32 de dentro del ZIP (reutilizable para RetroAchievements)
scripts/lanzador.gd             # elige comando, sustituye %ROM% / %CORE% y lanza el proceso
```

`dispositivo.json` se busca en este orden: `user://`, junto al ejecutable exportado, `res://config/`.
Ajustes lo guarda donde lo encontró (o en `user://` si allí no se puede escribir).

Archivos en `user://` (en Windows: `%APPDATA%\Godot\app_userdata\Plaii\`):
`indice_<sistema>.json`, `actividad.json` (tiempo de cada partida), `sin_caratula.json`
(juegos que SteamGridDB no tiene, para no volver a buscarlos) y `medios/` (carátulas si el NAS no es escribible).

## Cuenta al arrancar y actualizaciones

- **Primera vez en un equipo**: si ningún perfil tiene su cuenta de Plaii, lo primero que sale es
  entrar con ella (QR con el móvil). Se hace una vez: la sesión se queda en el perfil y sigue en las
  versiones siguientes. «Ahora no» la deja para el siguiente arranque; «No volver a preguntar», para
  siempre (se puede entrar en Mi perfil).
- **Actualizaciones dentro de Plaii, para cualquiera**: al arrancar (una vez al día) Plaii mira si hay
  versión nueva y pregunta «Actualizar ahora / Más tarde»; también en Descargas → Actualizaciones.
  Se baja el zip, Plaii se cierra, copia lo nuevo encima y se vuelve a abrir; partidas, perfiles y
  ajustes no se tocan. Las versiones salen del repositorio **público** `stronkel/plaii-versiones`
  (solo los zips; el código sigue privado), que GitHub Actions rellena en cada subida si existe el
  secreto `PLAII_VERSIONES_TOKEN` (token con permiso de escritura solo en ese repo). Esas versiones
  públicas no llevan el paquete de iconos y marcos de consola (pendiente de permiso para repartirlo);
  las privadas lo llevan suelto en `incluido/consolas` junto al programa, y una actualización pública
  no lo borra. Con un token de GitHub de solo lectura del repo privado (Ajustes → Claves) se miran
  también las versiones privadas.

## Rendimiento (v43)

- Los índices de cada consola se leen una vez y quedan en memoria (se vuelven a leer si el archivo
  cambia, p. ej. otro equipo reescanea en el NAS): cambiar de consola ya no lee las ~30 del disco.
- La vista Juego carga capturas y fondos en hilos de trabajo, a tamaño de miniatura, y no lee las
  miniaturas de los estados al moverse.
- Vigilancia de carpetas: cada 15 s se mira solo la fecha de la carpeta de cada consola y de sus
  subcarpetas; si cambia, se reescanea esa consola. Al abrir una consola que no ha cambiado no se
  escanea. Las huellas se guardan en `user://huellas.json`.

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
- Reescanear ya no tiene botón propio en Juegos (View cambia la vista): se hace en Ajustes o al abrir un sistema.
- La línea de comandos de Moonlight y Chiaki-ng se ha probado con un ejecutable simulado, no con los reales.

## Créditos y condiciones

- Carátulas y datos de [iiDB](https://iidb.iisu.network) y SteamGridDB. Plaii no está afiliado a iiSU.
- Uso personal: iiDB no exige reconocimiento público. Si se publica, hay que enlazar a iiDB en Créditos;
  las imágenes son de sus autores (no las cubre la licencia CC BY-SA de los metadatos).
- No se usan iconos, marcos, sonidos ni marca de la app de iiSU.

## Siguiente

- Filtros en Juegos (favoritos, no jugados, género).
- Plug and play: ejecutar los núcleos libretro dentro de Plaii (sin abrir RetroArch) para los sistemas
  retro, y lanzar fuera los emuladores pesados (Switch, PS3…). Cada usuario pone sus BIOS. Pendiente de decidir.
- Probarlo todo en el PC con el NAS real y después en la Steam Deck (puerta de la fase 1: uso diario en ambos).

## Temas y vistas

- **Tema de cada perfil** (Ajustes): Claro, Oscuro, Arena o Noche, y color de acento (violeta, azul, verde, coral, rosa). Viaja con la nube del perfil.
- **Vista de Juegos** (Ajustes o View en Juegos): *Juego* (el elegido a toda pantalla con sus tarjetas; sustituye a la antigua columna XMB), *Carrusel* (tira horizontal estilo portátil, ▲ a la barra de sistemas) y *Cuadrícula* (estilo sobremesa).

## Primer arranque

Sin biblioteca configurada, Plaii abre un asistente: carpeta de la biblioteca (NAS o este equipo), tu perfil (nombre y color), la clave de iiDB (con un código QR para abrir accounts.iisu.network en el móvil y pegarla) y el tema. Todo se puede saltar. Los QR salen de `herramientas/generar_qr.py`.

## Ficha: imágenes

En la ficha salen las últimas capturas de ese juego; «Ver imágenes» abre la carátula a tamaño real y todas sus capturas (◀▶).

## Elegir carátula

En la ficha del juego (Y), «Carátula…» enseña las cajas de iiDB y SteamGridDB (View cambia a iconos). La elegida sustituye a la guardada, en el NAS si se usa, así vale para todos los dispositivos.

## Teclado en pantalla

Si estás usando el mando, al escribir (rutas, claves, nombres, cuenta de Steam o de RetroAchievements, carpeta nueva) se abre el teclado de Plaii: A escribe, X o B borran, Y espacio, LB/RB mueven el cursor, LT mayúsculas, RT símbolos, Start acepta y View cancela. Con teclado o ratón se escribe como siempre.

## Fondo con la imagen del juego

En Inicio y Juegos, el fondo toma la imagen del juego seleccionado: el héroe de iiDB (o de SteamGridDB) y, si no hay, su caja. Va desenfocado y atenuado, con la trama de puntos encima, y cambia con un fundido cuando la selección se para. Se guarda en `media/<sistema>/<juego>/hero.*`. Ajustes → «Fondo de Inicio y Juegos»: suave, marcado o liso.

## Música y sonidos

Cada perfil elige su paquete en Ajustes → «Música y sonidos de <perfil>». Todo es propio, sintetizado con `herramientas/generar_musica.py` y `generar_sonidos.py`:

| Paquete | Inicio / Juegos | Galería | Trofeos | Ajustes | Efectos de menú |
| --- | --- | --- | --- | --- | --- |
| Plaza | Plaza (bossa) | Estudio | Vitrina | Galerías (jazz) | los de siempre |
| Fiesta | Plaza saltarina | Plaza de salón | Vitrina | Plaza con swing | los de siempre |
| Salón | Plaza de salón / con swing | Estudio | Vitrina | Galerías | cristal |
| 8 bits | Plaza 8 bits | Plaza 8 bits | Plaza 8 bits | Plaza 8 bits | 8 bits |
| Cristal (ambiental) | generativa: capas y notas de cristal al azar, nunca igual; cada sección con su ánimo | | | | cristal |
| Piano (ambiental) | igual, con piano suave y cuerdas | | | | los de siempre |
| Mi música | tus archivos | | | | los de siempre |

Al cambiar de sección se funden (y cada tema sigue donde se quedó). «Tema musical» fija uno para todo.

**Mi música:** archivos ogg, mp3 o wav en `<biblioteca>/musica/` (o la carpeta que elijas en Ajustes). Si pones subcarpetas `inicio`, `juegos`, `galeria`, `trofeos` o `ajustes`, cada sección usa las suyas; si no, las sueltas valen para todas. Se barajan y al acabar una suena la siguiente.

La intro: los puntos de las íes caen y botan sobre su letra, cada bote con su nota.

## Consolas con núcleo descargable

Ajustes → «Núcleos descargables» baja, uno a uno o todos, los núcleos del buildbot oficial de libretro:

| Sistema | Carpeta | Núcleo | Notas |
| --- | --- | --- | --- |
| Nintendo 64 | `n64` | Mupen64Plus-Next | stick derecho = botones C |
| Nintendo DS | `nds` | melonDS DS | táctil: ratón, o stick derecho + clic del stick |
| Nintendo 3DS | `3ds` | Citra | ROM descifradas; táctil como en DS; alternativa: Azahar |
| GameCube / Wii | `gc`, `wii` | Dolphin | |
| Wii U | `wiiu` | Cemu (experimental) | si no arranca, se abre Cemu instalado |
| Switch | `switch` | — | con su emulador instalado (Ryujinx o Eden) |
| Saturn | `saturn` | Beetle Saturn | BIOS `sega_101.bin` o `mpr-17933.bin` en `bios/saturn` |
| Dreamcast | `dreamcast` | Flycast | BIOS opcional en `bios/dc` |
| Neo Geo / Arcade | `neogeo`, `arcade` | FinalBurn Neo | romsets de FBNeo; `neogeo.zip` junto a los juegos |
| PS2 | `ps2` | LRPS2 | BIOS en `bios/ps2` |
| PS3 | `ps3` | RPCS3 (experimental) | ISO o carpeta del juego (`PS3_GAME/USRDIR/EBOOT.BIN`); si no arranca, RPCS3 instalado |
| PSP | `psp` | PPSSPP | |

Si el núcleo integrado no arranca y hay emulador instalado, Plaii lo abre solo. «Consolas con núcleo descargable» en Ajustes permite usar siempre los emuladores instalados.

## Llevar la biblioteca a otro dispositivo

- La biblioteca lleva dentro `plaii.json` y su índice ya escaneado (`indice/`). En un dispositivo nuevo, el asistente de primer arranque (o Ajustes → Biblioteca → «Buscar una biblioteca de Plaii») la encuentra sola en discos, USB, microSD y unidades de red montadas, y los juegos, carátulas, perfiles y partidas aparecen al momento, sin escanear.
- Favoritos, actividad e índice guardan las rutas como `@roms/…`: valen aunque el PC vea la biblioteca como `Z:/retro` y la Deck como `/mnt/nas/retro`.
- **Importar juegos** (Ajustes → Biblioteca): eliges una carpeta o un USB, por desordenado que esté, y Plaii reconoce cada juego (también las `.iso`, `.bin` y `.cue` por su contenido: PS1, PS2, PSP, GameCube, Wii, Saturn, Dreamcast, PC Engine CD) y lo copia o mueve a `roms/<sistema>` con sus pistas. Los repetidos no se duplican; lo que no reconoce se queda donde estaba. «Soltar aquí» usa la misma detección.

## PC · Steam

Los juegos de Steam instalados en el equipo salen solos como un sistema más (lee las bibliotecas de Steam). Las cajas e imágenes de fondo salen de la caché de Steam o de SteamGridDB. A abre el juego en Steam (el tiempo de juego lo cuenta Steam). Herramientas como Proton o los «redistributables» no aparecen. Si tienes la Steam Web API configurada (Cuentas y claves), también salen los juegos **comprados sin instalar**, en gris: A abre la instalación de Steam (en Big Picture, a pantalla completa). En la Deck, lo mismo con Epic a través de Heroic. Se puede desactivar en Ajustes → Biblioteca.

## PC · Epic y PC · GOG

Como Steam, salen solos los juegos instalados:

- **Epic:** del lanzador de Epic en Windows, o de Heroic en Linux / Steam Deck. Se abren con su lanzador.
- **GOG:** los instalados con GOG Galaxy o los instaladores de GOG (Windows). Plaii abre su .exe y mide el tiempo de juego.

Las carátulas salen de SteamGridDB.

## Windows clásico (juegos antiguos de PC)

Ajustes → «Añadir un juego de Windows clásico»: eliges su `.exe` y le pones nombre. Queda como `roms/windows/<Nombre>.plaii` y aparece en Juegos con su carátula. En su ficha (Y) → «Compatibilidad»:

- **Modo Windows XP** (activado por defecto), **colores de 16 bits** y **640×480**: la capa de compatibilidad de Windows, solo para ese ejecutable.
- **dgVoodoo2**: para juegos DirectDraw / Direct3D antiguos (Imperivm, Age of Empires…) que en una pantalla ancha se estiran. Pantalla completa conservando la proporción (4:3 con bandas negras). dgVoodoo2 no viene con Plaii: en «Compatibilidad» → «Descargar dgVoodoo2» lo baja de los releases de su autor en GitHub (dege-diosg/dgVoodoo2) a `<biblioteca>/herramientas/dgVoodoo2`. También puedes ponerlo ahí a mano. Plaii copia sus DLL a la carpeta del juego (guarda las que hubiera como `.plaii-bak`) y las quita si lo desactivas. Afínalo con su `dgVoodooCpl` si hace falta.

En Linux / Steam Deck se abren con Wine si está instalado (o añádelos a Steam y usa Proton).

## PS2, GameCube, Wii y PSP dentro de Plaii

Plaii puede jugarlos dentro de su propia ventana con los núcleos libretro LRPS2 (PS2), Dolphin (GameCube y Wii) y PPSSPP (PSP), que dibujan con OpenGL en un contexto aparte (EGL en Linux, WGL en Windows); cada imagen pasa a la pantalla de Plaii.

- Los núcleos no van dentro de Plaii: en Ajustes → «Núcleos 3D» se descargan del buildbot oficial de libretro (a la carpeta de datos de Plaii), junto con los archivos de sistema de Dolphin y PPSSPP.
- PS2 necesita tu BIOS en `bios/ps2` (Plaii la copia donde LRPS2 la busca).
- Los sticks y los gatillos analógicos van al juego; el avance rápido y el rebobinado quedan en el teclado (Tab y R) y el rebobinado se desactiva (cada estado pesa decenas de MB). La captura, desde el menú de pausa o F12.
- Ajustes → «PS2, GameCube, Wii y PSP» permite seguir usando PCSX2, Dolphin y PPSSPP instalados. Si el núcleo no está descargado, también se usan ellos.
- Logros: PS2, GameCube y PSP (Wii no tiene en RetroAchievements).

## Logros de Steam

En Trofeos, **View** cambia entre RetroAchievements y Steam. Para Steam:

1. Saca tu clave en steamcommunity.com/dev/apikey (sirve cualquier dominio, p. ej. `localhost`) y pégala en Ajustes → «Clave de la Steam Web API». Se queda en este dispositivo.
2. En Ajustes → «Cuenta de Steam de <perfil>», pon tu ID de 17 cifras, tu nombre de la URL o la URL entera de tu perfil.
3. En tu perfil de Steam, Privacidad → «Detalles del juego»: Público.

Se leen los 60 juegos jugados más recientes con logros; se guarda una copia en el perfil y se refresca cada 30 minutos o con Y.

## Sagas

En Juegos, los juegos de una misma saga se agrupan en una carpeta (se detecta por el principio del nombre: «Golden Sun», «Golden Sun: La Edad Perdida»). A abre la carpeta y B vuelve. En la ficha del juego (Y), el botón «Saga» la corrige: automática, ninguna, otra saga del sistema o una nueva con su nombre. Las correcciones se guardan en `<biblioteca>/sagas.json`. Se puede desactivar en Ajustes.

## PC Engine CD

Carpeta `roms/pcenginecd` (.cue+.bin, .chd, .ccd, .m3u), con Beetle PCE Fast integrado. Necesita la BIOS `syscard3.pce` en `bios/pcecd`.

## Nube (cada perfil, su nube)

En **Ajustes → Nube de <perfil>** cada perfil conecta su propio almacenamiento. Se guardan sus datos (favoritos, actividad, logros, botones, sesión de RetroAchievements) y sus partidas y estados. En otro dispositivo, creas un perfil, conectas la misma cuenta, eliges «¿Qué perfil de la nube es este?» y te traes todo.

- Se sincroniza al arrancar, al cambiar de perfil y al terminar cada partida.
- Gana la copia más reciente; si las dos han cambiado, la otra se guarda al lado como `… (conflicto …)`. Nunca se borra nada.
- La sesión de la nube no se sube: cada dispositivo conecta la suya.

**Proveedores**

- **Carpeta sincronizada**: cualquier carpeta que ya sincronice otro programa (Google Drive para escritorio, OneDrive, Dropbox, Syncthing, el NAS o *iCloud para Windows*). No necesita claves. iCloud solo funciona así.
- **Google Drive** (directo, ideal en la Deck): sale un código y lo escribes en el móvil en google.com/device.
- **Dropbox** (directo): se abre el navegador, aceptas y vuelve solo.

**Claves de Google y Dropbox** (son tuyas, gratis, una vez). Copia `config/nube.example.json` como `nube.json` junto al ejecutable (o en la carpeta de datos de Plaii) y rellénalo. No se sube nunca al repo.

- Google: en console.cloud.google.com crea un proyecto, activa la *Google Drive API*, configura la pantalla de consentimiento (externa, ámbito `drive.file`) y **publícala** («En producción»: en «Prueba» Google caduca la sesión cada 7 días; `drive.file` no necesita verificación) y crea un ID de cliente OAuth de tipo **TV y dispositivos de entrada limitada**. Copia el ID y el secreto en `google_client_id` y `google_client_secret`.
- Dropbox: en dropbox.com/developers/apps crea una app *Scoped access* con acceso **App folder** (nombre «Plaii»), marca los permisos `files.content.read` y `files.content.write`, añade la URI de redirección `http://127.0.0.1:53682/` y copia la *App key* en `dropbox_app_key` (con PKCE no hace falta el secreto).

## Versiones automáticas (GitHub Actions)

Cada subida a `main` lanza `.github/workflows/version.yml`: compila la extensión para Linux y Windows (godot-cpp fijado a la misma versión), exporta Plaii con Godot 4.7.2, añade los núcleos integrados del buildbot de libretro con sus licencias (`herramientas/licencias`) y publica `Plaii-windows-<versión>.zip` y `Plaii-linux-steamdeck-<versión>.zip` en «Releases». La versión es `config/version` de `project.godot` más el número de ejecución. También se puede lanzar a mano desde la pestaña Actions.

## DS y 3DS: las dos pantallas

El núcleo da las dos pantallas apiladas; Plaii las corta y las coloca como se elija en el menú de pausa
(«Imagen y formato» → «Pantallas») o en Ajustes → Pantalla: **una encima de otra**, **lado a lado**,
**grande y pequeña** (por defecto en pantallas anchas: tele, PC, Deck) o **solo una**. L3 o F9 cambia
cuál va grande (o cuál se ve). El táctil cuenta solo sobre la pantalla de abajo, esté donde esté.

## Portátiles de doble pantalla

Con dos pantallas (AYN Thor, AYANEO Pocket DS / Flip DS, accesorio de Retroid, o un PC con dos pantallas
si se activa en Ajustes → Pantalla → «Doble pantalla»):

- **Menús**: la segunda enseña el juego elegido en grande (caja, sistema, tiempo jugado, hora). Tocarla juega.
- **DS y 3DS**: cada pantalla del juego en su pantalla física, con el táctil directo.
- **Resto de juegos**: menú rápido táctil (guardado y carga rápidos, captura, menú).

Cuál es la de arriba depende del aparato (en la Thor, el sistema trata como principal la de arriba; en la
Pocket DS, la de abajo). Plaii reconoce los modelos conocidos y se puede cambiar en Ajustes → Pantalla →
«La segunda pantalla está». En PC es una segunda ventana; en Android, el plugin `android/plaii_pantallas`
(Presentation de Android; lo compila GitHub Actions).

## Móvil, tableta y portátiles Android

- **Mando en pantalla** si no hay mando (o siempre, en Ajustes → Pantalla): cruceta (stick en los sistemas
  con sticks), botones según la consola, L/R, Select/Start y menú. Multitáctil; no tapa el táctil de DS.
- **Guardado al suspender**: cerrar la tapa o salir al menú del sistema guarda un estado y pausa.
- **Copia sin conexión**: en la ficha, «Llevar a este dispositivo» copia el juego (con sus .bin, discos…)
  para jugar fuera de casa; se juega esa copia aunque el NAS esté a mano. Sin biblioteca, Juegos enseña lo
  copiado. «Quitar copia» la borra. La carpeta se puede cambiar (`rutas.sin_conexion`, p. ej. la microSD).
- **Android**: APK de GitHub Actions (sin probar en un dispositivo real todavía). Los núcleos se descargan
  dentro de Plaii (Ajustes → Juego y núcleos → «Núcleos descargables»), también los de los sistemas clásicos.

## Mandos y multijugador local

Sección **Mandos** en el dock (entre Trofeos y Ajustes), al estilo de una consola:

- Una tarjeta por jugador (1–4) con sus mandos; se iluminan al pulsar cualquier botón, para saber cuál es cuál.
- **Cambiar orden / jugadores**: cada mando pulsa L + R y se queda con el siguiente número; B lo quita; A o
  Start termina. También desde el menú de pausa del juego («Mandos y jugadores»).
- **Todos los mandos al jugador 1** (lo de siempre; cómodo con la Deck y un mando externo).
- **Botones de cada consola** (el editor de siempre), **Encontrar un mando** (vibran por turnos) y
  **Conectar un mando nuevo** (pasos y ajustes de Bluetooth del sistema). Plaii avisa al conectar o
  desconectar un mando.

Con el orden puesto, cada mando manda a su puerto del núcleo (jugador 1, 2, 3, 4) en cualquier consola
integrada; el teclado y el mando táctil son del jugador 1. El orden es de cada dispositivo. Para 3–4
jugadores en SNES o Mega Drive hace falta además el multitap en las opciones del emulador (menú de pausa).

## Social (sin servidor propio)

Sección **Social** en el dock. Nada pasa por Plaii ni por el NAS: se pregunta directamente a
RetroAchievements y a Steam, y se guarda una copia en el perfil (`amigos.json`).

- **Amigos**: los que sigues en RetroAchievements (hace falta la *Web API Key* de tu cuenta, en
  retroachievements.org → Ajustes; se pega en Ajustes → Cuentas y claves) y tus amigos de Steam (la clave
  y la cuenta que ya usa Trofeos; tu lista de amigos tiene que ser pública). Primero quien juega ahora.
- **Actividad**: logros de tus amigos de RetroAchievements de los últimos 3 días. A en un amigo enseña
  solo lo suyo; Y actualiza (si no, cada 5 minutos al entrar).
- Se puede apagar por perfil (Ajustes → Perfil y nube → «Social»), por ejemplo en el de un niño.

RetroAchievements no dice si alguien está conectado: «Ahora» quiere decir que ha sacado un logro en la
última hora; si no, «Último» con su última partida.

En **Mandos → «Tipo del último mando usado»** se corrige a mano un mando mal detectado (8BitDo,
genéricos): cambia cómo se rotulan los botones (✕ ○ □ △, B A Y X…).

## Carátulas sin clave

Por defecto las cajas (y capturas para el fondo) salen de **libretro-thumbnails**, la base abierta que usa
RetroArch: sin cuenta ni clave. Se busca por el nombre del archivo (No-Intro / Redump, p. ej.
«Super Metroid (Japan, USA) (En,Ja).sfc») y, si no coincide, por el nombre parecido en la lista del
sistema (guardada 30 días), prefiriendo la región elegida en Ajustes. Las claves de iiDB y SteamGridDB
pasan a ser opcionales: añaden iconos cuadrados, fondos «héroe», datos del juego y más acierto con
nombres raros. Se puede apagar en Ajustes → Biblioteca.

## Rendimiento y leyenda de botones

- **Bibliotecas grandes**: las tarjetas de Juegos son virtuales (solo existen las de cerca de la selección o
  las filas a la vista). Con 3000 juegos: 479 nodos en vez de 24 000, 65 MB en vez de 270 MB y el
  sistema se abre en ~0,3 s en vez de 1,2 s (medido en el entorno de pruebas, sin GPU).
- **Leyenda de botones mínima** por defecto: abajo solo A y B (aceptar y volver) y el nombre de la sección.
  Lo demás sigue funcionando igual (Y ficha, X favorito, View vista, Start filtro, LB/RB sección). Ajustes →
  Pantalla → «Leyenda de botones» → «Todas» para verlas.

## Versión 19: arreglos tras la prueba de Antonio

- **PS2**: si no hay BIOS en `bios/ps2`, se buscan las de PCSX2 (Documentos/PCSX2/bios, ~/.config/PCSX2/bios,
  Flatpak, EmuDeck/RetroDECK) y se copian para el núcleo. El error al no arrancar ahora dice lo último que
  explicó el núcleo.
- **PSP y demás núcleos 3D**: si la imagen sigue en negro tras unos segundos, Plaii lo avisa. En el menú de
  pausa, «Abrir con <emulador> (y usarlo siempre para <consola>)»; se deshace en Ajustes → Juego. El informe
  de diagnóstico incluye cómo fue la última partida integrada (contexto OpenGL, frames por GPU, mensajes del
  núcleo), para encontrar la causa.
- **Captura en el mando**: «Captura» es un botón más en los botones de cada consola (Mandos → Botones de cada
  consola). Por defecto: Share (Xbox), Captura (Switch), panel táctil (PlayStation).
- **Start en Juegos = Opciones del juego**: jugar, ficha, favorito, cambiar nombre (también para buscar su
  carátula), elegir otra carátula, volver a identificar, ocultar el juego y qué se muestra (todos,
  favoritos, jugados, sin jugar, ocultos). Nombres y ocultos se guardan en `<biblioteca>/juegos.json`.
- **Home (Guía del mando, o tecla Inicio) fuera del juego**: ir a Inicio, reposo de Plaii (negro, 2 fps, sin
  música; cualquier botón vuelve), suspender, reiniciar o apagar el equipo (piden confirmar) y cerrar Plaii.

## Media (versión 20)

Sección **Media** en el dock (entre Juegos y Galería):

- **Disco en el lector**: aparece en grande en Media y el primero en Inicio. Plaii lo mira cada 5 s.
  - **PS2**: la primera vez se copia a la biblioteca como .iso (copia exacta de los sectores de datos) y se
    juega desde ahí, con el núcleo o con PCSX2; luego no hace falta el disco.
  - **PS1**: se juega desde el disco con DuckStation (si está instalado). Copiarlo exige bin/cue con su audio.
  - **DVD, Blu-ray, CD de música**: con mpv (preferido: se maneja con el mando) o VLC, a pantalla completa.
  - Los lectores de PC no leen discos de GameCube, Wii ni Dreamcast.
- **Apps**: Jellyfin del NAS (con su dirección), YouTube, Netflix, Prime Video, Disney+, Max, Movistar Plus+,
  RTVE Play, Twitch, Spotify y Discord, en Chrome/Edge/Brave en modo app a pantalla completa y con un perfil
  propio de Plaii (las sesiones se quedan guardadas). Start añade cualquier web; X quita una; Ajustes → Cuentas
  → «recuperar las apps quitadas». Sin logos de terceros.
- **Home (Guía)** cierra la película o la app y vuelve a Plaii.

**Blu-ray**: los comerciales llevan cifrado AACS (y a veces BD+). Plaii los pasa a mpv/VLC, que solo los
reproducen si el sistema ya tiene un descifrado legal instalado; si no, hace falta un reproductor con licencia
(como el que traen muchos lectores). Los Blu-ray sin cifrar (caseros) van siempre.

## Discord (versión 20)

«Jugando a <juego> · <consola>» en tu perfil de Discord mientras juegas (y «Viendo…» en Media). Va por la
conexión local de la app de Discord abierta en el mismo equipo (clase `DiscordIPC` de la extensión), sin
servidores. Hace falta el **Application ID** de una aplicación creada en discord.com/developers (gratis; su
nombre es lo que sale tras «Jugando a»): Ajustes → Cuentas y claves. Se apaga por perfil. Discord como chat se
abre como una app más en Media (un cliente propio no lo permiten sus condiciones).

## Versión 21: tras la segunda prueba

- **PSP en negro con el núcleo**: PPSSPP dibuja a más resolución (p. ej. ×4, 1920×1088) que la que anuncia
  al arrancar, y el framebuffer de Plaii se quedaba pequeño: se leía una esquina vacía. Ahora el framebuffer
  crece al tamaño que use el núcleo (sin cambiar su número, por si el núcleo lo guarda). El diagnóstico dice
  el tamaño del framebuffer, el del último frame y qué parte tiene imagen.
- **BIOS sin salir de Plaii**: Ajustes → Juego y núcleos → «BIOS», o Start en un juego de una consola que la
  necesita → «BIOS de …». Lista qué hay y qué falta; «Buscar en este equipo» mira Descargas, Escritorio,
  Documentos, PCSX2, RetroArch, DuckStation, EmuDeck, la biblioteca y «Soltar aquí», y las copia a
  `bios/<sistema>`; o eliges el archivo con el mando. La de PS2 se reconoce por su contenido (cualquier nombre).
  Al lanzar un juego al que le falta, se busca sola antes de rendirse. Una BIOS dejada en «Soltar aquí» va
  a su carpeta.
- **Emblemas y medallas propios**: cada consola tiene un dibujo genérico de Plaii (portátil vertical u
  horizontal, dos pantallas, mando clásico o moderno, mando vertical, disco, recreativa, PC) con su color en
  degradado. Los juegos sin carátula ya no son una tarjeta blanca: llevan el emblema. Cada juego lleva una
  medalla en la esquina con el dibujo y la sigla de su consola (Ajustes → Pantalla → «Medalla de la consola»).
  Si quieres otras imágenes para las consolas: `<biblioteca>/temas/sistemas/<id>.png` (gba.png, ps2.png…).
  No se usan logos ni dibujos de iiSU ni de las marcas.
- **Apps de Media con mando**: mientras una app está abierta, Plaii sigue leyendo el mando y lo convierte en
  teclado y ratón del sistema (Windows: SendInput; Linux: XTest): cruceta = flechas, A = Intro, B = Atrás,
  X = pausa, Y = pantalla completa, LB/RB = anterior/siguiente, stick izquierdo = ratón, RT = clic, LT = clic
  derecho, stick derecho = desplazar. Home o View+Start (1 s) cierra y vuelve. YouTube se abre con su
  interfaz de tele (youtube.com/tv), que se maneja entera con la cruceta. VLC también recibe el mando así.
  Cada app tiene su dibujo (tele, claqueta, directo, música, chat, servidor) y su color; sin logos.
- **Cambiar nombre** no hacía nada: el menú se cerraba antes de que se aceptara el teclado y la respuesta
  se perdía. Arreglado; el nombre nuevo también se ve en Inicio.
- **Teclado en pantalla**: X (□ en PlayStation) borra, B borra y con el texto vacío cancela, Y espacio,
  LB/RB o el stick derecho mueven el cursor, LT o L3 mayúsculas, RT símbolos, Start acepta. El pie dice los
  botones del mando que usas.

## Versión 22

- **Ranuras de estado visibles**: el menú «Guardar estado en…» / «Cargar estado» medía cero de alto y no se
  veía ninguna tarjeta. Ahora salen las ranuras con su imagen y su fecha.
- **Jugar desde un estado**: Start en un juego → «Jugar desde un estado guardado…» enseña las ranuras
  (automático y 1–4) y arranca el juego cargando la elegida.
- **Ventanas encima de ventanas**: el selector de archivos (p. ej. al elegir la BIOS) se abría detrás de la
  ventana de BIOS; ahora cada ventana nueva va por encima de las abiertas.
- **Resolución interna a mano**: en la pausa de los núcleos 3D, «Resolución interna ◀▶» (PS2, PSP,
  GameCube/Wii, Dreamcast, 3DS…) y también arriba en «Imagen y formato». Algunos núcleos la aplican al
  «Reiniciar».
- **Rendimiento de los núcleos 3D**: la imagen ya no se copia entera a la CPU. Si el núcleo dibuja más grande
  que la ventana (×4, ×8), se reduce en la GPU por mitades (queda suavizada) y se lee asíncrono con dos
  búferes (PBO), sin que la CPU espere a la tarjeta. Un frame de retraso en estos sistemas.
- **Contexto de OpenGL**: con perfil core se pide la versión más alta que dé el controlador (como RetroArch;
  PPSSPP pedía 3.1). El diagnóstico dice qué versión y tarjeta dio el controlador.

## Versión 23

- **Núcleos 3D sin copiar la imagen a la CPU**: el contexto de OpenGL del núcleo comparte objetos con el de
  Godot (WGL en Windows; GLX o EGL en Linux). Cada frame se copia en la GPU, reducido al tamaño de la ventana
  y al derecho, a una de tres texturas que Godot dibuja tal cual; una valla (glFenceSync/glWaitSync) ordena
  los dos contextos sin parar la CPU. Si el sistema no lo permite (p. ej. Godot sobre ANGLE), se usa la copia
  anterior. El diagnóstico dice cuál se está usando.
- **GameCube con mando**: Plaii no decía a los núcleos qué mando hay en cada puerto y Dolphin no lee nada
  hasta saberlo; ahora se le dice (como RetroArch), eligiendo el mando que el núcleo ofrece. Las variantes
  de mando (de GameCube, Wiimote…) se leen como su tipo base.
- **Botones de GameCube con sus nombres**: esquema propio (A grande, B, X, Y, Z, L, R, Start) en Mandos; Wii
  y Wii U siguen por posición, ahora con nombres que no se confunden con la cruceta.

## Versión 24

- **Núcleos 3D a 30 fps (Windows)**: el contexto del núcleo se activaba sobre su propia ventana oculta;
  cambiar de ventana obliga al controlador a esperar al «swap» de la de Godot y cada frame perdía un
  refresco. Ahora se activa sobre la misma ventana que Godot (mismo formato de píxel), como en el hilo
  principal de RetroArch.
- **Rendimiento en pantalla**: pausa → Imagen y formato → «Mostrar fps y tiempos» (fps del juego, de la
  pantalla y milisegundos del núcleo, del cambio de contexto y del frame entero). También en Diagnóstico.
- **Captura y vídeo**: pulsar Captura = foto; mantenerla (0,6 s) = empezar o parar la grabación de vídeo
  (H.264 con sonido, hasta 1280×720 a 30 fps; hace falta ffmpeg: `winget install ffmpeg`). También en el
  menú de pausa. Los vídeos salen en la Galería con ▶ y se abren con mpv/VLC.
- **Select + R1 = Captura** en cualquier mando: en Windows el botón Compartir del mando de Xbox se lo queda
  el sistema (Xbox Game Bar) y no llega a ningún programa.
- **Mando de GameCube** dibuja el stick de control y el stick C.

## Versión 25

- **Núcleos 3D en su propio hilo**: el núcleo (PS2, PSP, GameCube…) corre en un hilo aparte con su contexto
  de OpenGL siempre activo. Plaii le pide una tanda de frames y, mientras el núcleo la emula, Godot dibuja
  la anterior; en la vuelta siguiente se recogen imagen (textura compartida), sonido y logros. No hay cambio
  de contexto por frame en el hilo de Godot. Guardar/cargar estado, reiniciar, opciones, discos y capturas
  se ejecutan en el hilo del núcleo. Se puede volver al modo anterior en Ajustes → Juego → «Núcleos 3D en su
  propio hilo».
- El contador de «Mostrar fps y tiempos» dice cuánto tarda el núcleo por frame en su hilo y cuánto espera
  Godot por él.

## Versión 26

- **Mandos dibujados por Antonio**: los esquemas de `herramientas/mandos/mandos_clasicos.html` (20 mandos con
  relieve, sin marcas) se pasan a imagen con `herramientas/mandos/render.py` (Chrome sin ventana):
  `mandos/<consola>.png` y `mandos/mandos.json` (caja y color del halo de cada botón). En Mandos → botones,
  el dibujo va a la izquierda y la lista de funciones a la derecha («En la consola» · para qué sirve ·
  «Tu mando»); el botón elegido late con su halo, el que pulsas en el mando se enciende, y clic en el dibujo
  elige el botón. Consolas sin ilustración (PC Engine, Neo Geo, arcade): el dibujo sencillo de antes.
  Volver a generar las imágenes tras cambiar el HTML: `python3 herramientas/mandos/render.py`.
- **Diagnóstico de la imagen de los núcleos 3D**: «Mostrar fps y tiempos» dice si la imagen se comparte con
  Godot o se copia a la CPU, y por qué. Si se copia, se limita a 1920×1080 (antes, a pantalla completa en un
  monitor grande, 15–20 MB por frame).

## Versión 27

- La línea de fps de la v26 dejó claro el problema: el núcleo va a 59 fps con la imagen compartida y le sobra tiempo; quien se queda en 30 es la ventana de Plaii (28–31 «de pantalla").
- Segunda línea de diagnóstico: Hz del monitor, modo de V-Sync, vuelta más larga de Plaii, lo que tarda el script del juego, el dibujo en CPU y en GPU y la lógica de Godot.
- Pausa → «Imagen y formato» → «Sincronía vertical (V-Sync)»: sí / adaptativa / no (`interfaz.vsync`). Se aplica al momento y al salir del juego vuelve a «sí».

## Versión 28

- Con la v27 se vio la causa de los ~30 fps: el núcleo iba a 60 y el script del juego tardaba 0,2 ms, pero la lógica y el dibujo de Godot tardaban 30–50 ms por vuelta. La interfaz de debajo (fondo animado, secciones, dock, reloj) seguía viva y se dibujaba tapada por el juego. El V-Sync no influía.
- Ahora, mientras hay un núcleo integrado en marcha, los elementos visuales de la app se ocultan y se paran (`_congelar_interfaz`), y se restauran al salir. Los servicios (sonido, logros, Discord, nube, mandos) siguen.
- La línea de diagnóstico añade las llamadas de dibujo por frame.

## Versión 29

- Menú de pausa corto (8 filas, sin desplazar): Continuar · Estados › · Captura y vídeo › · Imagen y formato › · Mandos y jugadores · Emulador › (opciones, disco, emulador instalado) · Reiniciar · Salir a Plaii. B vuelve a la fila de la que se vino.
- Mantener la cruceta, el stick o las flechas en la pausa repite el movimiento (0,35 s y luego cada 0,08 s). En «Imagen» y «Opciones», ◀▶ no se repite.
- Start en un juego de Inicio abre las mismas opciones que en Juegos (jugar desde un estado, nombre, carátula, BIOS…).
- PC · Steam, Epic y GOG se leen al arrancar y al cambiar ajustes. Antes no salían nunca: un sistema solo aparece si su índice tiene juegos, y el índice de las tiendas solo se llenaba al abrirlas.
- Botón Compartir del mando de Xbox: Windows no lo pasa a las apps. Mientras se juega, `CapturasSistema` mira Vídeos\Capturas y se lleva a la Galería del juego las fotos y los vídeos nuevos. Por defecto los mueve; en Ajustes → Juego se puede elegir copiar o no tocarlos. Carpeta propia en `rutas.capturas_windows`.

## Versión 30

- **Marcos e iconos de consola de iiDB** (`arte_plataforma.gd`): con la clave de iiDB de cada usuario se piden una vez el marco (`platform_border`) y el icono (`platform_icon`) de las consolas con juegos (`/resolve/platforms/batch` + `/assets/batch`, respetando 1 petición/s). Se guardan en `<biblioteca>/temas/iidb/`, no van en el zip, y se reintentan a la semana si no hay.
  - El marco va encima de las tarjetas cuadradas de juego y sustituye a la medalla.
  - Mandan los del usuario: `<biblioteca>/temas/marcos/<consola>.png` y `temas/sistemas/<consola>.png`.
  - Ajustes → Pantalla: «Marco de la consola…» e «Iconos y marcos de consola de iiDB».
- **Mi perfil** (clic en el avatar o Home → «Mi perfil»): foto (recortada a 256 px y guardada en la carpeta del perfil), nombre, color, RetroAchievements, clave de su API web, cuenta y clave de Steam, nube y cambiar de perfil. El avatar de arriba muestra la foto.
- **Trofeos con todo el historial de RetroAchievements**: con la clave de la API web se listan todos los juegos de la cuenta (`API_GetUserCompletionProgress`) y sus logros (`API_GetGameInfoAndUserProgress`), también los conseguidos fuera de Plaii. Caché de 1 h en el perfil.
  - En el juego se avisa de por qué no hay logros: sin cuenta en el perfil, consola sin logros, versión no reconocida o juego sin logros.
- **Botón Compartir de Xbox**: la foto de Windows se cambia por la imagen limpia del juego (como Select+R1) y se borra la de Windows; el vídeo se recorta a la imagen del juego si hay ffmpeg.
- **Galería**: se puede elegir con el ratón. Start/Y abre las opciones: ver, copiar al portapapeles (para pegar en otra app), mostrar en su carpeta, usar de fondo o de icono del juego, y borrar (a la papelera).
- **Biblioteca**: el juego elegido muestra sus 3 últimas capturas o vídeos (clic: Galería).
- **Dock**: burbujas de color con volumen y brillo, una por sección; la activa crece con aro blanco.

## Versión 31

- **Steam sin clave**: Plaii lee del Steam instalado en el equipo la cuenta (`config/loginusers.vdf`), las horas (`userdata/<cuenta>/config/localconfig.vdf`) y los logros (caché binaria `appcache/stats/UserGameStats*` y `UserGameStatsSchema*`, en formato KeyValues). Así Trofeos y «Mi perfil» funcionan sin configurar nada.
  - Los comprados sin instalar salen de la caché de biblioteca de Steam (`appcache/librarycache`), con el nombre de la tienda pública (`appdetails`, sin clave, 1 cada 1,6 s, guardado en `user://steam_nombres.json`).
  - La Web API sigue siendo opcional (para lo jugado en otros equipos).
- **Mandos nuevos de Antonio** (24 dibujos, `herramientas/mandos/mandos_clasicos.html`, ahora con `data-ctrl`): Neo Geo, Arcade, PS5 y PC (teclado y ratón) con dibujo propio, y mapa actualizado a los nuevos identificadores.
- **Esquema «PC (teclado y ratón)»** y `MandoPC`: en los juegos de Windows clásico (y en GOG si se activa en sus opciones), el mando hace de teclado y ratón.
  - Stick izquierdo = W A S D, stick derecho = ratón, cruceta = flechas.
  - El resto es editable sobre el dibujo del teclado.
  - La extensión envía las teclas con código físico (para juegos con DirectInput) y gana el botón lateral del ratón y F1–F12.
- **Botones desde la pausa del juego**: «Mandos ›» → «Botones de <consola>» abre el editor con el dibujo, ya en esa consola; se aplica al volver.

## Versión 32

- Teclado en pantalla: la cruceta y el stick por fin mueven por las teclas (con repetición). El teclado se marca «ocupado» para que LB/RB no cambien de sección, y eso hacía que la App no le pasara las direcciones; ahora las lee él.
- Inicio: ▲ desde el carrusel lleva al avatar (aro de color); A abre «Mi perfil». También desde Home → «Mi perfil».
- RetroAchievements: si no reconoce el juego, el aviso dice el hash MD5 del archivo para compararlo en la web (ficha del juego → «Supported Game Files»). Si lo reconoce pero el núcleo no deja leer su memoria, también se avisa. Todo queda en Ajustes → Diagnóstico → «Última partida integrada».

**Consolas modernas** (v58): PS4 (shadPS4; `ps4/<Juego>/[CUSA…/]eboot.bin`), Xbox (xemu; `.iso`/`.xiso`)
y Xbox 360 (Xenia Canary, solo Windows; `.iso`/`.xex`/`.zar`), las tres experimentales. PS5, Xbox One,
Xbox Series y Switch 2 son de **colección** (`"especial": "coleccion"`): cada juego es un `<Nombre>.plaii`
en su carpeta; vacío solo aparece (con su arte), y con `{"exe": "…"}` abre la versión de PC como Windows clásico.

**Repositorio de arte como fuente principal** (v59): además de cajas, iconos y logos, `banners/` (fondo
ancho del juego → `hero_plaii`, manda sobre libretro/iiDB) y `sonidos/<Juego>.ogg` (clip que suena una vez
cuando la selección se queda quieta en Inicio o Juegos, con la música atenuada; `ClipJuego`, se baja al
momento como `sonido_plaii.ogg`; Ajustes → Sonido lo apaga). Steam, Epic, GOG y Windows buscan en
`juegos/pc`. Orden: elegido a mano → repositorio → libretro → iiDB/SteamGridDB solo con clave.

**La cuenta lo lleva todo** (v60, decisión de Antonio del 2-12): además de `net.plaii.perfil`, la cuenta de
Plaii guarda en sus datos de cuenta `net.plaii.actividad` (historial; se suma el de todos los equipos),
`net.plaii.logros` (trofeos de RetroAchievements conocidos) y `net.plaii.secretos` (claves de servicios,
sesión de RetroAchievements y el permiso de refresco de Google Drive / Dropbox). Comprimidos (gzip + base64)
y troceados en `net.plaii.<bloque>.N` si pasan de 48 KB. En un equipo nuevo, entrar con el QR trae el perfil,
conecta la nube y baja las partidas guardadas sin más pasos. Matrix guarda los datos de cuenta sin cifrar
(los ve solo el dueño y los administradores del servidor).

**v62 (2-12):** música nueva: 8 pistas en `musica/*.mp3` (una por tema, para toda la app) + «Pianola»
(`Pianola`, piano generativo con tonalidad, progresiones, mano izquierda y melodía por frases; muestras propias
de `herramientas/generar_pianola.py`) + «Mi música» (lista del perfil `sonido.mi_musica` y la carpeta; cartel
con el título, `EtiquetasAudio` lee ID3/Vorbis). Fuera los temas por sección y el ambiente antiguo.
Clip de juego solo en la Biblioteca. Selector de carátula: repositorio de Plaii, libretro, iiDB/SteamGridDB si
hay clave y «Subir la tuya»; «banner» = banner del repositorio. Mandos dentro de Ajustes. Fuera de Ajustes las
claves de iiDB, SteamGridDB, GitHub y Steam Web API (la de RA web y la de Steam quedan opcionales en Mi perfil).
Descargas con progreso real (`ProgresoDescargas`: bytes, velocidad, lo que queda), «Instalar al cerrar» y estado
de Plaii. La versión va en `plaii/version_publica`: `application/config/version` queda fija en "1" porque Godot
la mete en el AppUserModelID de Windows (si cambia, el icono anclado no reconoce a Plaii).

**v63 (2-12):** intro nueva (diseño de Antonio, `intro_animada_de_plaii.html` pasado a `Intro`: letras que
saltan, puntos que botan y se posan, ondas, brillo y acorde; logo dibujado con trazos y centrado en cualquier
pantalla; sonido de `herramientas/generar_intro.py`). Icono de juego automático: lo elegido a mano (lo último)
→ caja del repositorio de Plaii → icono del repositorio → lo de antes. Tarjetas con marco: esquinas del
7,7 % (las del marco). Música por defecto: Breath of Glass.

**v64 (2-12) · fluidez:** `SteamLocal.raiz()` en caché (antes lanzaba `reg query` por cada imagen de Steam),
`cuenta_local()` solo si cambia el archivo; fondos de consola leídos en otro hilo (`CargaImagenes`,
`Emblemas.pedir_fondo`, con caché acotada) y a sangre con difuminado arriba en el selector; iconos y marcos de
consola a 512 px y precargados poco a poco; las secciones pesadas (Galería, Trofeos, Amigos, Descargas, Vídeo
y apps) se preparan 0,18 s después de llegar (pasar por encima con LB/RB no las rehace); puntos del fondo en una
textura; modo de bajo consumo en los menús y Plaii a 15 fps con un emulador externo delante.
