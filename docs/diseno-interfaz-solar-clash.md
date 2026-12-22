# Diseño e interfaz Solar Clash (0.3.20-dev – 0.3.31-dev)

Referencia técnica para mantener la coherencia visual, tipográfica y de idiomas entre el motor USDX y la web local de KaraFlow.

## 1. Paleta Solar Clash

La interfaz unifica los colores del icono de KaraFlow (`experiments/local-control/art/brand/ultrastardx-icon.png`) en **USDX** (`experiments/local-control/ULocalLook.pas`, `ULocalLobby.pas`, `brand-assets.py`) y en la **web local** (`experiments/local-web/style.css`, `guest.css`, `host-mobile.css`):

| Rol | Hex | Constante en `ULocalLook.pas` | Uso |
| :--- | :--- | :--- | :--- |
| Fondo base | `#0A0F16` | `StageBase` | Fondo general y scrims |
| Cabecera / contenedores | `#111823` | `StageHeader` | Paneles principales y modales |
| Superficies / tarjetas | `#162030` | `StageSurface` | Tarjetas inactivas e inputs |
| Bordes | `#28374E` | `StageBorder` | Contornos y separadores |
| Selección cálida | `#2B1B10` | `StageSelected` | Relleno de elemento enfocado |
| Acento primario (Naranja Solar) | `#FF8A1F` | `StageAccent` | Botones principales, borde activo, barra de selección |
| Acento secundario (Cian Eléctrico) | `#1FD4FF` | `StageSecondary` | Subtítulos de sección, enlaces, foco, franja superior de paneles |
| Texto principal / atenuado | `#F5F8FC` / `#9EB0C7` | `StageText` / `StageMuted` | Títulos, letras y metadatos |

- **Jugadores por defecto (`experiments/local-control/control.py`):** `[PlayerColor]` fija `P1=5` (Naranja) y `P2=1` (Cian/Azul), replicando los dos micrófonos del logo.
- **Popups heredados de USDX (`brand-assets.py`):** modifica `game/themes/Modern.ini` para poner `Reflection = 0` en `[CheckPopupStatic1]` y mapear `LightBlue`, `DarkBlue`, `Turkis` y `SolarCyan` a la paleta Solar Clash.

## 2. Tipografía (`Plus Jakarta Sans`)

- **Licencia:** SIL Open Font License 1.1 (`licenses/PlusJakartaSans-OFL.txt`, reflejada en `LICENCIAS.md`).
- **USDX:** `experiments/local-control/art/fonts/PlusJakartaSans/*.ttf` (Regular y Bold). `brand-assets.py` los copia a `game/fonts/PlusJakartaSans/` e inserta `[Font_PlusJakartaSans]` como primera fuente de `game/fonts/fonts.ini`, manteniendo `NotoSans/GoNotoKurrent` y `GoNotoCurrent` como *fallbacks* para CJK, coreano y emojis. `release/macos/package.sh` verifica con `cmp` que ambas TTF entren en el bundle.
- **Web local (offline):** `experiments/local-web/plus-jakarta-sans-{400,600,700}.woff2` servidos como `font/woff2` por `experiments/local-web/rust/src/http.rs` (incluyendo la ruta autenticada del mando móvil) y `experiments/local-web/server.py`, cargados por `@font-face` en `style.css` y `host-mobile.css`.

## 3. Fondo ambiental, cursor y pantallas adaptadas

- **Fondo Ambient Editorial:** `experiments/local-control/art/brand/karaflow-home-bg.jpg` (gradiente obsidiana con halo naranja arriba-izquierda y cian abajo-derecha) y `karaflow-home-mark.png` (marca de agua sin bordes extraída de `karaflow-icon.png`). `DrawHomeBackdrop` en `ULocalLook.pas` dibuja el fondo a pantalla completa y centra la marca de agua corrigiendo la relación de aspecto con `(RenderW / RenderH) * (ScreenH / ScreenW)`.
- **Puntero micrófono:** `experiments/local-control/art/Modern/[interface]cursor.png` (128×128, cian eléctrico en reposo) y `[interface]cursor_pressed.png` (naranja solar con destellos al pulsar), orientados hacia el *hotspot* superior izquierdo.
- **Sin barra superior fija en menús:** la pantalla principal (`DrawLocalHome`), **Jugadores** (`players.patch`), **Estadísticas** y su detalle (`panels.patch`), **Ajustes** (`panels.patch`), los **11 subpaneles de Ajustes** (`options-sub.patch`), **Acerca de** (`panels.patch`) y **Editor** (`panels.patch`) usan `DrawHomeBackdrop` con cabecera integrada (logo a la izquierda del título) y tarjetas traslúcidas (`StageGlassCard`).
- **Ajustes sin Temas:** `UScreenOptions` (`panels.patch`) omite la tarjeta `ButtonThemes` y desactiva el atajo `SDLK_T` cuando `LocalLookEnabled` está activo para evitar cambios a temas antiguos de USDX.
- **Subpaneles de Ajustes (`options-sub.patch`):** parchea la clase base `TOptionsMenu` en `src/menu/UMenu.pas` (`Load`, `AddSelectSlide`, `AddButton`, `DrawBG` y `DrawFG`), aplicando el diseño KaraFlow de una sola vez a los 11 subpaneles y preservando el scroll, el medidor VU de `Record` y las previsualizaciones de `Lyrics`, `Webcam` y `Jukebox`.
- **Diálogo de salida (`brand.patch` + `ULocalLook.pas`):** `TScreenPopupCheck` delega `Draw` y `ParseMouse` a `DrawLocalPopupCheck` / `LocalPopupCheckAt`, sin reflejo y con soporte de teclado y ratón.

## 4. Idiomas (ES / EN dinámico)

- **Idioma inicial:** `experiments/local-control/control.py` genera `config.ini` con `Language=Spanish`.
- **Regla para nuevas cadenas en Pascal:** nunca fijar textos en un solo idioma en la UI propia. Usar `LocalText(Spanish, English)` (que comprueba `ILanguage[Ini.Language] = 'Spanish'`) o `Language.Translate(...)` para claves estándar de USDX (`SONG_MENU_YES`, `SONG_MENU_NO`, etc.).
- **Codificación UTF-8:** las cadenas literales con tildes o signos (`¿`, `í`, `ó`, `ñ`) deben definirse en `ULocalLook.pas` (que declara `{$codepage utf8}`), evitando literales no-ASCII en unidades parcheadas de USDX que no declaren `{$codepage utf8}`.
- **Nomenclatura en español:** «Jukebox» se muestra como **Reproductor** cuando el idioma activo es español (en `DrawLocalHome`, `OptionMeta` y `SING_OPTIONS_JUKEBOX*` vía `brand-assets.py`), manteniendo **Jukebox** en inglés.

## 5. Orden de parches en `build.sh` y `package.sh`

Ambos scripts aplican los parches sobre USDX `e62ba9f02c9cc03883cbc741a1ff4620f4666f31` en este orden exacto:

1. `usdx.patch`
2. `brand.patch`
3. `lobby.patch`
4. `stage.patch`
5. `selector.patch`
6. `selector-menu.patch`
7. `players.patch`
8. `panels.patch`
9. `options-sub.patch`

Tras los parches se copian `art/avatars/*.png`, `art/Modern/*.{png,jpg}`, `ULocal*.pas` y se ejecuta `python3 brand-assets.py game`.
