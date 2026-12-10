import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../models/ar_object.dart';
import '../models/gps_metadata.dart';
import '../models/saved_photo.dart';
import '../services/ar_overlay_renderer.dart';
import '../services/location_service.dart';
import '../services/photo_processor_service.dart';
import '../services/photo_storage_service.dart';
import '../widgets/ar_catalog_bar.dart';
import '../widgets/ar_interactive_stage.dart';
import '../widgets/ar_object_controls_bar.dart';

/// Post-capture AR editor: lets the user fine-tune object positions, scale, rotation,
/// add/remove AR objects, adjust custom labels, refresh GPS, and bake everything into a JPEG.
class ArPhotoEditorScreen extends StatefulWidget {
  const ArPhotoEditorScreen({
    super.key,
    required this.sourceBytes,
    required this.initialObjects,
    required this.initialOrientation,
    required this.initialAnimationPhase,
    required this.initialGps,
    required this.capturedAt,
    required this.locationService,
    required this.overlayRenderer,
    required this.processorService,
    required this.storageService,
    this.initialIncludeGrid = false,
  });

  final Uint8List sourceBytes;
  final List<PlacedArObject> initialObjects;
  final ArOrientation initialOrientation;
  final double initialAnimationPhase;
  final GpsMetadata? initialGps;
  final DateTime capturedAt;
  final LocationService locationService;
  final ArOverlayRenderer overlayRenderer;
  final PhotoProcessorService processorService;
  final PhotoStorageService storageService;
  final bool initialIncludeGrid;

  @override
  State<ArPhotoEditorScreen> createState() => _ArPhotoEditorScreenState();
}

class _ArPhotoEditorScreenState extends State<ArPhotoEditorScreen> {
  late List<PlacedArObject> _objects;
  late ImageDimensions _dimensions;
  late ArOrientation _orientation;
  late bool _includeGrid;

