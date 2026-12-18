# Hito 2 · Servicio web local

**Cerrado · Karaflow 0.1.0 para Mac con Apple Silicon.** Parte del adaptador de la revisión `e62ba9f02c9cc03883cbc741a1ff4620f4666f31` validada en el hito 1. Los incrementos intermedios se conservan como registro de las pruebas. [ADR-001](../decisions/ADR-001-control-local.md) · [Hito 1](01-control-remoto.md) · [Arranque y uso](../../experiments/local-web/README.md) · [Primera versión](../releases/0.1.0.md)

## Primer incremento · Panel local

- El panel muestra las dos variantes de prueba, solicita el inicio por ID opaco, muestra el avance y recupera el último cierre. La navegación del juego antes y después de cantar sigue siendo local.
- El servicio HTTP se ejecuta en otro proceso. Python permite reutilizar el cliente del hito 1 y probar el ciclo sin instalar dependencias web. La página usa HTML, CSS y JavaScript servido localmente. La consulta cada 750 ms basta para este panel y deja SSE para cuando haya revisiones de sesión que distribuir.
- USDX conserva la autoridad sobre selección, reproducción y cierre. El servidor expone una proyección fija de las dos variantes sintéticas. La identidad pública de instancia se deriva del secreto efímero y permite descartar un inicio preparado para otro proceso. El secreto permanece fuera del navegador.
- La escucha del panel se limita a loopback. Valida Host, Origin, tamaño y formato de la orden. El alcance es un anfitrión en la misma máquina. La separación de roles y el acceso de invitados forman parte de una entrega posterior.
- El adaptador Pascal y el motor de la copia del hito 1 permanecieron intactos. Se ajustó el cliente Python para cerrar el socket si falla la autenticación y para identificar la instancia de USDX.

## Verificación

| Prueba | Resultado |
|---|---|
| HTTP con doble del motor | Superada. Se validaron límites, origen, Host, catálogo, reintento tras pérdida de respuesta, conflicto, recuperación del último cierre e invalidación al cambiar de instancia |
| Chromium y USDX aislado | Superada. Dos inicios web en el mismo proceso de USDX, cada uno con cierre natural |
| Reinicio del servidor durante el canto | Superada. El navegador volvió al mismo runId en reproducción, recuperó el cierre y permitió iniciar la segunda variante desde el selector |
| Arranque con salida real, LAN y móviles | Fuera de este incremento |

Las pruebas con el juego usan el perfil sintético del hito 1. La copia de verificación incorpora una sonda temporal de navegación que entra en Sing, confirma nombres o avisos y vuelve al selector desde los resultados. La sonda no inicia canciones dentro del selector. El clic de Chromium, la orden HTTP y la respuesta del adaptador recorren el mismo código que usa el panel de anfitrión.

La salida sintética identificó 440 Hz durante 11,9 s en la primera partida y 660 Hz durante 12,0 s en la segunda. Así se comprobó la selección de las dos variantes, que comparten título y artista.

Este primer incremento cubrió el panel de anfitrión. La extensión de invitados y LAN se describe en el apartado siguiente. El protocolo actual conserva solo el último cierre del proceso y no ofrece garantías de recuperación de un historial.

## Cola mínima en la red local

El servicio escucha por separado en la interfaz de invitados configurada y en loopback para el anfitrión. El panel del Mac muestra un enlace de invitación temporal cuando se activa la LAN. El navegador invitado canjea el enlace por una credencial propia y puede ver el catálogo, pedir un tema y consultar la cola. Las rutas de inicio y retirada devuelven 403 en el puerto de invitados. El acceso privado al motor continúa en loopback. La separación de permisos depende del listener que recibe la petición, además de la validación de Host y Origin.

La cola FIFO vive en memoria. Una repetición con el mismo identificador y contenido devuelve el turno original. Cambiar de variante con esa clave produce conflicto. Dos invitados pueden pedir el mismo tema y tener turnos distintos. El anfitrión debe iniciar explícitamente el primer turno. El adaptador devuelve un runId y el servicio conserva el turno hasta observar su cierre en la misma instancia. Una respuesta de inicio incierta queda asociada al turno y solo se reintenta por acción del anfitrión usando el mismo identificador. Al cambiar los IDs de catálogo, el anfitrión puede retirar las peticiones caducadas. La siguiente canción espera una nueva orden.

