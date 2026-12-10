<div align="center">

# 📸 Fotos AR — Flutter

### Fotografía interactiva, sensores móviles y gráficos 3D

![Flutter](https://img.shields.io/badge/Flutter-SDK-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.14%2B-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-3DDC84?logo=android&logoColor=white)
![iOS](https://img.shields.io/badge/iOS-000000?logo=apple&logoColor=white)
![Web](https://img.shields.io/badge/Web-4285F4?logo=googlechrome&logoColor=white)
![Version](https://img.shields.io/badge/Versión-1.0.0-blueviolet)

**Captura · Personaliza · Geolocaliza · Guarda**

Proyecto educativo de desarrollo de aplicaciones móviles.

</div>

---

## 📖 Descripción

Fotos AR combina la cámara del dispositivo con elementos gráficos interactivos que reaccionan al movimiento del teléfono. El usuario puede construir una escena, modificar sus elementos y generar una fotografía JPEG que conserva tanto la composición visual como información de contexto geográfico y de orientación.

El proyecto permite estudiar cómo integrar hardware, interfaces gráficas, procesamiento de imágenes y almacenamiento en una aplicación Flutter multiplataforma.

> **Alcance técnico:** se trata de una experiencia AR basada en sensores y superposición gráfica con proyección 3D. No debe confundirse con un sistema de seguimiento espacial mediante ARCore, ARKit o SLAM: no se garantiza el anclaje de objetos a superficies físicas ni la detección del entorno.

## 📑 Contenido

- [Funcionalidades](#-funcionalidades)
- [Catálogo de objetos](#-catálogo-de-objetos)
- [Arquitectura](#-arquitectura)
- [Sensores y fundamentos](#-sensores-y-fundamentos)
- [Tecnologías](#-tecnologías)
- [Instalación y ejecución](#-instalación-y-ejecución)
- [Uso de la aplicación](#-uso-de-la-aplicación)
- [Metadatos y privacidad](#-metadatos-y-privacidad)
- [Estructura del proyecto](#-estructura-del-proyecto)
- [Pruebas](#-pruebas)
- [Retos de aprendizaje](#-retos-de-aprendizaje)

## ✨ Funcionalidades

| Función | Descripción |
|---|---|
| 📷 Cámara | Vista previa y captura fotográfica |
| 🧭 Movimiento | Orientación de la escena mediante sensores |
| 🧊 Gráficos | Ocho tipos de elementos visuales combinables |
| 👆 Gestos | Traslación, escala y rotación de objetos |
| 🎨 Edición | Ajustes sobre la imagen capturada |
| 📍 GPS | Información geográfica cuando está disponible |
| 💾 Exportación | JPEG con elementos gráficos integrados y metadatos |
| 🖼️ Galería | Consulta de fotografías e información asociada |

## 🧩 Catálogo de objetos

| Objeto | Aplicación visual |
|---|---|
| 🧊 Cubo 3D | Geometría holográfica |
| 💎 Cristal 3D | Octaedro facetado |
| 🪐 Saturno 3D | Planeta con anillo |
| 📍 Pin GPS 3D | Indicador geográfico |
| 🤖 Bot AR | Personaje robótico |
| 👑 Corona | Decoración para retratos |
| 🕶️ Gafas Cyber | Accesorio futurista |
| 📊 Tarjeta HUD | Panel de información y texto |

## 🏗️ Arquitectura

La siguiente vista conceptual resume la separación entre interfaz, adquisición de datos, renderizado y persistencia.

```mermaid
flowchart TD
    U[Usuario] --> UI[Pantallas y widgets Flutter]
    C[Cámara] --> UI
    A[Acelerómetro y giroscopio] --> S[ArSensorService]
    G[GPS] --> L[LocationService]
    S --> UI
    L --> UI
    UI --> M[Modelos de escena AR]
    M --> R[Matemática 3D y CustomPainter]
    R --> V[Vista previa]
    R --> O[Renderizado fuera de pantalla]
    UI --> F[Fotografía capturada]
    F --> P[Procesamiento de imagen]
    O --> P
    L --> P
    S --> P
    P --> J[JPEG compuesto y EXIF]
    J --> T[Servicio de almacenamiento]
    T --> N[Android / iOS: archivos y álbum]
    T --> W[Web: sesión y descarga]
    T --> D[Galería de la aplicación]
```

### Flujo de captura

```mermaid
sequenceDiagram
    actor U as Usuario
    participant C as Cámara AR
    participant E as Editor
    participant R as Renderizador
    participant P as Procesador
    participant S as Almacenamiento
    U->>C: Seleccionar y manipular objetos
    U->>C: Capturar fotografía
    C->>E: Imagen y escena AR
    U->>E: Ajustar y guardar
    E->>R: Renderizar capa transparente
    R->>P: Capa gráfica
    E->>P: Fotografía y metadatos
    P->>S: JPEG compuesto
    S-->>U: Fotografía guardada
```

## 🧭 Sensores y fundamentos

| Componente | Qué mide o aporta | Uso en el proyecto |
|---|---|---|
| Acelerómetro | Aceleración en tres ejes, incluida la contribución gravitatoria en la lectura convencional | Estimar inclinación |
| Giroscopio | Velocidad angular en tres ejes | Responder a cambios de orientación |
| GPS / localización | Posición estimada, precisión y eventualmente altitud | Contexto geográfico |
| Cámara | Imagen del entorno | Fondo de la composición |

El acelerómetro no mide directamente ángulos y el giroscopio no proporciona por sí solo una orientación absoluta. Las estimaciones pueden presentar ruido y deriva.

### Orientación y renderizado

- **Pitch:** inclinación hacia adelante o atrás.
- **Roll:** inclinación lateral.
- **Yaw:** giro alrededor del eje vertical, según la convención adoptada.

El motor utiliza rotaciones de Euler, proyección en perspectiva, iluminación y ordenamiento de caras por profundidad. Flutter permite dibujar la escena con `CustomPainter` y generar una capa de imagen mediante `ui.PictureRecorder`. La composición final combina esa capa con la fotografía original; los elementos dejan de ser editables individualmente en el JPEG exportado.

## 🛠️ Tecnologías

Dependencias declaradas en `pubspec.yaml`:

| Paquete | Versión declarada | Propósito |
|---|---|---|
| [material_ui](https://pub.dev/packages/material_ui) | ^1.1.0 | Interfaz Material |
| [camera](https://pub.dev/packages/camera) | ^0.11.1 | Cámara |
| [sensors_plus](https://pub.dev/packages/sensors_plus) | ^6.1.2 | Sensores de movimiento |
| [geolocator](https://pub.dev/packages/geolocator) | ^14.0.0 | Localización |
| [image](https://pub.dev/packages/image) | ^4.5.4 | Procesamiento de imágenes |
| [path_provider](https://pub.dev/packages/path_provider) | ^2.1.5 | Directorios locales |
| [path](https://pub.dev/packages/path) | ^1.9.1 | Rutas de archivos |
| [gal](https://pub.dev/packages/gal) | ^2.3.1 | Exportación a galería |
| [image_picker](https://pub.dev/packages/image_picker) | ^1.1.2 | Selección de imágenes |
| [intl](https://pub.dev/packages/intl) | ^0.20.2 | Formatos regionales |
| [web](https://pub.dev/packages/web) | ^1.1.0 | APIs del navegador |

## 🚀 Instalación y ejecución

### 1. Requisitos

- Git y [Flutter SDK](https://docs.flutter.dev/get-started/install) con Dart compatible con `^3.14.0`.
- VS Code con extensiones Flutter y Dart, o Android Studio.
- Android SDK para Android; macOS y Xcode para iOS; Chrome para Web.
- Preferiblemente un teléfono físico con cámara y sensores de movimiento.

```bash
flutter --version
flutter doctor -v
```

### 2. Clonar y preparar

```bash
git clone https://github.com/jzaldumbide/fotos_ar_flutter.git
cd fotos_ar_flutter
flutter pub get
code .
```

### 3. Ejecutar en Android o iOS

Conecta el dispositivo, habilita la depuración USB en Android o configura la firma y confianza del dispositivo en iOS.

```bash
flutter devices
flutter run
```

Si aparecen varios dispositivos, utiliza `flutter run -d ID_DEL_DISPOSITIVO`.

### 4. Ejecutar en Web

```bash
flutter run -d chrome
```

La cámara y la geolocalización requieren un contexto seguro (HTTPS o localhost). La disponibilidad de sensores depende del navegador, hardware y permisos.

### 5. Generar APK para Android

```bash
flutter build apk --release
```

Archivo esperado: `build/app/outputs/flutter-apk/app-release.apk`.

Para instalarlo en un teléfono conectado mediante ADB:

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Para preparar un Android App Bundle: `flutter build appbundle --release`. La publicación requiere configurar la firma de distribución.

### 6. Compilar para Web o iOS

```bash
flutter build web
# Solo en macOS con Xcode configurado:
flutter build ios --release
```

La salida Web se encuentra en `build/web/`. La distribución iOS requiere configuración de firma de Apple.

## 📱 Uso de la aplicación

1. Abrir la cámara AR y conceder los permisos necesarios.
2. Elegir un elemento del catálogo y colocarlo en la escena.
3. Inclinar el teléfono para observar la respuesta de los gráficos.
4. Arrastrar, escalar o rotar los objetos; añadir otros si se desea.
5. Capturar la fotografía y realizar los ajustes finales en el editor.
6. Guardar y consultar la imagen desde la galería.
7. Abrir el detalle de la fotografía para revisar la información disponible.

| Plataforma | Destino de guardado |
|---|---|
| Android / iOS | Almacenamiento de la aplicación y exportación al álbum `FotosAR` |
| Web | Galería de sesión y descarga `FOTO_AR_*.jpg` |

## 📍 Metadatos y privacidad

EXIF permite incorporar información adicional dentro de un archivo JPEG. El proyecto contempla los siguientes campos:

| Campo | Información |
|---|---|
| `GPSLatitude`, `GPSLongitude` | Coordenadas geográficas |
| `GPSAltitude` | Altitud disponible |
| `GPSDateStamp`, `GPSTimeStamp` | Fecha y hora GPS |
| `DateTimeOriginal` | Fecha y hora de captura |
| `Software` | Aplicación de procesamiento |
| `UserComment` | Contexto de la escena AR, orientación y datos complementarios |

> **Privacidad:** compartir una fotografía puede revelar la ubicación donde fue tomada. Revise o elimine los metadatos sensibles antes de publicar imágenes. Algunas plataformas eliminan EXIF al recomprimir fotografías.

## 📂 Estructura del proyecto

```text
fotos_ar_flutter/
├── android/
├── ios/
├── web/
├── lib/
│   ├── main.dart
│   ├── ar/
│   │   ├── ar_3d_math.dart
│   │   └── ar_object_painter.dart
│   ├── models/
│   │   ├── ar_object.dart
│   │   ├── gps_metadata.dart
│   │   └── saved_photo.dart
│   ├── services/
│   │   ├── ar_overlay_renderer.dart
│   │   ├── ar_sensor_service.dart
│   │   ├── location_service.dart
│   │   ├── photo_processor_service.dart
│   │   ├── photo_storage_service.dart
│   │   └── storage/
│   │       ├── photo_storage_io.dart
│   │       └── photo_storage_web.dart
│   ├── screens/
│   │   ├── home_screen.dart
│   │   ├── ar_camera_screen.dart
│   │   ├── ar_photo_editor_screen.dart
│   │   ├── gallery_screen.dart
│   │   └── photo_detail_screen.dart
│   └── widgets/
│       ├── ar_catalog_bar.dart
│       ├── ar_interactive_stage.dart
│       ├── ar_object_controls_bar.dart
│       └── gps_status_pill.dart
├── test/
│   └── widget_test.dart
├── pubspec.yaml
└── README.md
```

| Directorio | Responsabilidad |
|---|---|
| `ar/` | Matemática y dibujo de la escena |
| `models/` | Representación de objetos, fotografías y metadatos |
| `services/` | Integración con hardware, procesamiento y almacenamiento |
| `screens/` | Pantallas y navegación |
| `widgets/` | Componentes reutilizables |

## 🧪 Pruebas

```bash
flutter analyze
flutter test
```

### Lista de verificación en dispositivo físico

- [ ] La cámara se inicia correctamente.
- [ ] Los objetos responden al movimiento y a los gestos.
- [ ] Se pueden combinar varios elementos.
- [ ] El editor conserva la posición de los objetos.
- [ ] El JPEG exportado contiene la composición visual.
- [ ] Los campos EXIF esperados aparecen cuando los datos están disponibles.
- [ ] La aplicación gestiona permisos denegados y sensores no disponibles.
- [ ] El comportamiento de guardado corresponde a la plataforma.

## 🔧 Solución de problemas

| Problema | Acción sugerida |
|---|---|
| Incompatibilidad del SDK | Revisar `flutter --version` y la restricción en `pubspec.yaml` |
| No aparece el teléfono | Ejecutar `flutter devices` y revisar la conexión y permisos |
| Cámara no disponible | Revisar permisos y cerrar otras aplicaciones que la utilicen |
| GPS sin datos | Activar localización y comprobar permisos y señal |
| Objetos no reaccionan | Probar en un dispositivo físico con sensores compatibles |
| Error de compilación | Ejecutar `flutter doctor -v`, revisar el error y, si procede, `flutter clean` y `flutter pub get` |

## 🎓 Retos de aprendizaje

Las siguientes son propuestas de ampliación, no funcionalidades ya implementadas:

1. Crear un nuevo objeto 3D y añadirlo al catálogo.
2. Incorporar un modo de calibración de orientación.
3. Comparar el acelerómetro convencional con el acelerómetro de usuario.
4. Añadir un interruptor para exportar imágenes sin coordenadas GPS.
5. Diseñar un filtro de fotografías por fecha o ubicación.
6. Investigar las diferencias entre este motor y ARCore o ARKit.

## 👨‍💻 Autor

**Juan Pablo Zaldumbide** — Desarrollo de aplicaciones móviles.

- [Perfil de GitHub](https://github.com/jzaldumbide)
- [Repositorio del proyecto](https://github.com/jzaldumbide/fotos_ar_flutter)

## 📄 Licencia

El repositorio consultado no contiene un archivo `LICENSE`. La visibilidad pública del código no implica por sí sola una licencia de reutilización o redistribución.

---

<div align="center">

**Flutter · Dart · Sensores · Fotografía computacional**

</div>
