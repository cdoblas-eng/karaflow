# Karaflow 0.3.31-dev · Mac con Apple Silicon

1. Conecta el Mac, el móvil y el televisor como en una sesión habitual. Para cantar con dos micrófonos, conecta la UMC204HD antes de arrancar.
2. Descomprime el ZIP completo y abre **Karaflow.command**. Se iniciará USDX y se abrirá el panel del anfitrión en el navegador. Si cierras el navegador, el panel sigue disponible en la dirección que imprime el lanzador.
3. En el panel del Mac abre **Abrir mando privado del anfitrión** y escanea ese QR con tu móvil en la misma Wi‑Fi. Desde el mando pulsa **Preparar jugadores**, **Confirmar 2 jugadores** y **Abrir sala en la tele**. Los invitados escanean el QR que aparece en USDX. Cuando haya una petición, pulsa **Iniciar turno** desde el mando.
4. En el móvil, alterna entre **Buscar** y **Cola** desde la barra inferior. Busca por título o artista y pulsa **Filtros** para desplegar las opciones. Cada página muestra hasta cinco canciones. Pide la versión deseada. El botón queda marcado **En cola** hasta que termine el turno. En el Mac, inicia el primero y activa **Iniciar el siguiente turno automáticamente** si quieres que la cola avance sola. Después de los marcadores, USDX pasa a la sala. Si hay un siguiente turno programado, se muestra la cuenta atrás de diez segundos.
5. Cierra la ventana de USDX al terminar. El lanzador detendrá también el servicio. Ctrl+C en la terminal cierra la sesión.

El catálogo predeterminado es `~/Music/UltraStar Deluxe`. El lanzador prepara una copia para la sesión y utiliza un perfil aparte. Las peticiones se guardan en memoria durante esa sesión. Al iniciar otra sesión se crea un QR nuevo y la cola empieza vacía. La reproducción usa la salida de audio que esté configurada en macOS.

Karaflow admite una sesión por usuario de macOS. Si vuelves a abrir el lanzador, aparece un aviso para seguir usando la sesión abierta. Cierra la ventana de USDX o pulsa Ctrl+C en la terminal de esa sesión para iniciar otra.

Durante una partida, **Saltar y continuar** abre la sala después de los marcadores y, si hay una canción en espera, empieza ese turno tras diez segundos. La sala muestra los segundos y una barra de progreso. **Cancelar** cierra la partida y deja las peticiones en espera. La preferencia de avance automático se conserva para los siguientes turnos.

Con el avance automático activado, si la sala queda esperando peticiones, la primera canción nueva inicia la cuenta atrás de diez segundos. Al cancelar una partida, reanuda la cola desde el panel.

Con la sala abierta y la cola vacía, USDX encadena fragmentos aleatorios de hasta 15 segundos al 55 % del volumen de reproducción. Muestra el título y el artista de cada pista. Empieza por el punto de preescucha de la canción si está disponible y por la mitad en los demás casos. La música de fondo se detiene al recibir una petición.

El menú principal, la configuración de jugadores, la sala de espera, el diálogo de salida, Estadísticas, Ajustes (y sus subpaneles), Editor y Acerca de usan el diseño oscuro **Solar Clash** de KaraFlow (naranja solar y cian eléctrico sobre fondo ambiental obsidiana con la tipografía **Plus Jakarta Sans**). En Jugadores, haz clic en un retrato lateral o usa las flechas en **Avatar** para elegirlo y pulsa **Intro** o haz clic en **Confirmar**. Consulta los [créditos de los retratos](AVATARES.md). Por defecto el jugador 1 usa naranja y el jugador 2 cian. En la sala, el próximo turno y el temporizador aparecen en una tarjeta destacada junto al QR. La música de fondo se identifica en esa misma zona cuando la cola está vacía.

La interfaz arranca por defecto en español (con **Reproductor** en lugar de Jukebox) y se adapta dinámicamente al inglés si cambias el idioma en **Ajustes → Juego → Idioma**. La opción de **Temas** está desactivada en Ajustes para conservar la apariencia propia de KaraFlow.

Al cantar en modo normal con uno o dos jugadores en una pantalla, la letra tiene su propio panel de alto contraste. Cada jugador tiene una pista de notas y su puntuación en directo. En los duetos, cada voz tiene su letra. El título, el artista y el tiempo comparten una cabecera compacta. Las pistas se dibujan directamente sobre el vídeo y las puntuaciones aparecen a la derecha. La letra aparece sobre una franja oscura y compacta pegada al borde inferior. En los duetos, la franja distingue las dos voces. El marcador final presenta una barra vertical por jugador. Sus tres segmentos corresponden a notas, frases y notas doradas, con el total y la valoración junto al desglose. Las barras tienen extremos redondeados y los segmentos de puntos comparten el contorno. Las tarjetas y los controles usan esquinas redondeadas en Karaflow.

El tema Modern incluye iconos de mayor resolución para el selector, los atajos, el reproductor y un puntero personalizado en forma de micrófono neón (cian en reposo y naranja solar al pulsar). Las notas cantadas y las guías se distinguen por el relleno, y mantienen los colores de cada jugador.

En el modo Cantar, el selector del tema Modern usa la misma paleta oscura que la sala. **Buscar**, **Menú** y **Listas** se pueden abrir con un clic o con las teclas **J**, **M** y **P**. El fondo se aplica a la ruleta, la cuadrícula y la vista de lista. Los paneles de **Menú** y **Listas** usan el mismo fondo oscuro y marcan la opción seleccionada en naranja solar.

En la vista de invitados, **¿No encuentras tu canción? Sugiérela** permite enviar un título y un artista para la biblioteca. En el panel del Mac, abre **Revisar sugerencias** para ver cuántas veces se pidió cada tema y marcarlo como pendiente, para incorporar o descartado. Pulsa **Actualizar** si el panel ya estaba abierto. El registro sigue disponible al reiniciar y se guarda en `~/Library/Application Support/Karaflow/suggestions.sqlite3`. La clasificación sirve para planificar incorporaciones a la biblioteca.

Si el Mac está en una interfaz distinta de la Wi‑Fi habitual o usas otra biblioteca, puedes arrancar desde Terminal con opciones:

```sh
./Karaflow.command --songs "/ruta/a/canciones" --guest-address 192.168.1.145
```

Ejecuta `./Karaflow.command --help` para ver las opciones de dispositivo, prueba corta y acceso limitado al Mac. La prueba corta requiere FFmpeg. El lanzador necesita Python 3.9 o posterior. El paquete incluye el servidor Axum, que genera el QR de invitación. Usa la invitación solo en una red local de confianza.

Este paquete se preparó y verificó en el Mac M1. La aplicación está firmada localmente y el paquete carece de notarización. Se incluye el código fuente del motor con los cambios de Karaflow en `Fuentes.tar.gz`.
