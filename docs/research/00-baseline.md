# 00 · Referencia reproducible de UltraStar Deluxe

**16 de diciembre de 2026 · Hito 0.** [UltraStar-Deluxe/USDX](https://github.com/UltraStar-Deluxe/USDX), rama `master`, [e62ba9f02c9cc03883cbc741a1ff4620f4666f31](https://github.com/UltraStar-Deluxe/USDX/commit/e62ba9f02c9cc03883cbc741a1ff4620f4666f31), [2026.12.0+dev](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/VERSION#L1). Es la punta observada con `git ls-remote --symref`, no una versión publicada. El directorio inicial de Karaflow contenía solo el encargo y carecía de Git. Se usaron tres copias temporales fuera del proyecto, sin fork remoto.

## Hechos y reproducción

```sh
url=https://github.com/UltraStar-Deluxe/USDX.git
sha=e62ba9f02c9cc03883cbc741a1ff4620f4666f31
git ls-remote --symref "$url" HEAD
base=$(mktemp -d)
git init -q "$base/usdx"
cd "$base/usdx"
git remote add origin "$url"
git fetch --depth 1 origin "$sha" && git checkout --detach FETCH_HEAD
test "$(git rev-parse HEAD)" = "$sha" && git status --porcelain
git clone -q . "$base/build"
cd "$base/build"
```

En la investigación se usó `git clone --depth 1 --branch master` y se verificó el SHA antes del segundo clon. Arriba se fija directamente para futuras reproducciones. La primera consulta sin acceso de red falló por DNS. La consulta y el clon con red funcionaron.

[Guía de desarrollo](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/DEVELOPMENT.md#L12-L57), [compilación](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/COMPILING.md#L1-L61), [configuración](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/README.md#L24-L42) y [publicación](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/RELEASING.md#L1-L22). Object Pascal con Free Pascal ≥3.0.0, Autotools, Make, herramientas C/C++, pkg-config y cabeceras para construir. Homebrew en Mac, MSYS2/pacman en Windows. Los scripts de distribución preparan dependencias en prefijos propios. Para jugar se necesitan ejecutable, bibliotecas enlazadas, controlador gráfico OpenGL, fuentes, temas, idiomas, sonidos y plugins de `game/`, más canciones locales. SDL2 gestiona ventana, entrada y salida de audio, SDL2_image imágenes, FFmpeg 4–9 decodificación, FreeType fuentes, SQLite 3 datos, Lua 5.1–5.5 extensiones. Captura PortAudio o SDL según compilación. OpenCV y projectM 4 son opcionales para cámara y visualización. El usuario del paquete autónomo no necesita FPC ni Autotools.

### macOS

**Medido** con `sw_vers`, `uname -m`, `system_profiler SPHardwareDataType`, `xcode-select -p`, `which` y `--version`. Apple M1 arm64, macOS 27.2.1 (26B131), Command Line Tools en `/Library/Developer/CommandLineTools`, Git 2.54.0 (Apple Git-157), GNU Make 3.81 y Homebrew 7.0.6. El informe de hardware dio un aviso de espera agotada de Activation Lock y devolvió el chip.

**Resultado final en M1.** El intento inicial falló por falta de autoreconf. Tras instalar las dependencias con Homebrew, tanto la compilación con PortAudio como la variante con entrada SDL produjeron aplicaciones ARM64 ejecutables. Homebrew instaló herramientas y bibliotecas en el prefijo compartido `/opt/homebrew`. El aislamiento se aplicó a las copias de trabajo, al perfil de USDX, al catálogo y a la base de datos. No se usó una máquina virtual. No se sustituyó la aplicación preexistente en /Applications.

```sh
HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1 \
  brew install fpc autoconf automake sdl2 sdl2_image portaudio sqlite lua pkg-config ffmpeg
cd "$base/build"
./autogen.sh && PKG_CONFIG_PATH=/opt/homebrew/opt/sqlite/lib/pkgconfig ./configure --without-opencv && make macos-standalone-app
app="$PWD/UltraStar Deluxe.app"
exe="$app/Contents/MacOS/ultrastardx"
file "$exe"
codesign --verify --deep --strict --verbose=2 "$app"
```

FPC 3.2.2 (aarch64), Autoconf 2.73, Automake 1.19, pkgconf 3.0.7, sdl2-compat 2.32.72 sobre SDL3 3.4.16, SDL2_image 2.8.12, PortAudio 19.7.0, SQLite 3.53.4, Lua 5.5.1, FFmpeg 9.0.2. FreeType 2.14.3 y libtiff 4.7.2 ya estaban instalados. Se omitieron OpenCV y projectM. El objetivo [macos-standalone-app](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/Makefile.in#L467-L478) volvió a firmar el paquete tras ajustar las bibliotecas. El binario principal es Mach-O arm64 y la verificación estricta de su paquete fue correcta. Firma local ad hoc, sin notarización ni DMG.

La [CI de Mac](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/.github/workflows/main.yml#L105-L185) usa macos-15, arm64/aarch64 (destino 11.0) e Intel (10.15), Meson/NASM, `make -C dists/macos`, FPC de `dists/macos/make_fpc.sh`, prefijo por arquitectura, OpenCV, projectM y `make macos-dmg`. Es una receta distinta de la compilación local.

### Windows x86-64

**Contrastado por lectura** con [CI de Windows](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/.github/workflows/main.yml#L11-L104) y [guía](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/COMPILING.md#L31-L48). En Windows 2022 la CI verifica SHA256 de FPC 3.2.4 Win32 y su compilador cruzado Win64. La guía ejemplifica rutas 3.2.2. En la consola UCRT64 instalar los paquetes de la guía más unzip y usar las rutas de la versión instalada.

```sh
export FPCDIR=/c/FPC/3.2.4
export PATH="$PATH:$FPCDIR/bin/i386-win32"
export FPCCFG="$FPCDIR/bin/i386-win32/fpc.cfg" FPCMAKE="$FPCDIR/bin/i386-win32/fpcmake"
make -C dists/windows && make -C dists/windows install
./autogen.sh && ./configure --with-opencv --with-libprojectM && make
./game/ultrastardx.exe
```

La CI guarda `game/` portátil y copia DLL a `installer/dependencies/dll` para NSIS 3.05 con `installer/UltraStar Deluxe.nsi`. No se ejecutó esa matriz. El [otro flujo](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/.github/workflows/check-whitespace.yml#L1-L18) revisa espacios del código modificado. Ninguno acredita una partida.

## Registro de pruebas y protocolo manual

| Prueba | Resultado | Evidencia o comprobación pendiente |
|---|---|---|
| Identidad y limpieza de ambos clones | Superada | SHA coincidente, estado vacío y sin diferencias con HEAD |
| Lectura de rutas y contraste de CI | Superada | [Mapa y búsquedas](01-usdx-architecture.md) |
| Instalación, configuración, enlace y empaquetado ARM64 | Superada | Dos compilaciones independientes. FPC informó 372.278 líneas en 17,1 s en la principal |
| Arranque y catálogo con -debug -check-songs | Superada | Menú, OpenGL moderno, dos jugadores y una canción de una. Advertencias de tema SongRouletteStaticCat y JukeboxSongOptionsLyricSizeSlide sin bloqueo |
| Selección, reproducción, pausa y reanudación | Superada | Aviso por micrófono sin asignar. P mantuvo −00:24 en dos observaciones, otra P reanudó el reloj y las letras. Sin vídeo |
| Salida del sistema | Superada | SDL CoreAudio, estéreo S16LE 44.100 Hz, 2.048 muestras por callback. Pico a 440 Hz en la salida digital durante la reproducción |
| Fin natural y dos cancelaciones en el mismo proceso | Superada | Tres pasos por Song Score, ambos totales a cero sin entrada. Tres llamadas registradas a Finish, cero filas en us_scores, salida normal 0 |
| -song con TXT válido e inexistente | Superada | Inicio directo con dos jugadores, aviso de entrada, fin y salida 0 sin resultados en pantalla. El inexistente dio Could not load song y salida 1 |
| Puntuación por señal sintética, control de silencio y persistencia | Superada | Entrada SDL mono, un jugador por ejecución. Detalle reproducible más abajo |
| Escape antes y después de la última nota con señal | Superada | Ambas salidas 0. Solo se guardó la variante tardía |
| testFileExists y TestSignAlgorithm | Superada | Tres búsquedas TRUE, incluidas ambas formas Unicode. Signos correctos en negativos, positivos y extremos, cero devuelve 1 |
| test_libraries.lpr | Fallida | [testsqllite.pas:57](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/test/testsqllite.pas#L50-L60) no compila con este FPC por Identifier not found "shell". No se ejecutaron los tres casos |
| TestPortAudioDevice, compilación | Superada | Binario generado |
| TestPortAudioDevice, ejecución | No ejecutada | [TestStreams](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/test/TestPortAudioDevice.pas#L403-L469) abre los dispositivos disponibles, incluidos micrófonos ajenos a la prueba. No se abrió la entrada personal |
| UMC204HD, dos voces simultáneas, permisos, monitorización y sincronía HDMI | No ejecutada | system_profiler SPAudioDataType SPDisplaysDataType mostró entradas integradas y virtuales, pantalla interna, sin UMC204HD ni TV HDMI |
| Windows Ryzen/Radeon | No ejecutada | Sin entorno Windows |

### Reproducción del ensayo local

El directorio de pruebas de esta sesión fue `/private/tmp/karaflow-m1.oKcrXg`, la copia principal `/private/tmp/karaflow-build-e62`. Los registros temporales pueden desaparecer. Se ejecutó el binario directamente para fijar HOME solo en el proceso. [UPlatformMacOS.GetHomeDir y GetApplicationSupportPath](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/base/UPlatformMacOS.pas#L150-L189) y el registro confirman el espacio en `UltraStar Deluxe`, que difiere del README.

```sh
r=$(mktemp -d)
perfil="$r/home"
cfg="$perfil/Library/Application Support/UltraStar Deluxe"
dir="$perfil/Music/UltraStar Deluxe/Prueba"
mkdir -p "$cfg" "$dir"
printf '%s\n' '[Game]' Players=2 Tabs=Off Language=English '[Graphics]' FullScreen=Off Resolution=800x600 '[Sound]' AudioVolume=15 SfxVolume=5 BackgroundMusicVolume=0 PreviewVolume=0 '[Advanced]' OnSongClick=Sing SyncTo=Music > "$cfg/config.ini"
ffmpeg -v error -f lavfi -i 'sine=frequency=440:duration=23' -af 'apad=pad_dur=5' -c:a libmp3lame "$dir/tono.mp3"
awk 'BEGIN {print "#TITLE:Prueba M1\n#ARTIST:Karaflow\n#MP3:tono.mp3\n#BPM:120\n#GAP:0"; for(i=0;i<5;i++){for(j=0;j<4;j++) print ":",16+32*i+8*j,7,9,"La "; if(i<4)print "-",47+32*i} print "E"}' > "$dir/prueba.txt"
HOME="$perfil" "$exe" -debug -check-songs
HOME="$perfil" "$exe" -debug -song "$dir/prueba.txt"
HOME="$perfil" "$exe" -debug -song "$perfil/no-existe.txt"
echo "$?"  # 1 esperado
```

En la primera ejecución elegir Sing, confirmar Player1 y Player2, abrir Prueba M1 y cerrar el aviso. Pausar y reanudar, dejar acabar, repetir con Escape temprano y en la cola de silencio. En `Library/Logs/UltraStar Deluxe/Error.log` bajo ese HOME se registró Main Loop a las 13:42:17.599 y Finish a las 13:49:34.563, 13:49:50.046 y 13:50:22.078. Guardar una copia entre ejecuciones. La prueba directa válida registró Finish a las 13:51:39.695 y cierre de base a las 13:51:40.145. MicDelay del perfil 140 ms. Los 46 ms por callback de salida son duración de bloque, no latencia medida. Se analizaron 20.160 muestras del canal izquierdo de la salida del sistema a 24 kHz buscando el pico entre 390 y 490 Hz. No se evaluaron cortes prolongados ni sincronía física.

El registro inicial de PortAudio indicó cero entradas. [UMusic](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/base/UMusic.pas#L946-L956) inicia con aimFast y [ShouldProbeDevice](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/base/URecord.pas#L937-L967) filtra por asignación. Este dato aislado no demuestra que macOS carezca de micrófonos ni que deniegue permisos.

### Puntuación sintética reproducible

Otra copia del mismo SHA usó [UAudioInput_SDL](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/media/UAudioInput_SDL.pas#L150-L210) y el controlador de disco, con toda la E/S de audio en archivos. El dispositivo anunciado fue mono a 44.100 Hz, con 1.024 muestras por callback de entrada. El perfil se mantuvo separado del ensayo con CoreAudio.

```sh
git clone -q "$base/usdx" "$r/sdl"
cd "$r/sdl"
./autogen.sh && PKG_CONFIG_PATH=/opt/homebrew/opt/sqlite/lib/pkgconfig ./configure --without-opencv --without-portaudio && make macos-standalone-app
sdl="$PWD/UltraStar Deluxe.app/Contents/MacOS/ultrastardx"
h="$r/disk"
d="$h/Music/UltraStar Deluxe/Solo"
c="$h/Library/Application Support/UltraStar Deluxe"
mkdir -p "$d" "$c"
ffmpeg -v error -f lavfi -i 'sine=frequency=440:duration=12' -c:a libmp3lame "$d/tono.mp3"
ffmpeg -v error -f lavfi -i 'aevalsrc=0.6*sin(2*PI*440*t):s=44100:d=24' -f s16le "$r/mono.raw"
ffmpeg -v error -f lavfi -i 'anullsrc=r=44100:cl=mono:d=24' -f s16le "$r/silencio.raw"
head -n 16 "$dir/prueba.txt" | sed 's/Prueba M1/Entrada SDL/' > "$d/sdl.txt"
echo E >> "$d/sdl.txt"
printf '%s\n' '[Game]' Players=2 Tabs=Off '[Graphics]' FullScreen=Off Resolution=800x600 '[Record]' 'DeviceName[1]=System audio recording device' 'Channel1[1]=1' 'Channel2[1]=2' '[Sound]' BackgroundMusicVolume=0 > "$c/config.ini"
# Repetir este bloque tras cada cambio de entrada o de asignación
entrada="$r/mono.raw"
HOME="$h" SDL_AUDIODRIVER=disk SDL_AUDIO_DRIVER=disk SDL_AUDIO_DISK_INPUT_FILE="$entrada" SDL_AUDIO_DISK_OUTPUT_FILE="$r/out.raw" "$sdl" -debug -song "$d/sdl.txt"
echo "$?"
sqlite3 -readonly "$c/Ultrastar.db" 'SELECT Title,Player,Score,TimesPlayed FROM us_scores JOIN us_songs ON us_songs.ID=us_scores.SongID;'
```

1. Al finalizar con la señal, solo Player1 obtuvo una fila de 10.000. En el INI cambiar Channel1[1] a 2 y Channel2[1] a 0. Repetir el tono. Se añadió Player2 con 10.000. Con silencio como entrada no apareció otra fila y TimesPlayed permaneció en 2. La entrada mono ignora el segundo canal configurado. No se probó separación física.
2. Para las cancelaciones generar largo.mp3 con el mismo seno de 12 s y `-af apad=pad_dur=38`. Cambiar MP3 a largo.mp3 y mantener el tono de entrada para J2. En la variante Temprana cambiar TITLE y mover la última nota del beat 80 al 320. En Tardia restaurar el beat 80. Cerrar el aviso y pulsar Escape hacia los 15 s en cada caso. Ambas ejecuciones pasaron por Finish y salieron con 0. Temprana no añadió fila. Tardia mostró 10.000 para J2 con 37 s aún en pantalla y guardó esos 10.000 en us_scores. Esta prueba distingue el progreso puntuable de la causa de salida.
3. Para reproducir las pruebas incluidas, copiar `test/` a un directorio temporal con enlaces hermanos `src` y `lib` a `$base/build/src` y `$base/build/src/lib`. Desde la copia de test crear `../units` y ejecutar `fpc -Fl/opt/homebrew/lib -FU../units -FE. -Fu../lib/SQLite <archivo>` por separado para testFileExists.pas, TestSignAlgorithm.pas, TestPortAudioDevice.pas y test_libraries.lpr. Ejecutar `./testFileExists` y `printf '\n\n' | ./TestSignAlgorithm`. La prueba funcional de SQLite del juego no sustituye al ejecutable de FPCUnit que falló al compilar.

### Protocolo pendiente con hardware real
 En una cuenta de prueba sin servicios de puntuación configurados, copiar una canción propia corta con TXT, audio y última nota seguida de varios segundos de silencio a `~/Music/UltraStar Deluxe` en Mac. El INI queda en `~/Library/Application Support/UltraStar Deluxe`. En Windows usar `[Directories]` y `SongDir1`. Registrar SHA, título, variante, duración, dispositivo, frecuencia, búfer, SyncTo y MicDelay. No enviar archivos.

1. Conceder permiso de micrófono. Elegir dos jugadores, modo normal, OnSongClick=Sing, UMC204HD canal 1 → J1 y 2 → J2. Probar cada entrada por separado, luego juntas. Anotar nivel cruzado, monitorización directa y posibles cortes.
2. Entrar en Cantar, confirmar jugadores, seleccionar el TXT por título y variante e iniciar. Registrar tiempo hasta primer audio, primera letra y nota. Con TV por HDMI comparar desfase de imagen y sonido con pantalla local sobre el mismo golpe, anotando milisegundos y método de medida.
  3. Pulsar P, esperar cinco segundos y volver a pulsar P. Comprobar posición, vídeo, letras y puntos detenidos y después sincronizados. Dejar terminar. Registrar las dos puntuaciones y pantalla siguiente.
4. Repetir con Escape antes de la última nota y después de ella durante la cola de audio. Comparar resultados visibles y persistidos. En otra ejecución pasar `-song "/ruta/tema.txt"` al ejecutable y comprobar salida, también con fichero inválido. No usar la mera salida del proceso para clasificar el fin.

## Antes de distribuir

**Hechos.** [Cabecera del programa](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/src/ultrastardx.dpr#L1-L18), [LICENSE](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/LICENSE#L1-L120) y [autores](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/COPYRIGHT.txt#L1-L34) identifican GPL-2.0-o-posterior. [ASSETS.md](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/ASSETS.md#L1-L52) registra DejaVu, FreeSans con excepción, Noto OFL, música CC BY-SA y gráficos con atribución. Hay sonidos y avatares de procedencia desconocida y presets sin declaración. [FFmpeg](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/game/LICENSE.ffmpeg.txt#L1-L17) depende de sus opciones. La nota de Mac menciona Homebrew, pero [tasks.sh](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/dists/macos/tasks.sh#L227-L255) configura FFmpeg con `--enable-version3`. Verificar el artefacto preciso. Revisar también [projectM](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/game/LICENSE.projectm.txt#L1-L10), [SDL2](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/game/LICENSE.sdl2.txt#L1-L18), [Lua](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/game/LICENSE.lua.txt#L1-L18), [PortAudio](https://github.com/UltraStar-Deluxe/USDX/blob/e62ba9f02c9cc03883cbc741a1ff4620f4666f31/game/LICENSE.portaudio.txt#L1-L30) y el resto de `game/LICENSE.*.txt`.

**Propuesta de revisión previa.** Inventariar versiones, opciones y enlaces reales de DLL/dylib, compatibilidad de licencias y requisitos de reenlace. Conservar avisos, atribuciones y cambios fechados, incluir licencias y preparar código fuente correspondiente y scripts de construcción según [GPL v2, §§1–3](https://www.gnu.org/licenses/old-licenses/gpl-2.0.html). Aclarar o sustituir recursos sin permiso documentado, revisar marca y derechos sobre cada canción, letra, portada y vídeo por separado. Revisar también cualquier componente externo que se empaquete. No se ha autorizado ni efectuado distribución.
