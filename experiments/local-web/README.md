# Karaflow · Web local

## Servidor en Rust con Axum

El empaquetado compila `karaflow-web` con el `Cargo.lock` de `rust/` y lo incluye en el ZIP. `Karaflow.command` arranca USDX en el perfil aislado y supervisa el servidor. El servidor usa el mismo protocolo de socket local que la v0.2.1 y conserva el esquema SQLite de sugerencias. El panel del anfitrión escucha en loopback y el acceso de invitados usa la dirección privada de la Wi‑Fi.

En el móvil, la vista de invitados tiene dos pestañas para alternar entre el catálogo y la cola. Mantiene el buscador a la vista, filtros plegables, 20 canciones por página por defecto y selector de paginación para elegir otro tamaño. En pantallas anchas se muestran ambas secciones.

Desde la `0.3.5-dev`, **Abrir mando privado del anfitrión** en el panel del Mac muestra un QR y enlace privados de la sesión. En el móvil, el mando permite preparar y confirmar la configuración de dos jugadores de Sing, abrir la sala de espera y autorizar el inicio de la primera petición. El mando usa un puerto LAN y una credencial efímera independientes de los invitados. El acceso es por HTTP en la Wi‑Fi de confianza. El lanzador habilita el mando al anunciar invitados en la LAN. Para lanzarlo manualmente con Axum, añade `--remote-host` a `--guest-address`.

Desde la `0.3.6-dev`, la copia aislada de USDX incorpora interfaz oscura propia en el menú y la sala. A partir de `0.3.20-dev`–`0.3.31-dev`, tanto USDX como toda la web local (`style.css`, `guest.css` y `host-mobile.css`) adoptan la paleta **Solar Clash** (naranja solar y cian eléctrico sobre obsidiana) y la tipografía **Plus Jakarta Sans** servida en local (`.woff2` desde `http.rs` y `server.py`, sin dependencias externas). Los detalles completos de diseño, parches e idiomas están en [diseno-interfaz-solar-clash.md](../../docs/diseno-interfaz-solar-clash.md).

Durante una partida, el panel del anfitrión permite **Saltar y continuar** o **Cancelar**. El salto programa un único avance para la primera petición vigente, incluso si el anfitrión tiene desactivado el avance automático general. Los diez segundos empiezan cuando USDX ya está en la sala. Allí se muestran el número de segundos y la barra de progreso. Cancelar desde el panel o pulsar Escape en USDX cierra el turno y deja la cola en espera. La preferencia general de avance se conserva.

A partir de `0.3.3-dev`, con el avance automático activado, una petición que llega a la sala con la cola vacía inicia una cuenta atrás de tres segundos. También se admite una petición durante los marcadores de un turno finalizado o saltado, con una cuenta atrás de diez segundos a partir de la llegada a la sala. Si el turno anterior se canceló, el anfitrión puede reanudar la cola desde el panel.

Desde la `0.3.4-dev`, la sala de espera reproduce fragmentos aleatorios de hasta 15 segundos al 55 % del volumen de reproducción y muestra el título y el artista. Usa el punto de preescucha de la canción si existe y la mitad del tramo reproducible en los demás casos. USDX mantiene siempre música de fondo mientras la sala está abierta (con la cola vacía, con peticiones en espera o durante la cuenta atrás) y la detiene al salir de la sala o al comenzar un turno.

El anfitrión envía `POST /api/run/stop` con `instance`, `runId` y la acción `skip` o `cancel`. El adaptador valida la partida en el hilo del motor y conserva la primera causa de cierre. Axum espera el cierre de esa misma partida antes de programar cualquier avance. Reenviar la orden para una partida que ya cerró con esa causa confirma el cierre.

Para arrancar Axum contra un perfil aislado que ya esté activo:

```sh
cargo run --locked --manifest-path experiments/local-web/rust/Cargo.toml -- \
  /private/tmp/usdx-EJEMPLO --port 0 --guest-address "$(ipconfig getifaddr en0)" --guest-port 0
```