| Prueba | Resultado |
|---|---|
| Permisos de anfitrión e invitados | Superada. Se rechazaron el inicio directo, el inicio de turno y la retirada desde el acceso de invitados |
| Deduplicación, FIFO y catálogo caducado | Superada con doble del motor. El mismo invitado recuperó el turno, otro invitado obtuvo un turno distinto y el anfitrión no pudo saltarse el primero. Se retiró una petición invalidada por cambio de IDs |
| Vista de invitado por Wi‑Fi | Superada desde Chromium de 390 px en el Mac, vía la IP LAN. Se pidieron A y B, se recuperaron ambas tras recargar y los intentos de inicio devolvieron 403 |
| Dos turnos en USDX aislado | Superada. El anfitrión inició A y después B. El fin natural de A retiró ese turno y dejó B en espera. Tras el fin natural de B la cola quedó vacía. La salida a disco distinguió 440 Hz y 660 Hz |
| Teléfono físico en la Wi‑Fi | Superada. Se pidieron A y B desde el móvil, se recuperaron tras recargar y el anfitrión inició ambos turnos por separado |

La prueba real usó el binario aislado del primer incremento y su sonda temporal de navegación, sin cambios nuevos en el motor ni en el adaptador. El catálogo sigue limitado a las dos variantes sintéticas. La cola, el enlace y las credenciales se pierden al reiniciar el servicio. Se usa HTTP en la LAN de confianza y la escucha de invitados se activa de forma explícita. La persistencia y la renovación manual de invitados quedan pendientes.

### Prueba desde el móvil físico · 17-12-2026

El usuario abrió el enlace temporal desde su móvil conectado a la misma Wi‑Fi, pidió A y B y confirmó que ambas seguían visibles al recargar. El panel del anfitrión observó A seguida de B, con USDX en el selector y sin partida activa. Una petición de inicio de prueba al puerto de invitados devolvió HTTP 403.

El anfitrión inició A por separado y recibió runId 1. Al cierre natural de A, B permaneció en espera y el motor quedó sin partida activa. El anfitrión inició entonces B y recibió runId 2 en el mismo proceso. B terminó de forma natural y la cola quedó vacía. La salida sintética permitió verificar ambas variantes por frecuencia (440 Hz y 660 Hz). Se usó un perfil temporal y la sonda de navegación de la primera prueba web. El móvil solo participó como invitado y el enlace temporal no se guarda en la ficha.

### QR de invitación

El panel del anfitrión muestra un QR que codifica exactamente el enlace temporal existente, con la credencial en el fragmento. Se genera una vez por sesión mediante Swift y Core Image en el Mac. El servidor entrega la imagen PNG solo por loopback y con `Cache-Control: no-store`. El puerto LAN responde 404 para la imagen. Si el generador falla, el anfitrión conserva el enlace de texto. Al reiniciar el servicio cambia la URL de la imagen para que el panel abierto cargue el QR de la nueva sesión.

Se decodificó el PNG servido con Vision y se confirmó que su contenido coincidía byte a byte con el enlace actual. Pasaron las pruebas del servidor, incluida la separación de accesos y la invalidación de la URL de la imagen anterior.

**Escaneo físico superado · 17-12-2026.** El usuario escaneó el QR con la cámara del móvil conectado a la misma Wi‑Fi, vio las variantes A y B y pidió ambas. La API del panel del anfitrión confirmó la cola en ese orden, A (440 Hz) y B (660 Hz), con los dos turnos en espera. USDX seguía listo en el selector y sin partida activa.

**Ciclo de cola con las peticiones del QR.** El anfitrión inició A (runId 3) y USDX notificó su fin natural. Una consulta autenticada al mismo endpoint LAN que usa el móvil confirmó que A había desaparecido, que B era el único turno en espera y que no había partida activa. Se mantuvo ese estado durante la pausa de observación de diez segundos antes de que el anfitrión iniciara B (runId 4). B terminó de forma natural en el mismo proceso de USDX. La vista de invitados informó una cola vacía y ninguna partida activa.

### Biblioteca real y búsqueda · 17-12-2026

El lanzador clonó la carpeta musical en un perfil temporal de APFS. USDX catalogó 357 entradas, con 38 grupos que comparten exactamente título y artista. El adaptador publica una instantánea privada de metadatos desde los objetos que cargó USDX. La generación se renueva en F5. Cada TXT conserva su propio ID durante la generación y se resuelve en el hilo del motor. El trabajador transmite la instantánea autenticada por loopback. La web entrega páginas de hasta 24 resultados y filtra por palabras del título y el artista sin exigir tildes. Las variantes incluyen número cuando comparten título y artista, además de edición, Solo o Dúo y los demás metadatos disponibles. La web no recibe rutas, archivos ni letras.

En Chromium de 390 px, accediendo a la vista de invitados por la IP Wi‑Fi del Mac, se comprobaron paginación, búsqueda sin resultados y la consulta «vivo por ella marta sanchez». Las versiones Dúo y Solo se añadieron con IDs diferentes. El anfitrión inició cada versión y el estado de USDX confirmó el ID activo correspondiente. La sonda temporal canceló ambas después de observar la reproducción para acortar la prueba. F5 cambió la generación, marcó una petición anterior como caducada y permitió retirarla desde el panel.

