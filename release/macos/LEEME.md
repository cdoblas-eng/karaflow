# KaraFlow 1.1.0 · Mac con Apple Silicon

1. Conecta el Mac, el móvil y el televisor como en una sesión habitual. Para cantar con dos micrófonos, conecta la UMC204HD antes de arrancar.
2. Descomprime el ZIP completo y abre **KaraFlow.app**, el icono de los micrófonos. Se abrirá directamente la pantalla principal del karaoke. Puedes mover **KaraFlow.app** a Aplicaciones. El motor y el servidor están dentro de la aplicación.
3. Escanea el QR **Menú anfitrión** de la pantalla principal de KaraFlow con tu móvil. En una sesión local, conecta el móvil a la misma Wi‑Fi. Con el mando privado por HTTPS, puedes usar los datos móviles u otra red. Desde el mando pulsa **Preparar jugadores**, **Confirmar 2 jugadores** y **Abrir sala en la tele**. Para abrir el panel completo en el navegador del Mac, haz clic en la tarjeta **Menú anfitrión** o selecciónala con las flechas y pulsa Intro. Los invitados usan el QR de la sala. Cuando haya una petición, pulsa **Iniciar turno** desde el mando.
4. En el móvil, alterna entre **Buscar** y **Cola** desde la barra inferior. Busca por título o artista y pulsa **Filtros** para desplegar las opciones. Cada página muestra 20 canciones por defecto (con selector para ver 20, 50 o 100 por página). Pide la versión deseada. El botón queda marcado **En cola** hasta que termine el turno. En el Mac, inicia el primero y activa **Iniciar el siguiente turno automáticamente** si quieres que la cola avance sola. Después de los marcadores, USDX pasa a la sala. Si hay un siguiente turno programado, se muestra la cuenta atrás.
5. Cierra la ventana de USDX al terminar. El lanzador detendrá también el servicio.

USDX lee las canciones directamente de `~/Music/UltraStar Deluxe` o de la carpeta indicada con `--songs`. La configuración de USDX se guarda en un perfil temporal aparte. Las peticiones se guardan en memoria durante esa sesión. Al iniciar otra sesión se crea un QR nuevo y la cola empieza vacía. La reproducción usa la salida de audio que esté configurada en macOS.

Karaflow admite una sesión por usuario de macOS. Cierra la ventana de USDX para iniciar otra sesión. Si arrancaste desde Terminal, también puedes pulsar Ctrl+C.

Durante una partida, **Saltar y continuar** abre la sala después de los marcadores y, si hay una canción en espera, empieza ese turno tras 15 segundos. La sala muestra los segundos y una barra de progreso. **Cancelar** cierra la partida y deja las peticiones en espera. La preferencia de avance automático se conserva para los siguientes turnos.

El panel del Mac y el mando privado pueden añadir canciones de la biblioteca a la cola y retirar las que están en espera. Durante un turno iniciado desde estos mandos puedes pausar, reanudar, detener o pasar a la siguiente canción. **Siguiente canción** programa el próximo turno aunque el avance automático esté desactivado.

La cola admite hasta 30 canciones. En el mando privado, usa **Subir** y **Bajar** para cambiar el orden de las canciones en espera.

Con el avance automático activado, si la sala queda esperando peticiones, la primera canción nueva inicia una cuenta atrás de tres segundos. Al cancelar una partida, reanuda la cola desde el panel.

Mientras la sala de espera está abierta, USDX encadena siempre fragmentos aleatorios al 55 % del volumen de reproducción: de hasta 30 segundos con la sala vacía y de hasta 15 segundos con peticiones en espera o durante la cuenta atrás. Una barra fija en la sala muestra el título y el artista de cada pista. Empieza por el punto de preescucha de la canción si está disponible y por la mitad en los demás casos. La música de fondo se detiene al salir de la sala o al comenzar un turno.

El menú principal, la configuración de jugadores, la sala de espera, el diálogo de salida, Estadísticas, Ajustes (y sus subpaneles), Editor y Acerca de usan el diseño oscuro **Solar Clash** de KaraFlow (naranja solar y cian eléctrico sobre fondo ambiental obsidiana con la tipografía **Plus Jakarta Sans**). En Jugadores, haz clic en un retrato lateral o usa las flechas en **Avatar** para elegirlo y pulsa **Intro** o haz clic en **Confirmar**. Consulta los [créditos de los retratos](AVATARES.md). Por defecto el jugador 1 usa naranja y el jugador 2 cian. En la sala, el próximo turno y el temporizador aparecen en una tarjeta destacada junto al QR. La sala también muestra el título y el artista del fragmento que está sonando.

La interfaz arranca por defecto en español (con **Reproductor** en lugar de Jukebox) y se adapta dinámicamente al inglés si cambias el idioma en **Ajustes → Juego → Idioma**. La opción de **Temas** está desactivada en Ajustes para conservar la apariencia propia de KaraFlow.

