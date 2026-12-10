import 'package:material_ui/material_ui.dart';

import '../ar/ar_object_painter.dart';
import '../models/ar_object.dart';
import '../models/gps_metadata.dart';

/// Interactive gesture layer that renders placed AR objects over a camera
/// viewfinder or captured photo, supporting drag, pinch-to-scale, and twist-to-rotate.
class ArInteractiveStage extends StatefulWidget {
  const ArInteractiveStage({
    super.key,
    required this.objects,
    required this.orientation,
    required this.animationPhase,
    required this.selectedInstanceId,
    required this.onSelect,
    required this.onUpdateObject,
    this.gps,
    this.showPlaneGrid = false,
    this.applyParallax = true,
  });

  final List<PlacedArObject> objects;
  final ArOrientation orientation;
  final double animationPhase;
  final String? selectedInstanceId;
  final ValueChanged<String?> onSelect;
  final ValueChanged<PlacedArObject> onUpdateObject;
  final GpsMetadata? gps;
  final bool showPlaneGrid;
  final bool applyParallax;

  @override
  State<ArInteractiveStage> createState() => _ArInteractiveStageState();
}

class _ArInteractiveStageState extends State<ArInteractiveStage> {
  PlacedArObject? _gestureTarget;
  Offset? _startFocal;
  double _startNormX = 0.5;
  double _startNormY = 0.5;
  double _startScale = 1.0;
  double _startRotation = 0.0;

  PlacedArObject? _hitTest(Offset localPos, Size size) {
    final baseUnit = size.shortestSide * 0.27;
    // Hit test from top-most (last drawn) to bottom-most.
    for (var i = widget.objects.length - 1; i >= 0; i--) {
      final obj = widget.objects[i];
      final parallaxX =
          widget.applyParallax ? widget.orientation.yaw * size.width * 0.035 : 0.0;
      final parallaxY = widget.applyParallax
          ? widget.orientation.pitch * size.height * 0.035
          : 0.0;
      final center = Offset(
        obj.normalizedX * size.width + parallaxX,
        obj.normalizedY * size.height + parallaxY,
      );
      final hitRadius = (baseUnit * obj.scale * 0.65).clamp(44.0, 220.0);
      if ((localPos - center).distance <= hitRadius) {
        return obj;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) {
            final hit = _hitTest(details.localPosition, size);
            widget.onSelect(hit?.instanceId);
          },
          onScaleStart: (details) {
            final hit = _hitTest(details.localFocalPoint, size);
            PlacedArObject? target = hit;
            if (target == null && widget.selectedInstanceId != null) {
              for (final obj in widget.objects) {
                if (obj.instanceId == widget.selectedInstanceId) {
                  target = obj;
                  break;
                }
              }
            }
            if (target == null) {
              _gestureTarget = null;
              return;
            }

            widget.onSelect(target.instanceId);
            _gestureTarget = target;
            _startFocal = details.localFocalPoint;
            _startNormX = target.normalizedX;
            _startNormY = target.normalizedY;
            _startScale = target.scale;
            _startRotation = target.rotationZ;
          },
          onScaleUpdate: (details) {
            final target = _gestureTarget;
            final startFocal = _startFocal;
            if (target == null || startFocal == null) return;
            if (size.width <= 0 || size.height <= 0) return;

            final delta = details.localFocalPoint - startFocal;
            final nextX = (_startNormX + delta.dx / size.width).clamp(0.05, 0.95);
            final nextY = (_startNormY + delta.dy / size.height).clamp(0.05, 0.95);
            final nextScale = (_startScale * details.scale).clamp(0.35, 2.8);
            final nextRotation = _startRotation + details.rotation;

            final updated = target.copyWith(
              normalizedX: nextX,
              normalizedY: nextY,
              scale: nextScale,
              rotationZ: nextRotation,
            );
            _gestureTarget = updated;
            widget.onUpdateObject(updated);
          },
          onScaleEnd: (_) {
            _gestureTarget = null;
            _startFocal = null;
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (widget.showPlaneGrid)
                IgnorePointer(
                  child: CustomPaint(
                    painter: ArPlaneGridPainter(
                      orientation: widget.orientation,
                    ),
                  ),
                ),
              IgnorePointer(
                child: CustomPaint(
                  painter: ArScenePainter(
                    objects: widget.objects,
                    orientation: widget.orientation,
                    animationPhase: widget.animationPhase,
                    gps: widget.gps,
                    selectedInstanceId: widget.selectedInstanceId,
                    showSelectionReticle: true,
                    applyParallax: widget.applyParallax,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
