# Control local de USDX · Experimento para Mac M1

El parche corresponde exclusivamente a `UltraStar-Deluxe/USDX` en `e62ba9f02c9cc03883cbc741a1ff4620f4666f31`. Requiere el entorno descrito en la [referencia](../../docs/research/00-baseline.md), Python 3.9 o posterior y FFmpeg. No instala nada en Aplicaciones. Cada construcción usa un clon temporal y cada lanzamiento genera un HOME privado con dos temas sintéticos. El controlador de disco de SDL sustituye entrada y salida. No sonará por los altavoces.

Desde esta carpeta, en la primera terminal, ejecutar lo siguiente. El argumento de build.sh es la ruta de un clon que contenga la revisión.

```sh
exe=$(sh build.sh /private/tmp/karaflow-usdx-e62ba9f control)
test -x "$exe" && python3 -B control.py launch "$exe"
```

El lanzador imprime el directorio de sesión. En la segunda terminal, asignarlo a `R`. Esperar a que aparezca el menú. Entrar localmente en Sing, confirmar los dos jugadores y dejar el selector visible. Una vez en el selector no pulsar Intro para iniciar. El inicio lo realiza el cliente.

```sh
R=/private/tmp/usdx-EJEMPLO
python3 -B control.py status "$R"
```

El orden de la respuesta es tiempo monotónico del cliente en ms, `state fase runId songId posiciónMs últimoRunId causa idA idB`. La posición musical puede ser negativa durante la cuenta atrás. Copiar el penúltimo identificador para A o el último para B. Ambos se regeneran con F5. Los títulos coinciden. El audio de A es de 440 Hz y el de B de 660 Hz.

```sh
python3 -B control.py start "$R" turno1 ID_DE_A
# Tras el cierre, volver localmente al selector desde resultados y clasificación.
python3 -B control.py start "$R" turno2 ID_DE_B
```

Cada inicio aceptado sigue consultando hasta el cierre. Cerrar el aviso de jugador sin micrófono si aparece. P y Escape son controles del juego. Para desconectar el cliente usar Ctrl+C en su terminal. Consultar con status o seguir hasta el próximo evento con `python3 -B control.py watch "$R"`. Solo se atiende una conexión a la vez. Cerrar USDX normalmente al terminar. El lanzador borra el secreto de sesión. La salida PCM crece unos 10 MiB por minuto, por lo que conviene cerrar la aplicación tras la prueba.

## Límites del protocolo

La única escucha es TCP IPv4 sobre 127.0.0.1 en puerto efímero. El lanzador pasa el descriptor y el secreto de 256 bits al hijo. El archivo `session` tiene modo 0600 dentro de un directorio 0700. No compartirlo. Sin estas variables el adaptador permanece inactivo. No protege frente a procesos con los permisos de la misma cuenta. El transporte usa SO_NOSIGPIPE de Darwin y descriptores POSIX. Esta versión solo está preparada para macOS.

Líneas ASCII de hasta 160 bytes antes de LF. El primer mensaje debe ser `auth <secreto>`. Se responde `ok 1` o se cierra. Los verbos posteriores son `status` y `start <requestId> <songId>`. Claves de 1 a 48 caracteres alfanuméricos, guion o guion bajo. Se limita la lectura a un bloque de 256 bytes más la línea parcial. Un cliente que deje de leer puede perder la conexión cuando se atasque la escritura. Solo hay una petición de inicio en tránsito. La presión adicional queda en TCP, sin cola creciente en USDX.

- `accepted N` significa transición solicitada. El cliente observa `loading`, `playing` al avanzar el reloj o `paused`. Fuera de una partida controlada se informa de la disponibilidad del selector mediante `ready` o `unavailable`. Una partida iniciada a mano no recibe runId.
- El mismo requestId con el mismo ID recupera N. Cambiar la canción devuelve `conflict`. Otro inicio mientras se canta devuelve `busy`. Se rechazan identificadores caducados y estados incompatibles. Al alcanzar 64 inicios se devuelve `limit` hasta reiniciar, conservando el historial de reintentos.
- El cliente conectado recibe `ended N natural|cancelled|error|unknown`. La última causa se conserva en status. No se repiten eventos al reconectar. No hay garantía de entrega al cerrar el proceso o perder la conexión.
- En modo de catálogo real, `reload` devuelve `reload-queued 0` si la recarga puede ejecutarse desde el menú principal, el selector normal o la sala. El motor publica una revisión nueva al terminar y conserva el ID de cada variante que mantiene la misma ruta de TXT. El servidor espera si hay una partida o un avance automático pendiente. El modo de prueba con dos pistas conserva el comportamiento anterior de F5.

## Repetición de las pruebas

Ejecutar cada caso con `python3 -Bu check.py "$R" CASO`, sin optimización de Python. El cliente termina con PASS si se cumplen las aserciones. Usar una única terminal de cliente. Entre partidas, avanzar localmente por resultados y clasificación hasta que status indique ready.