Pasaron cinco pruebas de servidor, que cubren alcance de la búsqueda, límites, acceso de invitados, cola y QR. Este ensayo usó SDL a disco y una vista móvil emulada. Queda por repetir la búsqueda del catálogo real en un móvil físico y cantar partidas completas con micrófonos y televisor. El motor de referencia y la biblioteca habitual quedaron intactos. [Arranque con biblioteca real](../../experiments/local-web/README.md)


### Avance automático de la cola

El anfitrión puede activar **Iniciar el siguiente turno automáticamente**. El modo arranca desactivado y se mantiene durante la sesión web. El anfitrión inicia la primera canción. Si esta termina de forma natural con otro turno válido en espera, el servicio programa cinco segundos desde que observa la pantalla de resultados de USDX o el selector si el anfitrión ya volvió a él. El panel del anfitrión y la vista de invitados muestran la cuenta atrás. El televisor conserva la pantalla de resultados de USDX.

Al vencer el plazo, el servicio pide al adaptador que vuelva al selector desde los resultados del mismo runId. El adaptador usa la transición de pantalla de USDX en el hilo del motor. El servicio espera a que el selector esté listo y solicita el siguiente inicio con su ID opaco. El temporizador funciona en el servidor aunque se cierren las páginas. Un Escape, un fallo, una desconexión del motor mientras se espera, un ID caducado o desactivar el modo impiden el avance automático en ese turno. El acceso de invitados puede consultar la cuenta atrás. Solo el anfitrión puede cambiar el modo.

Se compilaron el motor aislado de producción y una copia de prueba en Mac M1. En la copia de prueba, una sonda solo preparó el selector inicial y cerró el aviso del segundo micrófono. El anfitrión inició únicamente A. El estado invitado mostró cinco segundos en resultados y luego B empezó automáticamente en el mismo proceso. Transcurrieron 6,819 s entre `Finish` de A y `OnShow` de B, incluidas las transiciones de USDX. No hubo consultas durante el tramo final de la cuenta atrás. B terminó de forma natural y la cola quedó vacía. Pasaron nueve pruebas del servicio, incluidas las de cancelación, cambio de catálogo, desactivación durante la cuenta atrás y rechazo del cambio de modo desde invitados. La sesión de biblioteca que ya estaba abierta se conservó con su petición en espera.

### Diseño previsto para la sala de espera

Mostrar en el televisor las próximas cinco peticiones en orden, con el título, el artista y la variante. Durante los resultados, podría mostrar también el siguiente turno y su cuenta atrás. Mantener la cola bajo la autoridad del servicio web y entregar a USDX solo una proyección de lectura. La primera prueba deberá verificar que, al cerrar una canción, desaparece de la lista del televisor y entra la sexta si existe, sin alterar los resultados ni introducir controles nuevos para los invitados.


### Sala de espera y QR en USDX

El menú del selector (`M`) ofrece **Sala de espera** y **Mostrar QR de invitación**. La sala muestra hasta cinco peticiones vigentes, con título, artista y variante. El turno en reproducción y las peticiones caducadas quedan fuera de la vista. La opción de QR abre una vista ampliada. `I` alterna entre las dos vistas y Escape vuelve al selector. Tras un final natural, si no queda cola, USDX conserva los resultados cinco segundos y abre la sala. El panel del anfitrión puede iniciar un turno desde la sala y los controles durante el canto quedan en la pantalla habitual.

El servicio web sigue siendo la autoridad de la cola y del QR. Proyecta los metadatos de presentación y el mismo PNG a través de archivos privados del perfil aislado. La instantánea se reemplaza de forma atómica y caduca en seis segundos si el servicio deja de publicarla. USDX lee esa proyección en la sala y en resultados, fuera del canto. El PNG del perfil queda fuera del catálogo y la vista de invitados mantiene sus permisos.

La copia ARM64 se compiló y se verificó la firma. Pasaron diez pruebas del servicio, incluida la proyección limitada a cinco peticiones y la caducidad de la instantánea. Se comprobó que la sesión de biblioteca real publica el mismo archivo QR que sirve el panel web. La primera prueba física reveló dos problemas. La opción de QR aparecía sin abrir su vista y, al conectar su acción, se conservaban fragmentos del selector sobre la imagen. Se corrigió la acción del menú y se añadió la limpieza de los búferes de color y profundidad al dibujar la sala.

**Escaneo y sala verificados en el Mac M1.** En la versión corregida, el usuario confirmó que el QR en USDX se veía limpio, lo escaneó desde su móvil en la misma Wi‑Fi y vio su petición al cambiar a la sala. El panel del anfitrión y la proyección nativa coincidieron en la primera canción en espera. La prueba física verificó una petición. El límite de cinco se comprobó con ocho turnos en una prueba automatizada.

