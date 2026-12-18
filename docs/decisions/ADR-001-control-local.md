# ADR-001 · Control local de UltraStar Deluxe

**Propuesta provisional · 16-12-2026 · Hito 0**  
Base [USDX e62ba9f02c9cc03883cbc741a1ff4620f4666f31](https://github.com/UltraStar-Deluxe/USDX/commit/e62ba9f02c9cc03883cbc741a1ff4620f4666f31). Sin cambios en el motor.

Recomiendo conservar la partida en USDX, probar un adaptador Pascal pequeño dentro del proceso y dejar la web de invitados en un proceso local separado. La primera comprobación necesita solo un cliente local desechable. El servidor y la elección de lenguaje quedan pendientes de validar el adaptador.

## Hechos que condicionan la decisión

- [StartSingleSong](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/base/UMain.pas#L109-L136) evita simular teclas pero [sale al acabar](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/controllers/UScreenSingController.pas#L1749-L1763). [SelectSong](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/UScreenSong.pas#L649-L664) y [StartSong](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/UScreenSong.pas#L4387-L4397) ya operan sobre la interfaz persistente.
- [MainLoop](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/base/UMain.pas#L339-L369) procesa eventos y dibuja en serie. [La vista](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/views/UScreenSingView.pas#L898-L925) llama al cálculo de canto. [El análisis](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/base/URecord.pas#L391-L431) comparte búfer con captura. No hay medición de margen de tiempo disponible.
- [SungToEnd](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/views/UScreenSingView.pas#L840-L845) indica progreso musical. [El guardado](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/controllers/UScreenSingController.pas#L1933-L1956) puede excluir resultados. [La copia de fin](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/screens/controllers/UScreenSingController.pas#L1739-L1763) conserva los jugadores antes de ir a resultados.
- El [inventario de mecanismos](../research/01-usdx-architecture.md) distingue Lua, listas y SDL de los borradores web y del [precedente IPC cerrado sin integrar](https://github.com/UltraStar-Deluxe/USDX/pull/1276). La [compilación local](../research/00-baseline.md) produjo dos paquetes nativos ARM64 y ambos arrancaron. La ruta normal permitió repetir partidas y llegar a resultados con el mismo proceso.
- **Prueba decisiva del hito 0.** Con entrada SDL sintética, Escape antes y después del último tramo puntuable produjo salida 0 en ambos casos. En el segundo se guardaron 10.000 puntos cuando aún quedaba audio. El fin natural con señal también devolvió 0 y guardó puntos. Esto descarta usar la combinación de salida y récord como detector fiable de fin natural. La UMC204HD, HDMI y Windows siguen pendientes.

## Inferencias comparadas

Valoraciones cualitativas sobre la revisión. Se comparan diseños aún sin implementar. Las mediciones anteriores corresponden al motor original. La estabilidad y el control son requisitos previos a desempatar por sencillez.

| Criterio | Original y controlador externo | Servidor en Pascal dentro de USDX | Adaptador Pascal y servidor externo | Otro motor o desarrollo propio |
|---|---|---|---|---|
| Audio y puntos | Conserva mezcla, pero -song reinicia dispositivos en cada proceso | Un trabajador podría aislar E/S. Fallos y memoria siguen compartidos con Draw | Caída web aislada si el enlace nunca espera. Sigue el riesgo de saturar el bucle | Otro motor requiere recalibrar. Uno propio debe rehacer captura y reloj |
| Control | Sin inicio persistente ni causa fiable demostrados. Teclas sensibles a diálogos | Acceso directo a SelectSong, Pause y Finish en hilo principal | Mismo acceso con órdenes validadas y estado copiado | USCE anuncia relay. Paridad de resultados y funcionamiento sin internet pendientes |
| Cambio | Cero en USDX, lógica externa dependiente de pantallas | Adaptador, HTTP, sesión y permisos en el árbol | Pocos puntos previstos en bucle y canto. Protocolo adicional | Migración de biblioteca y ajustes o motor completo |
| Actualizaciones | Se conserva upstream. Automatización se rompe si cambia la navegación | Más dependencias y superficie de integración por versión | Revalidar solo enlaces a UI y ciclo de vida si el contrato se mantiene | Calendario distinto o mantenimiento íntegro |
| Automatización | Arranque por TXT fácil. Resultado ambiguo por filtros de SQLite | Pruebas unitarias posibles separando la sesión del juego | Probar servidor con reproductor simulado y adaptador con cliente local | Repetir pruebas de formato, hardware y puntuación |
| Mac y Windows | Paquetes originales más controlador | Un proceso, nuevas bibliotecas en ambos empaquetados | Dos binarios por arquitectura, firma, instalador y compatibilidad de versiones | Verificar dos distribuciones y controladores desde cero para el proyecto |
| Operación | Foco, reinicios y reconciliación manual | Un proceso sencillo de lanzar. Fallo grave interrumpe el juego | Supervisión, reconexión y cierre coordinados. Mando local independiente | Relay añade configuración. Motor propio asume todo el soporte |

**Motivo de elección.** Un fallo de invitados debe dejar jugar. Separar el servicio permite detenerlo y reiniciarlo sin reinicializar dispositivos y mantener fuera del fork las dependencias web. La ventaja depende de que el adaptador use memoria acotada y nunca haga esperar al juego. La alternativa integrada gana en número de componentes. Si demuestra igual aislamiento práctico ante sobrecarga y fallos, con menos cambios y distribución más sencilla, preferirla. Si upstream ofrece control equivalente y resultados correlacionados, eliminar el fork. Si iniciar dos partidas exige modificar análisis, mezclador o muchas pantallas, detener el diseño y evaluar primero [USCE y su relay](https://github.com/UltraStar-CE/usrelay#readme). No hay bloqueo demostrado que justifique rehacer el motor.

## Propuesta de responsabilidades y recuperación

| Estado | Autoridad | Tras reconexión o reinicio |
|---|---|---|
| Catálogo y variantes | USDX resuelve archivos. Adaptador asigna ID opaco por TXT y generación. Servidor conserva proyección de artista, título, edición y dúo | Regenerar al recargar, invalidar IDs antiguos. Ante cambio de proceso pedir nuevo catálogo y dejar pendientes ambiguos para reselección. Nunca emparejar solo por título |
| Cola y permisos | Servicio local, un escritor por sesión | En memoria mientras dure la sesión. Al reiniciar servicio se pierde la cola si no hay persistencia. Mostrar sesión nueva y reconciliar la partida activa antes de aceptar otro inicio |
| Reproducción | USDX y su hilo principal, con identificador de instancia y de partida | Servicio pide instantánea y revisión. Si USDX reinicia, marcar la anterior interrumpida, sin reanudar ni avanzar automáticamente |
| Resultados | USDX calcula. Adaptador conserva última finalización y totales hasta confirmación. Servicio deduplica por instancia y partida | Reenviar al reconectar si el motor sigue vivo. Si falta evidencia, marcar desconocido y pedir decisión local. SQLite de récords no reconstruye todos los intentos |

No prometer entrega exactamente una vez tras pérdida simultánea de ambos procesos. Para recuperar colas entre sesiones o sobrevivir al reinicio del servicio con historial completo, valorar SQLite propio con transacción de resultado, cierre de turno y revisión, claves únicas y registro de reintentos. Posponerlo mientras se acepte sesión efímera.

### Cinco casos de aceptación futura

1. Dos invitados piden el mismo tema. Cada acción genera un identificador de petición. Deduplicar por sesión, participante y petición, devolver el turno original ante reintento idéntico y rechazar la misma clave con otro contenido. Dos acciones distintas crean dos turnos.
2. Al reconectar el móvil, devolver cola, partida y revisión coherentes, luego cambios posteriores. Si falta una revisión, repetir la instantánea. Reconectar nunca dispara Play.
3. Salto y fin coincidentes se ordenan en el hilo del motor. El primer cierre aceptado fija causa y runId. El servicio solo consume el turno activo una vez por esa clave, ignora eventos tardíos y deja el inicio siguiente al anfitrión.
4. Si el servicio se cuelga, descartar telemetría vieja, conservar el cierre pendiente, rechazar nuevos inicios remotos si no queda espacio y mantener teclado, audio y pantalla local. Reconectar con versión compatible e instantánea.
5. El QR concede acceso temporal de invitado para consultar y pedir. Comprobar sesión, rol, origen, tamaños y frecuencia en el servicio. Denegar detener, iniciar y saltar a invitados aunque invoquen la operación directamente. Credencial de anfitrión separada y revocable. Solo la web escucha en la LAN. No entregar rutas, TXT, audio, credenciales internas ni acceso al enlace del motor.

### Tecnologías a evaluar si pasa el experimento

- **Pascal y enlace privado.** Reutilizar las rutinas existentes. Trabajador para transporte y serialización, buzón acotado y consumo limitado por cuadro. Comparar tuberías heredadas con JSON por línea y TCP de loopback autenticado. Las tuberías evitan un puerto pero atan el ciclo de vida al lanzador. Loopback facilita reconexión en ambos sistemas y exige autenticar procesos locales. Acordar versión, límites y errores. No pasar punteros, callbacks ni rutas desde el cliente.
- **Rust con Axum** sería candidato para un binario nativo con rutas HTTP, estado tipado y tareas asíncronas. Facilita probar el protocolo con un doble del motor. Añade aprendizaje de Rust, compilación por destino y gestión de dos procesos. No se ha compilado ni seleccionado definitivamente.
- **Navegador local.** Empezar con HTML, CSS y TypeScript sencillo y recursos empaquetados sin CDN. React con TypeScript compensaría si crecen vistas y estado compartido. HTTP para órdenes con identificador y respuesta, SSE para cambios unidireccionales con revisión y recuperación. WebSockets solo si aparece tráfico bidireccional frecuente que justifique gestionar reconexión y presión de salida adicional. Los móviles no transportan voz.

**Decisión pendiente de evidencia.** Ejecutar únicamente cuando se autorice el [experimento mínimo](../milestones/01-control-remoto.md). Debe demostrar dos inicios en el mismo proceso, cierre inequívoco y funcionamiento local con el cliente bloqueado.