Para verificar la compatibilidad HTTP, compila el servidor y ejecuta la prueba con la IPv4 privada de la máquina. La prueba crea un motor simulado y una base SQLite temporal con el esquema de la versión anterior.

```sh
cargo build --locked --manifest-path experiments/local-web/rust/Cargo.toml
python3 -B experiments/local-web/test_axum.py \
  experiments/local-web/rust/target/debug/karaflow-web "$(ipconfig getifaddr en0)"
```

### Validación con móvil y televisor · 18-12-2026

En Karaflow `0.3.2-dev`, con Axum y la biblioteca real de 357 entradas en el Mac M1, se pidieron desde un móvil en la misma Wi‑Fi «El universo sobre mi» y «Sin ti no soy nada», ambas de Amaral. El anfitrión inició la primera y envió **Saltar y continuar**. El primer intento devolvió HTTP 409 y el reintento fue aceptado para la misma partida. USDX registró la partida 1 como `skipped`.

El usuario confirmó que vio la cuenta atrás de diez segundos en el televisor y que la segunda canción empezó. Axum registró «Sin ti no soy nada» como partida 2. El registro del motor sitúa el inicio de la segunda a 10,29 s de la apertura de la pista de fondo en la sala.

La partida 2 terminó con causa `natural`. Unos 5,7 s después de observar el cierre, USDX volvió a `ready` en la sala de espera. Se verificó una cola de cero turnos tanto en el panel del anfitrión como en la vista de invitados. La proyección de la sala estaba en línea y mostraba cero próximas canciones. El temporizador quedó inactivo.

## Referencia de la implementación Python de la v0.2.1

El servicio se ejecuta en un proceso separado y usa el protocolo privado del [adaptador de USDX](../local-control/README.md). Python 3.9 o posterior, HTML, CSS y JavaScript del navegador. Los recursos se sirven desde el propio proceso. El panel del anfitrión se limita a `127.0.0.1`. Los invitados tienen un acceso separado y opcional en la LAN.

## Biblioteca real en el Mac M1

El adaptador del catálogo se incluye al compilar la copia aislada. Desde la raíz del proyecto, en una terminal:

```sh
exe=$(sh experiments/local-control/build.sh /private/tmp/karaflow-usdx-e62ba9f control)
python3 -Bu experiments/local-control/control.py launch "$exe" \
  --songs "$HOME/Music/UltraStar Deluxe"
```

USDX lee la biblioteca directamente desde la carpeta indicada con `--songs`. La configuración se guarda en un perfil temporal aparte. En modo de catálogo real se usa CoreAudio. La configuración inicial asigna los canales 1 y 2 de la UMC204HD a los jugadores. Si usas otra entrada, indica su nombre con `--input-device`. Para pruebas sin altavoces ni micrófonos añade `--disk-audio`.

