# Karaoke en red local · Hito 0 — Investigación de arquitectura

**Estado** · Encargo de investigación pendiente de ejecutar  
**Punto de partida** · [UltraStar Deluxe (USDX)](https://github.com/UltraStar-Deluxe/USDX)  
**Decisión que debe resolver el hito** · ¿Qué intervención mínima permite controlar una partida desde el móvil sin comprometer el audio ni complicar las actualizaciones de USDX?

## 1. Contexto y objetivo

Proyecto personal de un desarrollador backend con experiencia en Java que quiere experimentar con otros lenguajes y practicar diseño de arquitectura. El propietario definirá el producto, revisará decisiones y probará el resultado en casa. Los agentes de IA se encargarán de programar, documentar y ejecutar pruebas. Object Pascal es una opción válida. Evitar Java es una preferencia expresa. Rust es una posibilidad por evaluar.

La experiencia deseada es sencilla. Dos personas cantan frente a la televisión mientras los demás escanean un QR, buscan canciones en su móvil y añaden peticiones a la cola. La reproducción continúa sin interrupciones. Al terminar, aparecen las puntuaciones y el anfitrión puede iniciar la siguiente canción. La sesión debe funcionar en la red local sin depender de internet ni exigir una aplicación móvil.

Melody Mania inspira la gestión desde el móvil y la edición asistida por IA. WorldParty sirve de referencia para los modos de fiesta. El proyecto tendrá identidad visual propia. Se quiere conservar la biblioteca UltraStar existente y estudiar si compensa reutilizar el motor de USDX mediante un fork pequeño y mantenible.

### Entorno previsto

| Equipo | Uso previsto | Qué hay que validar |
| --- | --- | --- |
| MacBook M1 con macOS y televisor por HDMI | Ejecutar el karaoke y alojar la sesión local | Compilación ARM64, permisos de audio, sincronización con el televisor |
| Behringer UMC204HD y dos micrófonos | Puntuar a cada cantante por separado | Asignación de canales 1 y 2, monitorización y latencia |
| Windows, Ryzen 7 5800X, Radeon RX 7800 XT, 32 GB de RAM | Segunda plataforma y posible procesamiento de canciones por lotes | Compilación y compatibilidad real de cada modelo con la GPU |
| Móviles de invitados | Navegador en la misma red wifi | Acceso por QR, reconexión y peticiones simultáneas |

Los móviles actuarán inicialmente como mandos. Usarlos como micrófonos queda fuera del primer producto. Mantener el audio y la puntuación en el equipo reproductor. La red transportará órdenes y estados.

## 2. Alcance del hito 0

Investigar el repositorio original antes de elegir tecnologías o crear un fork remoto. Trabajar sobre una copia local limpia e identificar la revisión exacta. Se permiten compilaciones y pruebas del programa original en un entorno aislado. Los únicos cambios que deben conservarse son documentos de investigación.

Quedan fuera la implementación de servidores, los cambios de interfaz, el desarrollo de IA y la refactorización del motor. No publicar repositorios ni enviar canciones a servicios externos.

### 2.1. Establecer una referencia reproducible

- [ ] Leer las instrucciones del repositorio, la documentación de compilación y los flujos de integración continua. Registrar URL, etiqueta o rama, SHA, sistema y arquitectura.
- [ ] Identificar compilador, bibliotecas multimedia, gestor de dependencias, recursos y pasos de empaquetado. Distinguir lo necesario para desarrollar de lo necesario para ejecutar.
- [ ] Intentar compilar y arrancar en el M1 si está disponible. Guardar comandos, versiones y resultado. Para Windows, contrastar las instrucciones con la integración continua y ejecutar solo si se dispone del entorno.
- [ ] Localizar pruebas existentes. Preparar una prueba manual con una canción propia o de demostración. Registrar selección, inicio, pausa, reanudación, fin y puntuación.
- [ ] Revisar la licencia del código, las dependencias y los recursos. Documentar qué habría que comprobar antes de distribuir un fork o sus binarios, citando los archivos relevantes.

### 2.2. Seguir una partida en el código

Para cada recorrido, indicar archivo, unidad, clase o rutina, quién la invoca, qué estado modifica y en qué hilo se ejecuta. Enlazar las líneas usando el SHA estudiado. Si un comportamiento se deduce por lectura, marcarlo como inferencia.

| Recorrido | Pregunta que debe contestar el informe |
| --- | --- |
| Arranque → menú | ¿Dónde se inicializan las dependencias y quién procesa los eventos? |
| Escaneo → catálogo → selección | ¿Cómo se interpreta el TXT y cómo se resuelven audio, vídeo, portadas, dúos y variantes de una canción? ¿Existe un identificador estable? |
| Selección → partida | ¿Se puede elegir una canción e iniciar la partida sin simular teclas ni depender de la pantalla visible? |
| Reproducción → letras y notas | ¿Qué reloj gobierna la sincronización? ¿Cómo se gestionan pausa, reanudación y desfases? |
| Micrófono → puntuación | ¿Dónde se asignan canales, se detecta el tono y se compara con las notas? ¿Qué operaciones son sensibles a la latencia? |
| Fin o cancelación → resultados | ¿Cómo se distingue una canción completada de una omitida? ¿Cuándo están disponibles las puntuaciones? |

Dibujar un diagrama de componentes y una secuencia desde la selección hasta los resultados. Señalar dependencias de interfaz, estado global y puntos donde una orden externa podría bloquear el bucle principal.

### 2.3. Buscar mecanismos de integración existentes

Revisar parámetros de lanzamiento, listas de reproducción, eventos internos, extensiones, sockets, control remoto y proyectos relacionados. Distinguir código integrado, propuestas abiertas y herramientas externas. Documentar también búsquedas sin resultados y su alcance.

Para cada capacidad, indicar si ya existe, si requiere un cambio acotado o si sigue sin demostrarse.

- Consultar el catálogo y localizar una canción sin exponer rutas locales.
- Leer el estado actual y recibir cambios de partida.
- Iniciar una canción concreta con dos jugadores.
- Pausar, reanudar, saltar o cancelar desde el equipo anfitrión.
- Obtener resultados y avanzar la cola una sola vez.

## 3. Alternativas que hay que comparar

| Alternativa | Hipótesis que se debe comprobar | Riesgo principal |
| --- | --- | --- |
| USDX sin modificar y controlador externo | Los mecanismos actuales bastan para controlar una partida y leer resultados | Automatización frágil si depende de teclas o del foco |
| Fork con servidor integrado en Pascal | El proceso puede alojar el control local y entregar órdenes al hilo adecuado | Bloqueos, dependencias y mantenimiento del fork |
| Fork con adaptador pequeño y servidor externo | Un enlace local entre procesos permite aislar el motor de la web | Coordinar procesos, versiones y recuperación tras fallos |
| Otro motor o desarrollo propio | Solo merece profundizar si se demuestra un bloqueo importante en USDX | Rehacer y calibrar captura, sincronización y puntuación |

Valorar cada alternativa por estabilidad del audio, control de la partida, tamaño de los cambios, facilidad de incorporar actualizaciones, pruebas automatizadas, distribución en ambos sistemas y complejidad operativa. Justificar cada valoración con evidencia. Si empatan, preferir la que requiera menos componentes y cambios en el motor.

Si se justifica un servidor externo, evaluar Rust con Axum. Para la interfaz móvil, considerar TypeScript con React o una web sencilla. Evaluar SQLite solo si hace falta persistencia entre sesiones. Comparar HTTP para órdenes y SSE o WebSockets para eventos. La comunicación entre el servidor y el reproductor puede usar un mecanismo distinto.

### Casos que deben orientar la decisión

1. Dos invitados piden la misma canción a la vez. Distinguir dos peticiones legítimas del reintento de una petición tras perder la conexión.
2. Un móvil se reconecta durante una canción. Debe recuperar la cola y la partida actual sin reiniciar la reproducción.
3. El anfitrión salta una canción justo cuando termina. La cola solo debe avanzar una vez.
4. El servidor de invitados deja de responder. El audio debe continuar y el anfitrión debe conservar el control local.
5. Un invitado intenta detener la partida. Separar permisos de invitado y anfitrión, limitar el acceso a la sesión y evitar exponer el control interno del motor a la red.

Definir qué componente es responsable del catálogo, la cola, el estado de reproducción y los resultados. Proponer cómo recuperar cada estado tras un reinicio.

## 4. Entregables y criterio de cierre

| Documento previsto | Contenido mínimo |
| --- | --- |
| docs/research/00-baseline.md | Revisión exacta, instrucciones reproducibles, resultados por plataforma y bloqueos |
| docs/research/01-usdx-architecture.md | Mapa de código, diagramas, recorrido de partida y puntos de integración |
| docs/decisions/ADR-001-control-local.md | Alternativas, evidencias, decisión propuesta, riesgos y condiciones que la harían cambiar |
| docs/milestones/01-control-remoto.md | Primer experimento acotado, archivos candidatos, pruebas de aceptación y forma de revertirlo |

El hito se cierra cuando otra persona puede reproducir lo comprobado, localizar las rutas críticas y entender por qué se recomienda una alternativa. Cada prueba se marcará como superada, fallida o no ejecutada. Diferenciar el resultado de una compilación del de una prueba con dos micrófonos reales.

Si falta evidencia decisiva, emitir una recomendación provisional e identificar el experimento mínimo que resolvería la duda. Terminar con un resumen de la decisión y comprobar que el código del motor permanece intacto.

## 5. Hoja de ruta posterior, sujeta al resultado

1. **Control remoto mínimo.** Desde un cliente local, elegir una canción por identificador, iniciarla, consultar su estado y recibir un único evento de finalización. Comprobar que siguen funcionando los controles locales. Después incorporar pausa, salto y resultados.
2. **Sesión con invitados.** QR, catálogo con portadas, búsqueda, cola compartida, perfiles, permisos y reconexión. Probar con dos móviles mientras dos personas cantan.
3. **Experiencia en televisión.** Diseño propio, próxima canción, turnos, clasificación, votaciones y modos de fiesta.
4. **Preparación automática de canciones.** Procesar una carpeta de audio, aprovechar letras de referencia y generar carpetas compatibles con UltraStar. Separar las canciones listas de las que requieren revisión manual.

Para el último hito, estudiar [UltraSinger](https://github.com/rakuri255/UltraSinger), [UltraSongs](https://github.com/pablopramparo/ultrasongs) y [Ultrastar Creator Tool](https://github.com/retotito/UltrastarCreatorTool/). Evaluar separación vocal con Demucs, transcripción y alineación con Whisper o WhisperX y detección de tono con CREPE. Reservar GPT, Gemini o un modelo local para correcciones lingüísticas opcionales. Medir tiempos, alineación y minutos de revisión en cinco canciones variadas antes de decidir dónde ejecutar cada fase. No asumir aceleración por GPU.

## 6. Instrucción para iniciar una sesión de Codex

> Lee este documento completo y ejecuta únicamente el hito 0 sobre UltraStar Deluxe. Empieza identificando el repositorio y la revisión. Sigue una partida real en el código y comprueba qué mecanismos de control existen antes de proponer otros. Genera los cuatro entregables del apartado 4 en español. Cita archivos y símbolos concretos, separa hechos, inferencias y propuestas, e indica las pruebas que no hayas podido realizar. Conserva intacto el código fuente del motor. Termina con una decisión razonada y el experimento más pequeño para validarla. No empieces a implementar el hito 1.