Al cantar en modo normal con uno o dos jugadores en una pantalla, la letra tiene su propio panel de alto contraste. Cada jugador tiene una pista de notas y su puntuación en directo. En los duetos, cada voz tiene su letra. El título, el artista, el tiempo y el QR para invitados comparten una cabecera compacta. Las pistas se dibujan directamente sobre el vídeo y las puntuaciones aparecen a la derecha. La letra aparece sobre una franja oscura y compacta pegada al borde inferior. En los duetos, la franja distingue las dos voces. El marcador final presenta una barra vertical por jugador. Sus tres segmentos corresponden a notas, frases y notas doradas, con el total y la valoración junto al desglose. Las barras tienen extremos redondeados y los segmentos de puntos comparten el contorno. Las tarjetas y los controles usan esquinas redondeadas en Karaflow.

El tema Modern incluye iconos de mayor resolución para el selector, los atajos, el reproductor y un puntero personalizado en forma de micrófono neón (cian en reposo y naranja solar al pulsar). Las notas cantadas y las guías se distinguen por el relleno, y mantienen los colores de cada jugador.

En el modo Cantar, el selector del tema Modern usa la misma paleta oscura que la sala. **Buscar**, **Menú** y **Listas** se pueden abrir con un clic o con las teclas **J**, **M** y **P**. El fondo se aplica a la ruleta, la cuadrícula y la vista de lista. Los paneles de **Menú** y **Listas** usan el mismo fondo oscuro y marcan la opción seleccionada en naranja solar.

En la vista de invitados, **¿No encuentras tu canción? Sugiérela** permite enviar un título y un artista para la biblioteca. En el panel del Mac, abre **Revisar sugerencias** para ver cuántas veces se pidió cada tema y marcarlo como pendiente, para incorporar o descartado. Pulsa **Actualizar** si el panel ya estaba abierto. El registro sigue disponible al reiniciar y se guarda en `~/Library/Application Support/Karaflow/suggestions.sqlite3`. La clasificación sirve para planificar incorporaciones a la biblioteca.

En el panel del Mac y en el mando móvil del anfitrión, **Añadir canciones** (o **Añadir canciones a la biblioteca**) busca y descarga paquetes Creative Commons del repositorio de UltraStar Deluxe y de los catálogos configurados. Para usar **UltraStar España**, abre su catálogo e inicia sesión en su web. Cuando termine la descarga en tu cliente BitTorrent, pulsa **Importar carpeta descargada** y selecciona la carpeta que contiene el TXT y su audio. Si el cliente ya guardó la canción en tu biblioteca, pulsa **Recargar biblioteca**. KaraFlow actualiza el catálogo cuando el motor puede hacerlo entre partidas y conserva los turnos de canciones que siguen presentes.

Si el Mac está en una interfaz distinta de la Wi‑Fi habitual o usas otra biblioteca, puedes arrancar desde Terminal con opciones:

```sh
"./KaraFlow.app/Contents/MacOS/karaflow" --songs "/ruta/a/canciones" --guest-address 192.168.1.145
```

Ejecuta `"./KaraFlow.app/Contents/MacOS/karaflow" --help` para ver las opciones de dispositivo, prueba corta y acceso limitado al Mac. La prueba corta requiere FFmpeg. El lanzador necesita Python 3.9 o posterior. El paquete incluye el servidor Axum, que genera el QR de invitación. Usa la invitación solo en una red local de confianza.

Para añadir un catálogo público de GitHub, pasa `--song-repository PROPIETARIO/REPOSITORIO@RAMA` una vez por repositorio. Cada canción debe tener su TXT y su audio en la misma carpeta del repositorio.

Para conectar automáticamente con un túnel ya configurado, guarda la clave SSH dedicada como `identity` y la configuración como `config.json` en `~/Library/Application Support/Karaflow/relay/`. Ejemplo para un servidor propio:

```json
{"public_guest_host": "karaoke.example.org", "relay_ssh": "usuario@servidor", "public_host_remote": true}
```

El lanzador usa estos ajustes al abrir la aplicación. Para omitirlos, usa `--host-only` o `--guest-address`. Si falta la configuración o la clave, el lanzador utiliza la red local.

En una sesión por Internet, comparte el enlace o el QR de invitados del panel. Los invitados pueden buscar en los repositorios y pulsar **Solicitar descarga**. Desde **Revisar sugerencias**, pulsa **Aprobar y descargar** para guardar la canción. El Mac debe seguir conectado y con KaraFlow abierto. El panel completo del anfitrión se abre en el Mac. Usa el QR **Menú anfitrión** para los controles móviles. Si al arrancar el servidor del túnel no está disponible, el lanzador cambia automáticamente a modo red local (Wi‑Fi) o solo en el Mac si no hay red local.

Este paquete se preparó y verificó en el Mac M1. La aplicación está firmada localmente y el paquete carece de notarización. Se incluye el código fuente del motor con los cambios de Karaflow en `Fuentes.tar.gz`.
