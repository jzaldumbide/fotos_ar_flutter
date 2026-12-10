import 'dart:typed_data';
import 'dart:ui' as ui;

import '../ar/ar_object_painter.dart';
import '../models/ar_object.dart';
import '../models/gps_metadata.dart';

/// Rasterizes all placed AR objects into a transparent RGBA PNG using the exact
/// same [ArScenePainter] shown in live preview, so saved photos match pixel-for-pixel.
class ArOverlayRenderer {
  const ArOverlayRenderer();

  Future<Uint8List?> renderOverlayPng({
    required int targetWidth,
    required int targetHeight,
    required List<PlacedArObject> objects,
    required ArOrientation orientation,
    required double animationPhase,
    GpsMetadata? gps,
    bool includePlaneGrid = false,
    bool applyParallax = true,
  }) async {
    if (objects.isEmpty && !includePlaneGrid) return null;
    if (targetWidth <= 0 || targetHeight <= 0) return null;

    // Cap raster canvas to 2048px on longest side for fast, sharp compositing on all devices.
    var w = targetWidth;
    var h = targetHeight;
    const maxEdge = 2048;
    if (w > maxEdge || h > maxEdge) {
      final scale = w >= h ? maxEdge / w : maxEdge / h;
      w = (w * scale).round().clamp(1, maxEdge);
      h = (h * scale).round().clamp(1, maxEdge);
    }

    final size = ui.Size(w.toDouble(), h.toDouble());
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, ui.Offset.zero & size);

    if (includePlaneGrid) {
      ArPlaneGridPainter(orientation: orientation).paint(canvas, size);
    }

    if (objects.isNotEmpty) {
      ArScenePainter(
        objects: objects,
        orientation: orientation,
        animationPhase: animationPhase,
        gps: gps,
        showSelectionReticle: false,
        applyParallax: applyParallax,
      ).paint(canvas, size);
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(w, h);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image.dispose();
      picture.dispose();
    }
  }
}
