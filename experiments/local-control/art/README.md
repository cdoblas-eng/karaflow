# Recursos gráficos de Karaflow para USDX

El tema Modern usa las variantes Blue y Winter. Las dos hacen referencia a los mismos nombres para los archivos de este directorio. La compilación superpone los PNG de `Modern/` en la copia aislada de USDX. La revisión de referencia de UltraStar Deluxe y el tema Deluxe quedan intactos.

Se revisaron las referencias de las variantes y el tamaño de sus recursos raster. El conjunto sustituye 103 PNG en el tema activo. Incluye iconos del selector y los diálogos, superficies de controles, cursores y flechas, atajos, controles del editor y Jukebox, portadas y avatares genéricos, tarjetas del selector y etiquetas de dueto, barras de canto y rap, el indicador de letra, la pausa, dos efectos de notas y ocho reacciones de puntuación. Las fotos y los vídeos de la biblioteca se cargan desde cada canción. Los fondos decorativos y las texturas de otras pantallas conservan los recursos de USDX.

Los dibujos se definen en `render.swift`. Cada icono se rasteriza desde sus trazos y figuras. Los iconos del selector usan lienzos de 128 × 128 px, las texturas de notas conservan extremos y cuerpo independientes y los efectos del motor conservan 16 fotogramas por tira. Para regenerarlos en macOS, desde este directorio:

```sh
swift render.swift Modern
```

[Licencia de los recursos y del generador](../../../LICENCIAS.md).