### Avance y retorno a la sala con dos canciones reales

La primera sesión conservó el resultado `cancelled` de «Rolling In The Deep» y dejó «Vivo por ella» en espera. Para validar el camino de fin natural, se repitió la prueba en una nueva copia aislada con audio SDL a disco y las mismas versiones, localizadas por título, artista y variante. La cola de la sesión anterior se conservó. El anfitrión inició únicamente «Rolling In The Deep» (runId 1) y dejó habilitado el avance automático.

| Comprobación | Resultado |
|---|---|
| Fin natural de «Rolling In The Deep» | Superada. Se observó el estado de resultados y la cuenta de 5 a 0 |
| Inicio de «Vivo por ella» | Superada. Comenzó con runId 2 sin otra orden del anfitrión, 6,936 s después de `Finish` de A, incluidas las transiciones del motor |
| Retorno a la sala al vaciarse la cola | Superada. «Vivo por ella» terminó de forma natural. A los 5,868 s, el motor registró que estaba dibujando la sala estable. La captura generada por USDX muestra «Todavía no hay peticiones» y un QR que se decodificó y coincidió con el de la sesión |
| Disponibilidad anunciada por el adaptador al volver | Resuelta en la prueba corta. El `unavailable` de la primera pasada se debió al diálogo abierto por la propia captura de verificación |

La sonda de prueba preparó la sala inicial y capturó un fotograma al volver. El cierre, el avance y el regreso se ejecutaron con la lógica normal de la copia aislada. La prueba reprodujo las dos pistas completas con audio a disco y no midió voces ni desfase físico.


### Regresión corta · Disponibilidad al volver a la sala

La captura que hizo la sonda de la prueba real llamó a `TDisplay.SaveScreenShot`. Esa rutina muestra el diálogo modal «Screenshot saved» mediante `ScreenPopupInfo`. El adaptador publica `unavailable` mientras haya un modal abierto. La observación del usuario permitió atribuir el estado a la captura de la prueba.

Se añadió `--short-fixtures` al lanzador para generar dos canciones sin contenido real de tres segundos cada una. La prueba independiente del Mac M1 usó SDL a disco y una sonda de solo lectura para observar la sala, sin abrir el diálogo de captura durante el recorrido principal. A terminó de forma natural, B empezó automáticamente tras la cuenta atrás y los resultados de B dieron paso a la sala nativa con la cola vacía y el estado `ready`. Se pidió un nuevo turno y se inició desde la sala como runId 3, sin volver manualmente al selector.

Como control separado, tras volver de la tercera partida se activó deliberadamente la captura. El estado cambió de `ready` a `unavailable` al abrirse el diálogo. Se conserva el bloqueo de inicios durante los avisos modales.

## Comportamiento de la versión 0.1.0

- El catálogo móvil combina la búsqueda por título o artista con filtros de idioma y género. En la biblioteca del Mac, las 357 entradas tenían idioma y 226 tenían género. Las 131 restantes aparecen bajo «Sin género indicado». Los filtros usan los metadatos de `TSong` publicados por `ULocalControl.pas` y normalizados por `catalog.py`.
- La web adapta el catálogo y la cola al ancho disponible. Una versión en espera o en reproducción aparece deshabilitada. `Room.enqueue` rechaza la misma versión aunque llegue desde otro móvil. Las versiones distintas de un mismo título mantienen su propia identidad.
- Con el servicio activo, los marcadores se muestran unos cinco segundos. `ULocalLobby.pas` abre después la sala y reproduce hasta diez segundos de una pista aleatoria de la biblioteca al 20 % del volumen de reproducción. La pista se detiene al salir de la sala o al empezar una partida. La sala sigue mostrando el QR y las próximas cinco peticiones.
- Con el avance automático activado y una petición válida en espera, el servicio inicia la siguiente tras diez segundos en la sala. Con la cola vacía o con el avance desactivado, la sala queda visible y la música termina. El anfitrión mantiene el inicio manual.

En la prueba nativa del Mac M1, dos pistas sintéticas de tres segundos recorrieron el cierre natural y los marcadores. B arrancó 10,27 s después de que apareciera el diez en la cuenta atrás de la sala. Al terminar B, USDX volvió a la sala con la cola vacía. La salida SDL a disco distinguió la música de la sala y las dos partidas por frecuencia. En una segunda prueba, B seguía en espera tras los diez segundos con el avance automático desactivado. Pasaron las diez pruebas del servicio.

La prueba del paquete y de la interfaz web se describe en la ficha de la versión. Queda pendiente repetir el recorrido de esta compilación en un teléfono físico y con la salida de audio del equipo de karaoke. El escaneo desde un teléfono físico de la misma red ya se verificó en el incremento anterior. La medición con barra de sonido sigue como posible mejora y la prueba de Windows se omitió por decisión del usuario.
