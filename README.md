# Karaflow

Karaflow conecta UltraStar Deluxe con una web local para organizar sesiones de karaoke. Los invitados se conectan por QR desde el móvil, buscan canciones, piden un turno y sugieren temas para ampliar la biblioteca. El anfitrión controla la cola desde el Mac. USDX muestra los marcadores y la sala de espera en el televisor.

La primera versión se probó en un Mac M1. La [guía de macOS](release/macos/LEEME.md) explica cómo iniciar una sesión. El [ADR-001](docs/decisions/ADR-001-control-local.md) documenta la integración con USDX, la [ficha del hito 2](docs/milestones/02-servicio-web-local.md) recoge las pruebas de red local y [diseno-interfaz-solar-clash.md](docs/diseno-interfaz-solar-clash.md) documenta la interfaz Solar Clash, tipografía, parches e idiomas.

Descarga [KaraFlow 1.0.2 para macOS con Apple Silicon](https://github.com/cdoblas-eng/karaflow/releases/tag/1.0.2), descomprime el ZIP y abre **KaraFlow.app**. Karaflow usa Rust con Axum para servir la web local y gestionar el catálogo, la cola y la sesión de USDX. La [guía del servidor](experiments/local-web/README.md) incluye el arranque y las pruebas de compatibilidad.

## Construcción y pruebas

Los scripts usan una copia aislada de la revisión de USDX indicada en el [aviso de licencias](LICENCIAS.md). Para empaquetar la versión en Mac, instala Rust con Cargo y las [dependencias de compilación de USDX](docs/research/00-baseline.md).

```sh
git clone https://github.com/UltraStar-Deluxe/USDX.git ../USDX
sh release/macos/package.sh ../USDX
cargo build --locked --manifest-path experiments/local-web/rust/Cargo.toml
```

El empaquetado deja el ZIP y su suma SHA-256 en `dist/`. En los paquetes generados con este script, abre **KaraFlow.app** desde la carpeta descomprimida. El motor y el servidor están dentro de la aplicación. La biblioteca de canciones del usuario se configura en el Mac que ejecuta Karaflow.

## Licencias

La web y las herramientas propias de Karaflow se publican bajo [PolyForm Noncommercial 1.0.0](licenses/PolyForm-Noncommercial-1.0.0.txt). El motor UltraStar Deluxe y los cambios que se integran en él se distribuyen bajo GPL v2 o posterior. El alcance y los avisos se detallan en [LICENCIAS.md](LICENCIAS.md).
