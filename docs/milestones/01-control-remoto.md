# Hito 1 · Experimento mínimo de control local

**Validación concluida en Mac M1 · Windows UCRT64 fuera del alcance de este hito.** [Compilación y pruebas](../../experiments/local-control/README.md) · [ADR-001](../decisions/ADR-001-control-local.md) · [Referencia y protocolo](../research/00-baseline.md).

**Pregunta.** ¿Puede un cliente local elegir un TXT inequívoco, arrancarlo sin teclas, consultar el estado y observar un cierre único, sin perder el control local ni reiniciar USDX? Dos partidas consecutivas son la comprobación mínima de que el ciclo es reutilizable. Una ejecución aislada ya se aproxima a lo que hace `-song`.

## Hechos y límites

[SelectSong](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/UScreenSong.pas#L649-L665) abre la categoría y solo salta si el destino está visible. [StartSong](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/UScreenSong.pas#L4387-L4397) consume Interaction. [La vista](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/views/UScreenSingView.pas#L898-L925) y [Escape](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/controllers/UScreenSingController.pas#L546-L557) confluyen en Finish. [MainThreadExec](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/base/UMain.pas#L672-L684) existe, pero no devuelve el resultado del envío ni limita el trabajo por cuadro. **Hipótesis.** Será suficiente usar la pantalla de selección ya preparada, sin tocar audio, análisis ni el esquema de puntuaciones. No se presupone que funcione desde cualquier pantalla.

**Referencia obtenida en el hito 0.** El original ya repitió partidas locales en el M1. La prueba de disco SDL produjo 10.000 puntos con señal mono reasignada entre jugadores y también guardó una puntuación al cancelar tras la última nota. Reutilizar esos dos casos como controles. En particular, una cancelación tardía debe seguir identificándose como cancelación aunque se conserve el récord. El [registro](../research/00-baseline.md) detalla las limitaciones. Ninguna de estas comprobaciones ejercitó un adaptador.

## Diseño original del experimento

1. Partir de la compilación ARM64 verificada en el hito 0 y completar la referencia física pendiente con dos micrófonos y HDMI. Usar dos jugadores ya configurados, una pantalla, smNormal, OnSongClick=Sing y dos TXT propios con mismo artista y título y distintas notas o audios reconocibles. Sin filtros, listas, fiesta, medley ni diálogos. Medir tres pasadas de referencia con idénticos ajustes antes de comparar.
2. En una copia aparte, activar únicamente para prueba un trabajador con un único cliente en loopback autenticado con secreto efímero fuera de los mensajes públicos. Sin escucha LAN. Mensajes locales delimitados por línea, tamaño y cola limitados. Exponer solo dos IDs opacos de prueba, inicio por ID, consulta y un evento terminal. Asociar la orden a un requestId y cada ejecución aceptada a un runId. No desarrollar servicio web, cola, QR, roles, pausa remota, salto remoto ni exportación de resultados.
3. En [UMain.MainLoop](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/base/UMain.pas#L355-L369), después de recarga y antes de Draw, consumir como máximo una orden sin espera. Comparar con usar MainThreadExec solo como aviso agrupado. No introducir punteros de red en SDL. El trabajador mueve copias y nunca toca objetos Pascal del juego. Si se llena el buzón, devolver ocupado. Conservar el último cierre aunque el cliente deje de leer.
4. En [UScreenSong.SongSelectionKey y RestoreState](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/UScreenSong.pas#L552-L606) tomar como referencia la clave local por archivo. Mantener el mapa privado y caducarlo al recargar. Resolver contra CatSongs actual, descartar categorías, ID antiguo y pantalla inadecuada. Llamar a SelectSong, verificar Interaction y la variante antes de [parar previsualizaciones](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/UScreenSong.pas#L1487-L1508) y usar StartSong. Si no coincide, rechazar sin reproducir otra canción.
5. En [UScreenSingController.OnShowFinish](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/controllers/UScreenSingController.pas#L915-L953) diferenciar aceptación de reproducción observada mediante avance de posición. Reflejar pausa local en la consulta. Contemplar [SongError](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/controllers/UScreenSingController.pas#L958-L985). Capturar la causa de fin natural o cancelación en el punto de origen antes de converger en [Finish](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/controllers/UScreenSingController.pas#L1739-L1763). Una transición terminal por runId en el hilo principal, con resultado consultable si se pierde el evento. Ante fin forzado de causa desconocida, declararlo como tal. No deducirlo de SungToEnd.
6. Volver localmente desde resultados al selector y repetir con la otra variante sin reiniciar. El cliente solo solicita el inicio y observa. Comparar contra el original en el mismo equipo. No modificar URecord, UNote, UBeatTimer ni los backends multimedia.

## Criterios de aceptación

El estado se refiere únicamente al entorno indicado. Registrar SHA base, plataforma, tiempos monotónicos, estado, ID de orden, runId, causa, recuento de cierres y tiempos por cuadro. No registrar rutas ni datos de voz.

| Prueba | Criterio observable | Estado |
|---|---|---|
| Dos canales físicos | UMC204HD 1 → J1 y 2 → J2. Probar cada entrada por separado y luego ambas a la vez | Superada por separado y en dúo, también con inicio y cierre verificados por el cliente local |
| Sincronía HDMI con los altavoces del televisor | Medir el desfase entre la imagen y el sonido de la HISENSE | Medida en 8 pares. Adelanto de unos 100 ms en la grabación. Ajuste opcional |
| Sincronía HDMI con barra de sonido | Repetir la medida con la barra conectada | Mejora pendiente. Barra no disponible para esta pasada |
| A y B homónimas | Se oye la variante pedida, dos jugadores, mismo proceso, dos runId distintos y un cierre natural por cada uno | Superada con SDL de disco |
| Reintento y concurrencia | Repetir requestId devuelve la misma ejecución. Otro inicio durante carga o canto devuelve ocupado | Superada en un cliente |
| ID o estado inválido | Desconocido, recarga, diálogo y pantalla incorrecta no cambian la selección ni arrancan otra canción | Superada para los rechazos probados¹ |
| Fallo al abrir | Retirar el TXT tras catalogar en la copia de prueba. Error observable, sin estado reproduciendo ficticio ni doble cierre | Superada |
| Control local | P pausa y reanuda. Escape antes y después de la última nota identifica cancelación si se procesa primero | Superada |
| Carrera al final | Repetir Escape junto al fin del audio. Una transición terminal por runId, nunca dos aunque haya varias consultas | Superada en Mac M1 con audio sintético |
| Cliente lento o caído | Dejar de leer, saturar consultas y desconectar. Sigue el control local. Al reconectar se recupera estado o último cierre sin reiniciar | Superada |
| Regresión | Sin cortes nuevos ni pérdida de canal. Comparar p95 y máximo de tiempo por cuadro, desfase y puntos con entrada repetible. Investigar cualquier degradación reproducible antes de aceptar | Parcial, señal mono |
| Portabilidad | Repetir inicio, consulta, caída y cierre en Windows UCRT64 | Omitida por decisión del usuario |

¹ Se comprobaron los códigos de rechazo y la ausencia de arranque. No se midió el índice visual tras cada rechazo.

Un cierre lógico puede aparecer de nuevo en una consulta de recuperación. Contar transiciones por runId, no lecturas. Una comparación cantada a mano no demuestra igualdad de puntuación. Sin señal repetible, dejar esa conclusión pendiente.

**Reversión.** Cerrar cliente y copia experimental, comprobar que no queda puerto abierto, retirar la configuración temporal y volver al paquete original con su perfil intacto. Descartar solo la copia desechable al terminar la revisión. Comparar estado y SHA del clon de referencia.

**Decisión al terminar la prueba.** Continuar solo si selección, dos ciclos, cierre único y control local sobreviven al cliente bloqueado. Si el primer inicio requiere simular entrada, si la segunda partida conserva estado ajeno o si se degrada el audio, detenerse y revisar el ADR antes de añadir funciones.

## Ejecución y hechos observados

Base `UltraStar-Deluxe/USDX` en `e62ba9f02c9cc03883cbc741a1ff4620f4666f31`, macOS 27.2.1, Apple M1, ARM64, FPC 3.2.2. Se usaron clones temporales y perfiles separados. Se adelantó la prueba sintética porque faltaba el equipo físico. Dos jugadores en pantalla, entrada mono de 440 Hz solo para J1 y salida SDL a disco. Se confirmó localmente el aviso de jugador sin entrada. La navegación hasta el selector y la vuelta desde resultados fueron locales. El cliente inició las canciones sin simular teclas.

- [Parche de integración](../../experiments/local-control/usdx.patch). `UMain.MainLoop` llama a `LocalTick` entre recarga y dibujo. `UGraphic.ReloadSongsIfRequested` invalida los IDs. No se modificaron captura, análisis, reloj, mezcla ni guardado.
- [ULocalWire.pas](../../experiments/local-control/ULocalWire.pas). `TWorker.Serve` autentica una conexión en 127.0.0.1 y responde a status desde una copia. `TakeCommand` y `Publish` usan TryEnterCriticalSection. Un único hueco admite como máximo un inicio por cuadro. Se eligió esta lectura directa porque el bucle ya ofrece el punto de consumo y permite acotar el trabajo sin añadir eventos SDL. No se midió una segunda implementación con MainThreadExec.
- [ULocalControl.pas](../../experiments/local-control/ULocalControl.pas). `Ready` exige el selector preparado. `LocalReload` admite solo los dos TXT de prueba. `Start` resuelve la ruta privada en CatSongs, verifica Interaction tras SelectSong y llama a StartSong. `LocalPlaying` toma la posición inicial en onShowFinish. El avance observado distingue playing de loading.
- `LocalEnd` consume una sola vez el runId activo. Recibe cancelled de ParseInput, error de SongError o natural de Draw. Finish aporta unknown si aún queda una ejecución activa. La última causa se conserva en memoria. Un cierre del proceso puede impedir la entrega.

### Sesión funcional sin sonda de tiempos

Los tiempos son aproximados, en ms del reloj monotónico del cliente de cada prueba. Los identificadores de ejecución vuelven a empezar en cada proceso. A y B comparten artista y título. Se comprobó la frecuencia en la salida de disco.

| Orden | runId | Observación | Causa | Eventos recibidos |
|---|---:|---|---|---:|
| test1 | 1 | A, playing hacia 577, paused a posición 9.449, reanudación local y fin hacia 36.300. Tono de 440 Hz en dos tramos | natural | 1 |
| test2 | 2 | B, 660 Hz durante 11,9 s, fin hacia 19.800 | natural | 1 |
| test3 | 3 | A, cliente sin leer 8 s, reconexión en playing a 8.173, fin hacia 19.878 | natural | 1 |
| test4 | 4 | Escape hacia 3.484, sin nuevo récord | cancelled | 1 |
| test5 | 5 | Escape hacia 17.200, tras la última nota. Se guardaron 10.000 puntos | cancelled | 1 |
| test6 | 6 | TXT retirado después de indexar. Error hacia 137 sin pasar por playing | error | 1 |

[check.py](../../experiments/local-control/check.py) repitió cada inicio antes y después del cierre, comprobó el mismo runId y rechazó el cambio de variante con conflict. Una orden distinta durante la carga devolvió busy. Diez consultas y una reconexión tras el cierre no generaron duplicados. Se rechazaron el acceso sin autenticar, el secreto incorrecto, una línea excesiva, pause, el inicio desde el menú principal o con el menú M abierto y los IDs desconocidos o anteriores a F5.

J1 obtuvo 7.893 puntos en la partida con pausa larga y 10.000 en B y en la prueba de cliente lento. **Inferencia pendiente de comprobación.** La pausa pudo agotar la señal de entrada de 24 s durante la partida de 36 s. Se excluyó esa partida de la comparación sin pausa.

### Comparación instrumentada

Ambas copias recibieron la misma [sonda](../../experiments/local-control/measure.patch). La referencia carecía de adaptador. Tres pasadas de A sin pausa por proceso. Los valores corresponden al intervalo entre iteraciones de MainLoop en ScreenSing, sin transición pendiente. El tercer ensayo con adaptador incluyó la ráfaga de consultas y ocho segundos sin leer.

| Pasada | Intervalos referencia / control | p95 referencia / control (ms) | Máximo referencia / control (ms) | J1 en ambas |
|---|---:|---:|---:|---:|
| 1 | 1.154 / 1.155 | 17,648 / 17,602 | 18,194 / 18,250 | 10.000 |
| 2 | 1.155 / 1.155 | 17,627 / 17,610 | 18,340 / 18,041 | 10.000 |
| 3 | 1.152 / 1.155 | 17,701 / 17,570 | 20,088 / 18,577 | 10.000 |

En las tres pasadas con adaptador se identificaron 11,9 s continuos de 440 Hz en bloques de 100 ms. En una cuarta prueba separada, test4, el cliente dejó de leer durante 15 s. Escape funcionó durante ese intervalo. Al reconectar, status mostró el cierre 4 cancelled a los 15.159 ms y se recibieron cero eventos repetidos. La ráfaga fue un intento de escritura sin bloqueo, sin recuento de consultas efectivamente procesadas.

**Reversión comprobada.** La copia instrumentada salió con código 0. Desapareció el archivo de sesión y no quedó escucha en su puerto. El clon de referencia conservó el SHA y git status limpio. Los perfiles sintéticos y compilaciones quedan en almacenamiento temporal fuera del proyecto.

### Carrera entre Escape y el fin del audio

Tres partidas de A consecutivas en la misma copia aislada de la revisión `e62ba9f02c9cc03883cbc741a1ff4620f4666f31`, con audio SDL a disco. La sonda colocó un evento `SDL_KEYDOWN` en la cola interna y registró el cuadro en `UMain.MainLoop`, su lectura en `CheckEvents` y si `ULocalControl.LocalEnd` consumió el runId activo. El fin del audio corresponde a `TScreenSingController.FinishedMusic`, que consulta `AudioPlayback.Finished`. La prueba controla el orden dentro de SDL y no mide la latencia de un teclado físico. [Sonda](../../experiments/local-control/race.patch) · [Instrucciones](../../experiments/local-control/README.md)

| runId | Cuadro de cierre | Orden observado | Causa | Cierres en el motor / eventos recibidos |
|---:|---:|---|---|---:|
| 1 | 2219 | Escape a 17.937 ms de posición, con audio activo | cancelled | 1 / 1 |
| 2 | 4467 | A 17.960 ms, `FinishedMusic` ya era verdadero. `CheckEvents` atendió Escape en ese cuadro, antes de `Draw` | cancelled | 1 / 1 |
| 3 | 7501 | `Draw` cerró la partida. Se encoló Escape en el mismo cuadro y `CheckEvents` lo descartó en el 7502 porque había una transición de pantalla pendiente | natural | 1 / 1 |

En las tres partidas, `Finish` llamó después a `LocalEnd('unknown')` en el mismo cuadro. El adaptador ya había consumido el runId y conservó la primera causa. Cada cliente observó un solo `ended`, confirmó el mismo cierre con diez consultas y, tras reconectar, lo recuperó por `status` sin recibir otro evento. Los reintentos del mismo inicio devolvieron el runId original. [Comprobación de cuadros](../../experiments/local-control/race_check.py) · [Comprobación del cliente](../../experiments/local-control/check.py)

### Entradas físicas de la UMC204HD · 17-12-2026

La copia aislada con el parche del hito 1, basada en la misma revisión ARM64, abrió la UMC204HD por SDL CoreAudio como entrada de dos canales a 48 kHz, S16LE, con 1.024 muestras por callback. Se usó un perfil temporal con `Channel1[1]=1` y `Channel2[1]=2`. Se iniciaron localmente dos pistas con la misma guía de 220 Hz y se dejó conectado el micrófono que debía permanecer en silencio. El cliente de control quedó inactivo durante esta prueba. USDX analizó la voz en directo. El perfil guardó las puntuaciones.

| Entrada utilizada | J1 en pantalla | J2 en pantalla |
|---|---:|---:|
| Solo micrófono 1 | 655 | 0 |
| Solo micrófono 2 | 0 | 6.251 |

Se verificaron los dos totales de cada partida en la pantalla Song score y se cotejaron las puntuaciones positivas con SQLite. Ambas entradas puntuaron para su jugador asignado. El otro jugador se mantuvo a cero en cada pasada. El criterio era obtener puntos en el jugador esperado y cero en el otro. Las cifras de dos interpretaciones humanas no permiten comparar la ganancia ni medir la separación eléctrica.

### Dos voces simultáneas · 17-12-2026

El usuario confirmó que cantaron los dos a la vez tras pulsar Start en el juego. La copia aislada abrió la UMC204HD con el mismo mapa de canales, a 48 kHz por SDL CoreAudio. SQLite guardó **2.902 puntos para J1** y **5.626 para J2** en «Duo con control local». El registro del motor mostró una llamada a `TScreenSingController.Finish`.

El adaptador estaba habilitado. Después de la primera partida, el cliente consultó `status` y obtuvo `últimoRunId=0` y causa `-`, coherente con el inicio desde el juego.

**Repetición con el cliente activo.** El cliente inició la misma canción por ID opaco con la orden `start test1` y recibió `accepted 1`. Observó `loading`, `playing` y, a los 46,872 s de su reloj monotónico, un único `ended 1 natural`. Las diez consultas posteriores devolvieron el mismo cierre y la reconexión no repitió el evento. El reintento de la orden recuperó el mismo runId.

El registro de USDX confirmó la apertura de los dos canales de la UMC204HD a 48 kHz y una llamada a `TScreenSingController.Finish` en la repetición. SQLite añadió **1.920 puntos para J1** y **1.250 para J2**. La prueba confirma que ambos jugadores puntuaron en la misma partida iniciada por el cliente. No se midió el solapamiento de las voces ni la diafonía durante el dúo.

### Sincronía con el televisor · 17-12-2026

macOS detectó la HISENSE como pantalla principal duplicada, 3840 × 2160 con interfaz a 60 Hz, y como salida de audio predeterminada de dos canales a 48 kHz. macOS identificó el transporte de audio como DisplayPort. La conexión física indicada por el usuario es HDMI. Se preparó un perfil temporal de USDX con vídeo activado y una pista calibrada. Los comienzos de sus ocho destellos y pitidos coinciden en los archivos fuente con resolución de un fotograma de vídeo (60 fps). El comienzo del tono se verificó en el WAV y el de cada destello al decodificar el H.264. [Generador de la pista](../../experiments/local-control/hdmi_probe.py)

La medición requiere filmar el televisor y grabar el sonido de sus altavoces integrados con una misma cámara, en vídeo normal con audio, preferiblemente a 60 fps y sin editar. Para cada par completo se resta el tiempo del primer fotograma iluminado al del inicio del tono. Un valor positivo indica que el sonido llega después de la imagen. Se informarán la mediana, la dispersión y la resolución temporal de la grabación. La prueba estima el desfase del montaje completo durante la reproducción de vídeo en USDX. Medir la latencia de entrada del micrófono o atribuir una diferencia al adaptador requiere una comparación aparte.

**Resultado medido con los altavoces integrados.** En `IMG_4126.MOV`, los ocho pitidos se adelantaron al destello. La mediana de audio menos vídeo fue **−99 ms** y el intervalo observado fue de **−105 a −95 ms**. Equivale a unos seis fotogramas de la grabación. La persona que hizo la prueba los percibió sincronizados. La barra de sonido queda pendiente.

| Pulso | Inicio del pitido (s) | Primer fotograma iluminado (s) | Audio − vídeo (ms, redondeado) |
|---:|---:|---:|---:|
| 1 | 13,245 | 13,340 | −95 |
| 2 | 16,245 | 16,340 | −95 |
| 3 | 19,245 | 19,342 | −97 |
| 4 | 22,246 | 22,343 | −97 |
| 5 | 25,245 | 25,345 | −100 |
| 6 | 28,246 | 28,347 | −101 |
| 7 | 31,245 | 31,348 | −103 |
| 8 | 34,245 | 34,350 | −105 |

Se analizó localmente el MOV original, de aproximadamente 60 fotogramas/s, usando las marcas de tiempo de los fotogramas y la pista AAC estéreo de 48 kHz. El borde de vídeo se detectó por el aumento de luminancia dentro de la pantalla de la HISENSE. Dos zonas distintas de la pantalla dieron el mismo fotograma de inicio en los ocho destellos. Para el audio se midió la componente de 1 kHz con una ventana de 4 ms y un paso de 1 ms. Se tomó el primer cruce sostenido del 10 % del pico local, por encima de cinco veces el nivel de fondo. Cambiar el umbral del 4 % al 20 % del pico desplazó las detecciones hasta 2 ms.

La resolución de vídeo es de unos **16,7 ms por fotograma**. La cifra de −99 ms describe la grabación y está sujeta al sincronismo interno de la cámara y a la distancia del micrófono del móvil al televisor. El ensayo no separa el retardo de USDX del de la pantalla, la ruta de audio o la captura del móvil.

## Decisión provisional y siguientes pruebas

**Mantener el adaptador como experimento local.** La selección inequívoca, los dos ciclos, la causa única y el control local con el cliente bloqueado funcionaron en el M1. La muestra no muestra una degradación repetida del tiempo entre cuadros. Su tamaño y la salida a disco impiden extrapolar a latencia física, cortes breves o dos entradas independientes.

**Mejora pendiente y no bloqueante.** El usuario considera inapreciable el desfase en el televisor y da por suficiente el resultado para continuar. Se conserva la medición. Queda como mejora evaluar un ajuste si el desfase resulta perceptible en uso y repetir la medida cuando esté disponible la barra de sonido.

**Alcance de cierre.** La validación termina en Mac M1. La prueba en Windows UCRT64 se omite por decisión del usuario. La compatibilidad con Windows queda sin verificar y el transporte actual depende de Darwin.