1. Ejecutar `menu` en la pantalla principal. Comprueba autenticación, longitud, orden no admitida e inicio fuera del selector. Guarda un ID para la prueba siguiente.
2. En el selector pulsar F5 y esperar a que termine la recarga. Ejecutar `reload`. Abrir el menú con M, ejecutar `blocked` y salir del menú con Escape.
3. Ejecutar `a` y después `b`. Para probar la pausa, pulsar P dos veces con varios segundos de separación en A y observar paused y playing. El primer aviso por falta de una segunda entrada puede requerir Intro. Para medir rendimiento, evitar las pausas.
4. Probar `slow` sin intervenir. El cliente intenta enviar 100.000 consultas sin bloquear, deja de leer ocho segundos y reconecta. El número efectivo depende de TCP. Con `lost`, pulsar Escape durante el canto antes de 15 segundos. Al reconectar debe constar cancelled sin recibir un evento antiguo.
5. Ejecutar `cancel` dos veces. Pulsar Escape primero hacia los 4 s y en la segunda partida hacia los 17 s, tras la última nota. Para `error` retirar temporalmente solo el TXT sintético ya indexado, sin recargar. Cerrar el aviso local al terminar.

```sh
(
  set -e
  txt="$R/Music/UltraStar Deluxe/a/a.txt"
  test -f "$txt" && test ! -e "$txt.off" || exit 1
  mv "$txt" "$txt.off"
  trap 'mv "$txt.off" "$txt"' EXIT
  python3 -Bu check.py "$R" error
)
python3 -B audio_check.py "$R"
```

El análisis de salida cuenta cruces por cero en bloques de 100 ms del canal izquierdo a 44,1 kHz, S16LE estéreo. Reconoce 440 y 660 Hz con margen de 10 Hz. El valor -1 indica un bloque no clasificado, frecuente en los bordes. Se omite el silencio.

## Comparación de tiempos

Usar la misma revisión para ambas copias. Sustituir BASE por el clon de referencia. Cerrar la primera aplicación antes de lanzar la siguiente y anotar el directorio de cada sesión.

```sh
ref=$(sh build.sh BASE baseline measure) && python3 -B control.py baseline "$ref"
exp=$(sh build.sh BASE control measure) && python3 -B control.py launch "$exp"
```

En la referencia iniciar A tres veces desde el selector con Intro. Verificar los 440 Hz en la salida. En la copia con control ejecutar los casos a, a y slow. Para cada directorio ejecutar `python3 -B frames.py "$R"` después de volver a resultados. La sonda opcional [measure.patch](measure.patch) almacena hasta 16.384 instantes del bucle con SDL_GetPerformanceCounter y vuelca los intervalos al salir de la pantalla de canto. El percentil usa el rango superior entero. La [ficha del hito](../../docs/milestones/01-control-remoto.md) recoge los resultados y límites.

## Carrera entre Escape y el fin del audio

```sh
exe=$(sh build.sh /private/tmp/karaflow-usdx-e62ba9f control race)
test -x "$exe" && KARAFLOW_RACE=1 python3 -B control.py launch "$exe"
```

En un proceso nuevo, ir al selector y ejecutar `python3 -Bu check.py "$R" race` tres veces, regresando al selector entre partidas. Confirmar con Intro el aviso inicial por la segunda entrada si aparece. Durante cada canción, la sonda de prueba encola Escape mediante SDL. La primera pasada lo hace cerca del final con el audio activo. La segunda lo hace cuando `FinishedMusic` ya es verdadero antes de `CheckEvents`. La tercera lo hace justo después de `Draw`, en el cuadro que registró el cierre natural.

Ejecutar `python3 -B race_check.py "$R"` al terminar. Comprueba el orden y el cuadro de la tecla y del cierre, y cuenta las llamadas a `LocalEnd` que consumen un runId activo. Cada ejecución de `check.py` exige también un solo `ended` y verifica la causa en las consultas y tras reconectar. Si el audio termina entre la comprobación de la sonda y el dibujo en la segunda pasada, repetir la serie en un proceso nuevo. El comprobador exige que esa pasada haya observado el audio terminado antes de encolar Escape.

El modo `race` aplica solo [race.patch](race.patch). La sonda requiere `KARAFLOW_RACE=1` y utiliza la cola SDL interna del binario de prueba. El lanzador y el protocolo local siguen siendo los mismos.

## Parches y personalización visual de KaraFlow

`build.sh` (modo `control`) y `release/macos/package.sh` aplican sobre la revisión `e62ba9f02c9cc03883cbc741a1ff4620f4666f31` de USDX los parches `usdx.patch`, `brand.patch`, `lobby.patch`, `stage.patch`, `selector.patch`, `selector-menu.patch`, `players.patch`, `panels.patch` y `options-sub.patch`, copian `ULocal*.pas` y los recursos de `art/`, y ejecutan `brand-assets.py` (marca KaraFlow, fuente `Plus Jakarta Sans` con *fallback* a Noto en `fonts.ini` y ajustes de `Modern.ini`). La arquitectura visual Solar Clash, la gestión bilingüe (`LocalText` con idioma inicial `Spanish` en `control.py`) y los detalles de cada panel están documentados en [diseno-interfaz-solar-clash.md](../../docs/diseno-interfaz-solar-clash.md).
