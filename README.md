# Fotos AR (`fotos_ar_flutter`)

![Flutter](https://img.shields.io/badge/Flutter-3.50%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.14%2B-0175C2?logo=dart&logoColor=white)
![Platforms](https://img.shields.io/badge/Plataformas-Android%20%7C%20iOS%20%7C%20Web-3DDC84)
![AR](https://img.shields.io/badge/AR-3D%20Gyro%20%2B%20EXIF%20GPS-00E5FF)

Aplicación multiplataforma en **Flutter** (Android, iOS y Web) para tomar fotografías con **Realidad Aumentada interactiva**: superpone objetos 3D y gráficos AR guiados por giroscopio y acelerómetro sobre la cámara en vivo, permite moverlos, escalarlos, rotarlos y combinar múltiples objetos, los compone directamente en el archivo JPEG final e incrusta la metadata **EXIF 2.3** (GPS + escena AR).

---

## Características principales

- **Motor 3D AR con sensores en tiempo real (`sensors_plus`)**:
  - Proyección en perspectiva 3D con matrices de rotación Euler (*pitch*, *yaw*, *roll*), ordenamiento de caras por profundidad (*Painter's Algorithm*) e iluminación direccional.
  - Efecto de paralaje espacial y cuadrícula de plano AR opcional que responde a la inclinación física del teléfono.
- **Catálogo de 8 objetos de Realidad Aumentada**:
  - **Cubo 3D**: cubo holográfico rotatorio con caras translúcidas iluminadas y aristas neón.
  - **Cristal 3D**: octaedro facetado flotante con reflejos violeta/magenta.
  - **Saturno 3D**: esfera sombreada con anillo orbital dividido en plano trasero y delantero.
  - **Pin GPS 3D**: marcador geoespacial flotante con ondas radar y etiqueta de coordenadas en vivo.
  - **Bot AR**: asistente robótico flotante con ojos LED que reaccionan a la orientación del sensor.
  - **Corona**: corona dorada con gemas ideal para retratos y *selfies*.
  - **Gafas Cyber**: visor neón estilo cyberpunk con destello animado.
  - **Tarjeta HUD**: panel holográfico con telemetría GPS, inclinación *pitch/roll* y texto personalizable.
- **Manipulación directa e intuitiva**:
  - Coloca uno o varios objetos simultáneamente sobre la escena.
  - Arrastra con un dedo o ratón para mover, pellizca para escalar, gira con dos dedos para rotar o usa la barra rápida de controles (tamaño, rotación, texto personalizado, eliminar).
- **Editor AR post-captura y composición exacta**:
  - Permite afinar la posición y escala de los objetos sobre la fotografía ya congelada antes de guardarla.
  - Renderiza la capa AR con el mismo `ArScenePainter` a resolución proporcional del JPEG mediante `ui.PictureRecorder` y realiza la composición alfa en un *isolate* en segundo plano.
- **Metadata EXIF 2.3 + Guardado multiplataforma**:
  - Incrusta `GPSLatitude` / `GPSLongitude` (formato racional DMS), `GPSAltitude`, `GPSTimeStamp`, `GPSDateStamp`, `DateTimeOriginal`, `Software` y `UserComment` (lista de objetos AR, ángulos del sensor, nota y precisión).
  - En **Android / iOS**: guarda copia en la galería interna de la app y exporta al álbum **`FotosAR`** del dispositivo.
  - En **Web**: guarda en la galería de sesión y descarga automáticamente el archivo `FOTO_AR_*.jpg` con toda su metadata EXIF.

---

## Estructura del proyecto

```text
fotos_ar_flutter/
├── lib/
│   ├── main.dart
│   ├── ar/
│   │   ├── ar_3d_math.dart                  # Vectores 3D, rotación Euler y proyección perspectiva
│   │   └── ar_object_painter.dart           # Renderizado de los 8 objetos AR y cuadrícula de plano
│   ├── models/
│   │   ├── ar_object.dart                   # Catálogo ArObjectType, ArOrientation y PlacedArObject
│   │   ├── gps_metadata.dart                # Modelos GPS y PhotoExifMetadata con telemetría AR
│   │   └── saved_photo.dart                 # Modelo multiplataforma de foto guardada
│   ├── services/
│   │   ├── ar_overlay_renderer.dart         # Rasterización offscreen a PNG transparente (PictureRecorder)
│   │   ├── ar_sensor_service.dart           # Stream suavizado de acelerómetro y giroscopio
│   │   ├── location_service.dart            # Permisos y stream GPS multiplataforma
│   │   ├── photo_processor_service.dart     # Composición JPEG + lectura/escritura EXIF 2.3
│   │   ├── photo_storage_service.dart       # Fachada condicional io/web
│   │   └── storage/
│   │       ├── photo_storage_io.dart        # Android / iOS (archivos locales + álbum FotosAR)
│   │       └── photo_storage_web.dart       # Web (memoria de sesión + descarga Blob JPEG)
│   ├── screens/
│   │   ├── home_screen.dart                 # Navegación Cámara AR / Galería
│   │   ├── ar_camera_screen.dart            # Cámara en vivo con escena AR, sensores y HUD
│   │   ├── ar_photo_editor_screen.dart      # Ajuste final de objetos AR y guardado
│   │   ├── gallery_screen.dart              # Galería de fotos AR con badges
│   │   └── photo_detail_screen.dart         # Visor zoomable e inspector EXIF/AR
│   └── widgets/
│       ├── ar_catalog_bar.dart              # Selector horizontal de objetos AR
│       ├── ar_interactive_stage.dart        # Gestos de mover, escalar y rotar sobre la escena
│       ├── ar_object_controls_bar.dart      # Controles rápidos de tamaño, rotación y etiqueta
│       └── gps_status_pill.dart             # Píldora HUD de estado GPS
└── test/
    └── widget_test.dart                     # Pruebas de matemática 3D, composición, EXIF y widgets
```

---

## Ejecución

```bash
cd fotos_ar_flutter
flutter pub get

# En dispositivo móvil (Android / iOS)
flutter run

# En navegador Chrome (Web)
flutter run -d chrome

# Compilar versión Web
flutter build web
```

## Pruebas

```bash
flutter analyze
flutter test
```
