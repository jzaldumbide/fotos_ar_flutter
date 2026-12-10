import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ar_object.dart';
import '../models/gps_metadata.dart';
import '../models/saved_photo.dart';
import '../services/ar_overlay_renderer.dart';
import '../services/ar_sensor_service.dart';
import '../services/location_service.dart';
import '../services/photo_processor_service.dart';
import '../services/photo_storage_service.dart';
import '../widgets/ar_catalog_bar.dart';
import '../widgets/ar_interactive_stage.dart';
import '../widgets/ar_object_controls_bar.dart';
import '../widgets/gps_status_pill.dart';
import 'ar_photo_editor_screen.dart';

/// Live AR Camera viewfinder with 3D sensor-driven objects, interactive touch/mouse
/// placement, perspective AR plane grid, live GPS HUD, and gallery import fallback.
class ArCameraScreen extends StatefulWidget {
  const ArCameraScreen({
    super.key,
    required this.locationService,
    required this.sensorService,
    required this.overlayRenderer,
    required this.processorService,
    required this.storageService,
    required this.latestPhoto,
    required this.onPhotoSaved,
    required this.onOpenGallery,
  });

  final LocationService locationService;
  final ArSensorService sensorService;
  final ArOverlayRenderer overlayRenderer;
  final PhotoProcessorService processorService;
  final PhotoStorageService storageService;
  final SavedPhoto? latestPhoto;
  final ValueChanged<SavedPhoto> onPhotoSaved;
  final VoidCallback onOpenGallery;

  @override
  State<ArCameraScreen> createState() => _ArCameraScreenState();
}