  String? _selectedId;
  GpsMetadata? _gps;
  bool _isRefreshingGps = false;
  bool _isSaving = false;
  bool _exportToGalleryOrDownload = true;
  int _nextObjectCounter = 100;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _objects = List<PlacedArObject>.from(widget.initialObjects);
    _selectedId = _objects.isNotEmpty ? _objects.last.instanceId : null;
    _orientation = widget.initialOrientation;
    _includeGrid = widget.initialIncludeGrid;
    _gps = widget.initialGps;
    _dimensions = widget.processorService.inspectUprightDimensions(
      widget.sourceBytes,
    );
    if (_gps == null) {
      _refreshGps();
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  PlacedArObject? get _selectedObject {
    if (_selectedId == null) return null;
    for (final obj in _objects) {
      if (obj.instanceId == _selectedId) return obj;
    }
    return null;
  }

  Future<void> _refreshGps() async {
    if (_isRefreshingGps) return;
    setState(() => _isRefreshingGps = true);
    final res = await widget.locationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _isRefreshingGps = false;
      if (res.hasLocation) _gps = res.gps;
    });
  }

  void _addObject(ArObjectType type) {
    final offset = (_objects.length % 4) * 0.05;
    final id = 'ar_${_nextObjectCounter++}';
    final placed = PlacedArObject(
      instanceId: id,
      type: type,
      normalizedX: (0.5 + offset - 0.05).clamp(0.2, 0.8),
      normalizedY: (0.45 + offset - 0.05).clamp(0.2, 0.8),
      scale: type.defaultScale,
    );
    setState(() {
      _objects = [..._objects, placed];
      _selectedId = id;
    });
  }

  void _updateObject(PlacedArObject updated) {
    setState(() {
      _objects = _objects
          .map((item) => item.instanceId == updated.instanceId ? updated : item)
          .toList();
    });
  }

  void _removeSelected() {
    if (_selectedId == null) return;
    setState(() {
      _objects = _objects.where((o) => o.instanceId != _selectedId).toList();
      _selectedId = _objects.isNotEmpty ? _objects.last.instanceId : null;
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
            hintText: 'Ej. Quito, Ecuador / Mi Evento',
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
      _updateObject(target.copyWith(customLabel: result));
    }
  }

  Future<void> _savePhoto() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    try {
      final overlayPng = await widget.overlayRenderer.renderOverlayPng(
        targetWidth: _dimensions.width,
        targetHeight: _dimensions.height,
        objects: _objects,
        orientation: _orientation,
        animationPhase: widget.initialAnimationPhase,
        gps: _gps,
        includePlaneGrid: _includeGrid,
        applyParallax: false,
      );

      final arLabels = _objects.map((o) => o.type.label).toList();
      final finalJpeg = await widget.processorService.compositeAndEmbedMetadata(
        sourceBytes: widget.sourceBytes,
        overlayPngBytes: overlayPng,
        arObjectLabels: arLabels,
        gps: _gps,
        sensorPitchDeg: _orientation.pitchDegrees,
        sensorRollDeg: _orientation.rollDegrees,
        note: _noteController.text,
        capturedAt: widget.capturedAt,
      );

      final outcome = await widget.storageService.saveProcessedJpeg(
        jpegBytes: finalJpeg,
        exportToDeviceGallery: _exportToGalleryOrDownload,
      );

      if (!mounted) return;

      final String message;
      if (kIsWeb) {
        message = (_exportToGalleryOrDownload && outcome.exportedToDeviceGallery)
            ? 'Foto AR guardada y JPEG descargado con metadata EXIF.'
            : 'Foto AR guardada en la galería de la sesión.';
      } else if (_exportToGalleryOrDownload && outcome.exportedToDeviceGallery) {
        message = 'Foto AR guardada con metadata EXIF en la app y en tu galería.';
      } else {
        message = 'Foto AR guardada en la app con metadata EXIF.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
      Navigator.of(context).pop<SavedPhoto>(outcome.savedPhoto);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al componer la foto AR: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selectedObject;
    final aspectRatio = _dimensions.width / math.max(1, _dimensions.height);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustar escena AR'),
        actions: [
          IconButton(
            tooltip: 'Incluir cuadrícula AR',
            onPressed: () => setState(() => _includeGrid = !_includeGrid),
            icon: Icon(
              Icons.grid_4x4,
              color: _includeGrid ? scheme.primary : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _isSaving ? null : _savePhoto,
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_alt, size: 18),
              label: Text(_isSaving ? 'Guardando...' : 'Guardar'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: AspectRatio(
                      aspectRatio: aspectRatio,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(
                            widget.sourceBytes,
                            fit: BoxFit.fill,
                          ),
                          ArInteractiveStage(
                            objects: _objects,
                            orientation: _orientation,
                            animationPhase: widget.initialAnimationPhase,
                            selectedInstanceId: _selectedId,
                            onSelect: (id) => setState(() => _selectedId = id),
                            onUpdateObject: _updateObject,
                            gps: _gps,
                            showPlaneGrid: _includeGrid,
                            applyParallax: false,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (selected != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ArObjectControlsBar(
                  selected: selected,
                  onScaleDown: () => _updateObject(
                    selected.copyWith(
                      scale: (selected.scale - 0.15).clamp(0.35, 2.8),
                    ),
                  ),
                  onScaleUp: () => _updateObject(
                    selected.copyWith(
                      scale: (selected.scale + 0.15).clamp(0.35, 2.8),
                    ),
                  ),
                  onRotateLeft: () => _updateObject(
                    selected.copyWith(rotationZ: selected.rotationZ - 0.2),
                  ),
                  onRotateRight: () => _updateObject(
                    selected.copyWith(rotationZ: selected.rotationZ + 0.2),
                  ),
                  onEditLabel:
                      (selected.type == ArObjectType.gpsPin ||
                          selected.type == ArObjectType.hudCard)
                      ? _editSelectedLabel
                      : null,
                  onRemoveSelected: _removeSelected,
                  onClearAll: () => setState(() {
                    _objects = [];
                    _selectedId = null;
                  }),
                ),
              ),
            ArCatalogBar(
              onAddObject: _addObject,
              activeTypes: _objects.map((o) => o.type).toSet(),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        _gps != null
                            ? Icons.location_on
                            : Icons.location_searching,
                        size: 18,
                        color: _gps != null
                            ? const Color(0xFF34D399)
                            : const Color(0xFFFBBF24),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _gps != null
                              ? 'GPS EXIF: ${_gps!.formattedShort}'
                              : (_isRefreshingGps
                                    ? 'Obteniendo GPS...'
                                    : 'Sin GPS (opcional)'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualizar GPS',
                        visualDensity: VisualDensity.compact,
                        onPressed: _isRefreshingGps ? null : _refreshGps,
                        icon: const Icon(Icons.my_location, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _noteController,
                    maxLength: 80,
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      hintText: 'Nota para metadata EXIF (opcional)',
                      prefixIcon: const Icon(Icons.edit_note, size: 19),
                      filled: true,
                      fillColor: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.6,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      kIsWeb
                          ? 'Descargar archivo JPEG con objetos AR y EXIF'
                          : 'Guardar también en galería del dispositivo',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    value: _exportToGalleryOrDownload,
                    onChanged: _isSaving
                        ? null
                        : (v) => setState(() => _exportToGalleryOrDownload = v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
