# Licencias de los componentes

## Código propio de Karaflow

El código original de la [web](experiments/local-web/), los programas y scripts externos al motor de [control local](experiments/local-control/) (`.py` y `.sh`) y los scripts de [arranque y empaquetado para macOS](release/macos/) se ofrecen bajo la [PolyForm Noncommercial License 1.0.0](licenses/PolyForm-Noncommercial-1.0.0.txt). El identificador SPDX de estos archivos es `PolyForm-Noncommercial-1.0.0`.

El código cubierto puede usarse, modificarse y redistribuirse en los términos de esa licencia, con los permisos comerciales que el titular pueda conceder por separado. La licencia se aplica a estos programas como componentes independientes. El servidor y sus herramientas se comunican con el ejecutable de USDX por sockets locales, archivos y argumentos de línea de comandos.

Los [recursos gráficos originales de Karaflow](experiments/local-control/art/) y su generador se ofrecen como componentes independientes en los términos de la misma licencia.

Los [retratos de la galería de avatares](experiments/local-control/art/avatars/README.md) proceden de fuentes de dominio público y se acompañan de sus créditos.

La tipografía **Plus Jakarta Sans** incluida en la interfaz y en la web local se distribuye bajo la [SIL Open Font License 1.1](licenses/PlusJakartaSans-OFL.txt).

## UltraStar Deluxe

Los [parches del motor y los módulos Pascal `ULocal*.pas`](experiments/local-control/) que se integran en UltraStar Deluxe se distribuyen bajo la GNU General Public License, versión 2 o posterior, conforme a los avisos de los archivos afectados. Se incluyen el [texto de la GPL v2](licenses/USDX-GPL-2.0.txt) y los [créditos de USDX](licenses/USDX-COPYRIGHT.txt).

La base de los cambios de Karaflow es la [revisión `e62ba9f02c9cc03883cbc741a1ff4620f4666f31` de USDX](https://github.com/UltraStar-Deluxe/USDX/tree/e62ba9f02c9cc03883cbc741a1ff4620f4666f31). Los cambios de diciembre de 2026 añaden control local, observación del cierre de partidas y una sala de espera. Los parches experimentales contienen sondas para las mediciones de HDMI y el cierre concurrente.

Las dependencias, recursos de terceros y documentación quedan sujetos a sus propios avisos y derechos aplicables.