class _ArCameraScreenState extends State<ArCameraScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _selectedCameraIndex = 0;

  bool _isInitializingCamera = true;
  bool _isCapturing = false;
  String? _cameraError;

  // AR scene state: starts with a floating 3D Holo Cube ready to explore.
  List<PlacedArObject> _arObjects = const [
    PlacedArObject(
      instanceId: 'ar_initial_cube',
      type: ArObjectType.holoCube,
      normalizedX: 0.5,
      normalizedY: 0.44,
      scale: 1.0,
    ),
  ];
  String? _selectedObjectId = 'ar_initial_cube';
  int _objectCounter = 1;

  bool _sensorsEnabled = true;
  bool _showPlaneGrid = true;
  ArOrientation _orientation = const ArOrientation();
  StreamSubscription<ArOrientation>? _sensorSubscription;

  GpsMetadata? _latestGps;
  LocationAccessStatus? _gpsStatus;
  bool _isAcquiringGps = true;
  StreamSubscription<GpsMetadata>? _gpsSubscription;

  late final AnimationController _animController;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();
    _initCamera();
    _initSensors();
    _initGpsTracking();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animController.dispose();
    _sensorSubscription?.cancel();
    _gpsSubscription?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      controller.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed) {
      if (_cameras.isNotEmpty) {
        _startCameraController(_cameras[_selectedCameraIndex]);
      }
      _initGpsTracking();
    }
  }

  PlacedArObject? get _selectedObject {
    if (_selectedObjectId == null) return null;
    for (final obj in _arObjects) {
      if (obj.instanceId == _selectedObjectId) return obj;
    }
    return null;
  }

  void _initSensors() {
    _sensorSubscription?.cancel();
    if (!_sensorsEnabled) {
      setState(() => _orientation = const ArOrientation());
      return;
    }

    _sensorSubscription = widget.sensorService.orientationStream().listen(
      (orientation) {
        if (!mounted || !_sensorsEnabled) return;
        setState(() => _orientation = orientation);
      },
      onError: (_) {},
    );
  }

  Future<void> _initCamera() async {
    setState(() {
      _isInitializingCamera = true;
      _cameraError = null;
    });

    try {
      final cameras = await availableCameras();
      if (!mounted) return;

      if (cameras.isEmpty) {
        setState(() {
          _cameras = const [];
          _isInitializingCamera = false;
          _cameraError = 'Sin cámara detectada. Puedes importar una foto para aplicar AR.';
        });
        return;
      }

      final backIndex = cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      _cameras = cameras;
      _selectedCameraIndex = backIndex >= 0 ? backIndex : 0;
      await _startCameraController(_cameras[_selectedCameraIndex]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isInitializingCamera = false;
        _cameraError = 'No se pudo iniciar la cámara: $error';
      });
    }
  }

  Future<void> _startCameraController(CameraDescription description) async {
    final previous = _controller;
    _controller = null;
    await previous?.dispose();

    final controller = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _isInitializingCamera = false;
        _cameraError = null;
      });
    } catch (error) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _isInitializingCamera = false;
        _cameraError = 'Error al abrir la cámara: $error';
      });
    }
  }

  Future<void> _initGpsTracking() async {
    setState(() => _isAcquiringGps = true);
    final status = await widget.locationService.ensurePermission();
    if (!mounted) return;

    setState(() => _gpsStatus = status);

    if (status != LocationAccessStatus.granted) {
      setState(() => _isAcquiringGps = false);
      return;
    }

    await _gpsSubscription?.cancel();
    _gpsSubscription = widget.locationService.positionStream().listen(
      (gps) {
        if (!mounted) return;
        setState(() {
          _latestGps = gps;
          _isAcquiringGps = false;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _isAcquiringGps = false);
      },
    );

    final initial = await widget.locationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      if (initial.hasLocation) _latestGps = initial.gps;
      _gpsStatus = initial.status;
      _isAcquiringGps = false;
    });
  }

  Future<void> _handleGpsPillTap() async {
    if (kIsWeb &&
        (_gpsStatus == LocationAccessStatus.serviceDisabled ||
            _gpsStatus == LocationAccessStatus.deniedForever)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Habilita el permiso de ubicación en la barra de direcciones del navegador y toca de nuevo.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _initGpsTracking();
      return;
    }

    if (_gpsStatus == LocationAccessStatus.serviceDisabled) {
      await widget.locationService.openLocationSettings();
      return;
    }
    if (_gpsStatus == LocationAccessStatus.deniedForever) {
      await widget.locationService.openAppSettings();
      return;
    }
    await _initGpsTracking();
  }

  void _addArObject(ArObjectType type) {
    final offset = (_arObjects.length % 4) * 0.05;
    final id = 'ar_${_objectCounter++}';
    final placed = PlacedArObject(
      instanceId: id,
      type: type,
      normalizedX: (0.5 + offset - 0.05).clamp(0.2, 0.8),
      normalizedY: (0.44 + offset - 0.05).clamp(0.2, 0.8),
      scale: type.defaultScale,
    );
    setState(() {
      _arObjects = [..._arObjects, placed];
      _selectedObjectId = id;
    });
  }

  void _updateArObject(PlacedArObject updated) {
    setState(() {
      _arObjects = _arObjects
          .map((item) => item.instanceId == updated.instanceId ? updated : item)
          .toList();
    });
  }

  void _removeSelectedObject() {
    if (_selectedObjectId == null) return;
    setState(() {
      _arObjects =
          _arObjects.where((o) => o.instanceId != _selectedObjectId).toList();
      _selectedObjectId = _arObjects.isNotEmpty ? _arObjects.last.instanceId : null;
    });
  }

  Future<void> _editSelectedLabel() async {
    final target = _selectedObject;
    if (target == null) return;
    final ctrl = TextEditingController(text: target.customLabel ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Etiqueta para ${target.type.label}'),
        content: TextField(
          controller: ctrl,
          maxLength: 28,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Ej. Mirador / Proyecto AR',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(ctrl.text.trim()),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (result != null && mounted) {
      _updateArObject(target.copyWith(customLabel: result));
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isCapturing) return;
    setState(() {
      _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
      _isInitializingCamera = true;
    });
    await _startCameraController(_cameras[_selectedCameraIndex]);
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      return;
    }

    setState(() => _isCapturing = true);
    try {
      final capturedAt = DateTime.now();
      final phaseSnapshot = _animController.value;
      final orientationSnapshot = _orientation;
      final objectsSnapshot = List<PlacedArObject>.from(_arObjects);

      final xFile = await controller.takePicture();
      final bytes = await xFile.readAsBytes();

      var gps = _latestGps;
      if (gps == null && _gpsStatus == LocationAccessStatus.granted) {
        final quickFix = await widget.locationService.getCurrentLocation();
        gps = quickFix.gps;
      }

      if (!mounted) return;
      await _openEditor(
        bytes: bytes,
        objects: objectsSnapshot,
        orientation: orientationSnapshot,
        phase: phaseSnapshot,
        gps: gps,
        capturedAt: capturedAt,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo tomar la foto: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 96,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      var gps = _latestGps;
      if (gps == null) {
        final fix = await widget.locationService.getCurrentLocation();
        gps = fix.gps;
      }

      if (!mounted) return;
      await _openEditor(
        bytes: bytes,
        objects: List<PlacedArObject>.from(_arObjects),
        orientation: _orientation,
        phase: _animController.value,
        gps: gps,
        capturedAt: DateTime.now(),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo importar la imagen: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEditor({
    required Uint8List bytes,
    required List<PlacedArObject> objects,
    required ArOrientation orientation,
    required double phase,
    required GpsMetadata? gps,
    required DateTime capturedAt,
  }) async {
    final saved = await Navigator.of(context).push<SavedPhoto>(
      MaterialPageRoute(
        builder: (_) => ArPhotoEditorScreen(
          sourceBytes: bytes,
          initialObjects: objects,
          initialOrientation: orientation,
          initialAnimationPhase: phase,
          initialGps: gps,
          capturedAt: capturedAt,
          locationService: widget.locationService,
          overlayRenderer: widget.overlayRenderer,
          processorService: widget.processorService,
          storageService: widget.storageService,
        ),
      ),
    );

    if (saved != null && mounted) {
      widget.onPhotoSaved(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final hasCamera = controller != null && controller.value.isInitialized;
    final selected = _selectedObject;

    return Scaffold(
      backgroundColor: const Color(0xFF070B14),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (hasCamera)
            Center(child: CameraPreview(controller))
          else if (_isInitializingCamera)
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(
                    'Iniciando cámara AR...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.2),
                  radius: 1.1,
                  colors: [Color(0xFF132238), Color(0xFF070B14)],
                ),
              ),
              child: Align(
                alignment: const Alignment(0, -0.62),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _cameraError ?? 'Modo vista previa AR (sin cámara)',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _initCamera,
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('Reintentar'),
                          ),
                          FilledButton.icon(
                            onPressed: _pickFromGallery,
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 18,
                            ),
                            label: const Text('Elegir foto y aplicar AR'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Live interactive 3D AR Object Overlay Layer
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _animController,
              builder: (context, _) {
                return ArInteractiveStage(
                  objects: _arObjects,
                  orientation: _orientation,
                  animationPhase: _animController.value,
                  selectedInstanceId: _selectedObjectId,
                  onSelect: (id) => setState(() => _selectedObjectId = id),
                  onUpdateObject: _updateArObject,
                  gps: _latestGps,
                  showPlaneGrid: _showPlaneGrid,
                  applyParallax: _sensorsEnabled,
                );
              },
            ),
          ),

          // Top HUD bar: Sensors toggle, AR Grid toggle, GPS Pill, Switch Camera
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    _HudToggleButton(
                      icon: Icons.screen_rotation_outlined,
                      tooltip: _sensorsEnabled
                          ? 'Sensores 3D AR activos'
                          : 'Sensores 3D AR pausados',
                      active: _sensorsEnabled,
                      onPressed: () {
                        setState(() => _sensorsEnabled = !_sensorsEnabled);
                        _initSensors();
                      },
                    ),
                    const SizedBox(width: 8),
                    _HudToggleButton(
                      icon: Icons.grid_4x4,
                      tooltip: 'Cuadrícula de plano AR',
                      active: _showPlaneGrid,
                      onPressed: () =>
                          setState(() => _showPlaneGrid = !_showPlaneGrid),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Center(
                        child: GpsStatusPill(
                          gps: _latestGps,
                          isLoading: _isAcquiringGps,
                          status: _gpsStatus,
                          onTap: _handleGpsPillTap,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _HudToggleButton(
                      icon: Icons.cameraswitch_outlined,
                      tooltip: 'Cambiar cámara',
                      active: false,
                      onPressed: _cameras.length > 1 ? _switchCamera : null,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom controls: Selected object mini-bar + AR Object Catalog + Capture Row
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.only(top: 10, bottom: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.72),
                    Colors.black.withValues(alpha: 0.94),
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ArObjectControlsBar(
                        selected: selected,
                        onScaleDown: () => _updateArObject(
                          selected.copyWith(
                            scale: (selected.scale - 0.15).clamp(0.35, 2.8),
                          ),
                        ),
                        onScaleUp: () => _updateArObject(
                          selected.copyWith(
                            scale: (selected.scale + 0.15).clamp(0.35, 2.8),
                          ),
                        ),
                        onRotateLeft: () => _updateArObject(
                          selected.copyWith(
                            rotationZ: selected.rotationZ - 0.2,
                          ),
                        ),
                        onRotateRight: () => _updateArObject(
                          selected.copyWith(
                            rotationZ: selected.rotationZ + 0.2,
                          ),
                        ),
                        onEditLabel:
                            (selected.type == ArObjectType.gpsPin ||
                                selected.type == ArObjectType.hudCard)
                            ? _editSelectedLabel
                            : null,
                        onRemoveSelected: _removeSelectedObject,
                        onClearAll: () => setState(() {
                          _arObjects = [];
                          _selectedObjectId = null;
                        }),
                      ),
                    ),
                  ArCatalogBar(
                    onAddObject: _addArObject,
                    activeTypes: _arObjects.map((o) => o.type).toSet(),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _HudToggleButton(
                          icon: Icons.add_photo_alternate_outlined,
                          tooltip: 'Importar foto y sobreponer AR',
                          active: false,
                          size: 48,
                          onPressed: _pickFromGallery,
                        ),
                        GestureDetector(
                          onTap: hasCamera && !_isCapturing
                              ? _capturePhoto
                              : null,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            width: 76,
                            height: 76,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: hasCamera
                                    ? const Color(0xFF00E5FF)
                                    : Colors.white30,
                                width: 4,
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _isCapturing
                                    ? Colors.white54
                                    : (hasCamera
                                          ? Colors.white
                                          : Colors.white24),
                              ),
                              child: _isCapturing
                                  ? const Padding(
                                      padding: EdgeInsets.all(18),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.black,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: widget.onOpenGallery,
                          child: Container(
                            width: 48,
                            height: 48,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(
                                  0xFF00E5FF,
                                ).withValues(alpha: 0.5),
                                width: 1.5,
                              ),
                            ),
                            child: widget.latestPhoto != null
                                ? widget.storageService.buildPhotoImage(
                                    widget.latestPhoto!,
                                    fit: BoxFit.cover,
                                  )
                                : const Icon(
                                    Icons.photo_library_outlined,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HudToggleButton extends StatelessWidget {
  const _HudToggleButton({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onPressed,
    this.size = 40,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? const Color(0xFF00E5FF).withValues(alpha: 0.24)
            : Colors.black.withValues(alpha: 0.58),
        shape: CircleBorder(
          side: BorderSide(
            color: active
                ? const Color(0xFF00E5FF)
                : Colors.white.withValues(alpha: 0.18),
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: 20,
              color: onPressed == null
                  ? Colors.white30
                  : (active ? const Color(0xFF00E5FF) : Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
