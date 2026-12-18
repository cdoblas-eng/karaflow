# Karaflow 0.2.1 · Mac con Apple Silicon

1. Conecta el Mac, el móvil y el televisor como en una sesión habitual. Para cantar con dos micrófonos, conecta la UMC204HD antes de arrancar.
2. Descomprime el ZIP completo y abre **Karaflow.command**. Se iniciará USDX y se abrirá el panel del anfitrión en el navegador. Si cierras el navegador, el panel sigue disponible en la dirección que imprime el lanzador.
3. En USDX entra en **Sing**, confirma los dos jugadores y pulsa **M** en el selector. Elige **Sala de espera** o **Mostrar QR de invitación**. Escanea el QR con el móvil en la misma Wi‑Fi.
4. En el móvil, busca por título o artista y pulsa **Filtros** para desplegar las opciones. El catálogo y la cola muestran hasta cinco canciones por página. Pide la versión deseada. El botón queda marcado **En cola** hasta que termine el turno. En el Mac, inicia el primero y activa **Iniciar el siguiente turno automáticamente** si quieres que la cola avance sola. Después de los marcadores, USDX pasa a la sala con música de fondo durante unos diez segundos antes del siguiente turno.
5. Cierra la ventana de USDX al terminar. El lanzador detendrá también el servicio. Ctrl+C en la terminal cierra la sesión.

El catálogo predeterminado es `~/Music/UltraStar Deluxe`. El lanzador prepara una copia para la sesión y utiliza un perfil aparte. Las peticiones se guardan en memoria durante esa sesión. Al iniciar otra sesión se crea un QR nuevo y la cola empieza vacía. La reproducción usa la salida de audio que esté configurada en macOS.

En la vista de invitados, **¿No encuentras tu canción? Sugiérela** permite enviar un título y un artista para la biblioteca. En el panel del Mac, abre **Revisar sugerencias** para ver cuántas veces se pidió cada tema y marcarlo como pendiente, para incorporar o descartado. Pulsa **Actualizar** si el panel ya estaba abierto. El registro sigue disponible al reiniciar y se guarda en `~/Library/Application Support/Karaflow/suggestions.sqlite3`. La clasificación sirve para planificar incorporaciones a la biblioteca.

Si el Mac está en una interfaz distinta de la Wi‑Fi habitual o usas otra biblioteca, puedes arrancar desde Terminal con opciones:

```sh
./Karaflow.command --songs "/ruta/a/canciones" --guest-address 192.168.1.145
```

Ejecuta `./Karaflow.command --help` para ver las opciones de dispositivo, prueba corta y acceso limitado al Mac. La prueba corta requiere FFmpeg. El uso normal necesita las herramientas de línea de comandos de Apple, con Python 3.9 o posterior y Swift para el QR. Si Swift falla, el panel conserva el enlace de texto. Usa la invitación solo en una red local de confianza.

Este paquete se preparó y verificó en el Mac M1. La aplicación está firmada localmente y el paquete carece de notarización. Se incluye el código fuente del motor con los cambios de Karaflow en `Fuentes.tar.gz`.
