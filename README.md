# Karaflow

Karaflow conecta UltraStar Deluxe con una web local para organizar sesiones de karaoke. Los invitados se conectan por QR desde el móvil, buscan canciones, piden un turno y sugieren temas para ampliar la biblioteca. El anfitrión controla la cola desde el Mac. USDX muestra los marcadores y la sala de espera en el televisor.

La primera versión se probó en un Mac M1. La [guía de macOS](release/macos/LEEME.md) explica cómo iniciar una sesión. El [ADR-001](docs/decisions/ADR-001-control-local.md) documenta la integración con USDX y la [ficha del hito 2](docs/milestones/02-servicio-web-local.md) recoge las pruebas de red local.

## Construcción y pruebas

Los scripts usan una copia aislada de la revisión de USDX indicada en el [aviso de licencias](LICENCIAS.md). El empaquetado para Mac necesita las [dependencias de compilación](docs/research/00-baseline.md) instaladas.

```sh
git clone https://github.com/UltraStar-Deluxe/USDX.git ../USDX
sh release/macos/package.sh ../USDX
python3 -B experiments/local-web/test_server.py -v
```

El empaquetado deja el ZIP y su suma SHA-256 en `dist/`. La biblioteca de canciones del usuario se configura en el Mac que ejecuta Karaflow.

## Licencias

Las condiciones de los cambios en el motor y los avisos de UltraStar Deluxe están en [LICENCIAS.md](LICENCIAS.md).