En una segunda terminal inicia el servidor con el directorio que imprime el lanzador y la IP privada del Mac. Después abre [el panel del anfitrión](http://127.0.0.1:8765/) en el Mac y escanea su QR desde el móvil.

```sh
python3 -Bu experiments/local-web/server.py /private/tmp/usdx-EJEMPLO \
  --guest-address 192.168.1.145 --guest-port 8766
```

Busca palabras del título y el artista, juntas o por separado. La búsqueda admite texto sin tildes, muestra 20 resultados por página por defecto y permite elegir otro tamaño de página desde el selector de paginación. Se puede combinar con los filtros de idioma y género. Las canciones sin género tienen su propia opción. Cuando varias entradas tienen el mismo título y artista, la lista muestra «Versión n de m» junto con Solo o Dúo y los metadatos disponibles. Cada botón añade a la cola la versión de su propio TXT. Para iniciar un turno, el anfitrión deja USDX en el selector con dos jugadores en modo normal. Si se pulsa F5, se regeneran los IDs del catálogo y las peticiones antiguas caducan. Para incluir cambios hechos en la biblioteca habitual, abre un perfil aislado nuevo con el lanzador.

## Arranque con las dos pistas sintéticas

Desde la raíz del proyecto, en una terminal, lanzar el USDX aislado con la entrada y salida sintéticas del hito 1. Sustituir la ruta por la de la copia correspondiente.

```sh
python3 -Bu experiments/local-control/control.py launch \
  '/private/tmp/karaflow-h1-e62/UltraStar Deluxe.app/Contents/MacOS/ultrastardx'
```

En USDX entrar en Sing, confirmar los dos jugadores y dejar el selector visible. El lanzador imprime el directorio de sesión. Usar esa ruta en otra terminal.

```sh
python3 -Bu experiments/local-web/server.py /private/tmp/usdx-EJEMPLO
```

Abrir [http://127.0.0.1:8765](http://127.0.0.1:8765) en el navegador del Mac. La página muestra las dos variantes de Gemelas. Pulsar Iniciar en una de ellas. Si la primera partida muestra el aviso de jugador sin micrófono, confirmarlo en USDX. La salida de audio de esta sesión se escribe a disco. Tras la partida, volver al selector desde las pantallas de resultados y clasificación. La siguiente variante se puede iniciar desde la misma página. Cerrar el servicio con Ctrl+C y el juego desde su ventana.

## Pedir canciones desde el móvil

Para activar invitados, sustituir el comando del servidor anterior por este. Cambiar la dirección por la IPv4 privada del Mac en la red compartida.

```sh
python3 -Bu experiments/local-web/server.py /private/tmp/usdx-EJEMPLO \
  --guest-address 192.168.1.145 --guest-port 8766
```

En el panel local del anfitrión, abre **Invitar al karaoke** y escanea el QR con la cámara del móvil conectado a la misma Wi‑Fi. También puedes compartir el enlace completo, incluido el fragmento después de `#`. Pulsa **Pedir** sobre una variante y comprueba que aparece en la cola. En el Mac, pulsa **Iniciar turno** cuando USDX esté en el selector. Al cerrar la partida en USDX, la siguiente petición queda en espera. Tras volver al selector, el anfitrión decide cuándo iniciarla.

El QR se genera una vez por sesión en el Mac con Swift y Core Image. Si no están disponibles, el enlace de texto sigue funcionando. La imagen se sirve solo en el panel local y caduca con la invitación. El puerto LAN solo sirve la página de invitados. Las órdenes de inicio y retirada requieren el panel en loopback. Usa el enlace en una red de confianza. El acceso de invitados es HTTP y caduca al cerrar el servicio. La cola y las peticiones deduplicadas se conservan únicamente en memoria. Se admiten hasta 24 turnos en cola, cuatro por invitado, 32 invitados y 128 peticiones distintas por sesión.



## Sala de espera en el televisor

Con una copia de USDX compilada con el adaptador actualizado y el servicio LAN en marcha, abre el menú del selector con **M**. Elige **Sala de espera** para ver las próximas cinco peticiones junto al QR, o **Mostrar QR de invitación** para ampliarlo. Pulsa **I** para cambiar de vista y **Escape** para volver al selector. En el móvil conectado a la misma Wi‑Fi, escanea el QR con la cámara y pide una canción. La sala se actualiza al recibir la cola del servicio.

Tras los resultados del modo normal, USDX vuelve a la sala si el servicio está activo. Mantiene los resultados durante unos cinco segundos y reproduce un fragmento aleatorio de la biblioteca a volumen reducido en la sala. Si el servicio se desconecta, la información de la pantalla caduca y se oculta el QR anterior.

## Sugerencias para ampliar la biblioteca

Desde la página de invitados puedes sugerir un título y un artista. El panel del anfitrión permite actualizar la lista, ver el número de peticiones y marcar cada tema como pendiente, para incorporar o descartado. La lista se guarda en `~/Library/Application Support/Karaflow/suggestions.sqlite3` y sobrevive al reinicio. Usa `--suggestions-db` para elegir otro archivo, por ejemplo durante una demostración.

Se agrupan título y artista ignorando espacios repetidos, mayúsculas y tildes. Cada invitación canjeada puede aportar una petición por tema en la sesión. Las sugerencias se guardan aparte de la cola de reproducción y requieren que el anfitrión añada por su cuenta el material que decida incorporar.

## Avance automático

Requiere recompilar la copia aislada con el adaptador actualizado. En el panel del Mac activa **Iniciar el siguiente turno automáticamente** y empieza el primer turno. Tras un final natural con peticiones pendientes, la web y USDX muestran una cuenta atrás de diez segundos desde que se abre la sala. El motor detiene la música de la sala antes de iniciar la siguiente canción. El servidor mantiene el temporizador con las páginas cerradas. Para detenerlo, desactiva la opción en el panel o cancela la partida desde USDX. El modo y la cola se reinician al cerrar el servicio.

## Comportamiento

- `GET /api/status` devuelve la instancia, la fase, la posición de la partida activa, el último cierre y los dos IDs vigentes. El panel consulta cada 750 ms y la vista de invitados cada 1,2 s. Con las pistas sintéticas, la respuesta lleva sus dos IDs. En modo real, anuncia la revisión y el total de canciones y el navegador pide resultados paginados a `GET /api/catalog`. F5 actualiza los IDs.
- `POST /api/start` admite solo JSON con `instance`, `requestId` y `songId`. El servidor verifica el Host y Origin del panel local. La aceptación del inicio y el estado de reproducción aparecen por separado. El cliente web puede reenviar la misma orden ante una respuesta incierta. El motor conserva el runId asignado e impide cambiar de variante con el mismo requestId.
- El servicio consulta el enlace del motor en serie y reutiliza la instantánea hasta 500 ms. Antes de iniciar un turno o aceptar una petición nueva, consulta el estado de nuevo. Al volver a abrir la página o reiniciar el servicio, se descarga el estado actual. No se repite ninguna orden automáticamente. Un cambio de sesión del motor obliga a seleccionar de nuevo.
- El secreto del motor se lee del archivo temporal y permanece del lado del servicio. El panel confía en procesos de la misma máquina. La escucha, las rutas de archivos y el catálogo están limitados a la prueba.
- Las peticiones se ordenan por llegada. Reenviar una petición con el mismo identificador recupera su turno. Una versión en espera o en reproducción aparece deshabilitada para los invitados y el servidor también rechaza repetir esa versión. En modo manual, cada turno requiere una acción del anfitrión. Si F5 invalida una petición, retírala desde el panel y vuelve a pedir la variante actual. Las puntuaciones en la web quedan para una entrega posterior.

## Pruebas

Para comprobar el avance automático en pocos segundos, añade `--short-fixtures` al comando `launch` de la sesión sintética. Las dos pistas duran tres segundos y se mantienen los marcadores unos cinco segundos y la sala espera diez segundos entre turnos automáticos. Tras vaciarse la cola, pide una canción nueva y confirma que arranca tras tres segundos y que la música de fondo sigue sonando hasta el inicio del turno. Evita la captura integrada de USDX durante esta comprobación, porque abre un aviso modal que bloquea los inicios.

```sh
python3 -B experiments/local-web/test_server.py -v
node --check experiments/local-web/app.js
node --check experiments/local-web/guest.js
node --check experiments/local-web/catalog.js
```

La prueba de integración utiliza puertos locales efímeros y dobles del protocolo USDX. Incluye acceso desde otro origen, validación de cuerpos, respuesta perdida tras aceptar un inicio, recuperación de estado al reiniciar el servicio y cambio de instancia del motor.

[Registro del hito 2](../../docs/milestones/02-servicio-web-local.md)
