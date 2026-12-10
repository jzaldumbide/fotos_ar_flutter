import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/ar_object.dart';
import '../models/gps_metadata.dart';
import 'ar_3d_math.dart';

/// Paints all placed AR objects onto a [Canvas]. Used BOTH for the live 60fps
/// camera/editor overlay AND for high-resolution offscreen JPEG compositing.
class ArScenePainter extends CustomPainter {
  const ArScenePainter({
    required this.objects,
    required this.orientation,
    required this.animationPhase,
    this.gps,
    this.selectedInstanceId,
    this.showSelectionReticle = false,
    this.applyParallax = true,
  });

  final List<PlacedArObject> objects;
  final ArOrientation orientation;
  final double animationPhase;
  final GpsMetadata? gps;
  final String? selectedInstanceId;
  final bool showSelectionReticle;
  final bool applyParallax;

  @override
  void paint(Canvas canvas, Size size) {
    final baseUnit = size.shortestSide * 0.27;
    if (baseUnit <= 0) return;

    for (final obj in objects) {
      final parallaxX = applyParallax ? orientation.yaw * size.width * 0.035 : 0.0;
      final parallaxY = applyParallax ? orientation.pitch * size.height * 0.035 : 0.0;

      final center = Offset(
        obj.normalizedX * size.width + parallaxX,
        obj.normalizedY * size.height + parallaxY,
      );
      final objSize = baseUnit * obj.scale;

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(obj.rotationZ);

      _paintObject(
        canvas: canvas,
        obj: obj,
        objSize: objSize,
        orientation: orientation,
        phase: animationPhase,
        gps: gps,
      );

      if (showSelectionReticle && obj.instanceId == selectedInstanceId) {
        _paintSelectionReticle(canvas, objSize, obj.type.accentColor);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant ArScenePainter oldDelegate) {
    return oldDelegate.objects != objects ||
        oldDelegate.orientation.pitch != orientation.pitch ||
        oldDelegate.orientation.yaw != orientation.yaw ||
        oldDelegate.orientation.roll != orientation.roll ||
        oldDelegate.animationPhase != animationPhase ||
        oldDelegate.selectedInstanceId != selectedInstanceId ||
        oldDelegate.showSelectionReticle != showSelectionReticle ||
        oldDelegate.gps != gps;
  }
}

void _paintObject({
  required Canvas canvas,
  required PlacedArObject obj,
  required double objSize,
  required ArOrientation orientation,
  required double phase,
  required GpsMetadata? gps,
}) {
  final alpha = obj.opacity.clamp(0.1, 1.0);
  switch (obj.type) {
    case ArObjectType.holoCube:
      _paintHoloCube3d(canvas, objSize, orientation, phase, alpha);
    case ArObjectType.crystal:
      _paintCrystal3d(canvas, objSize, orientation, phase, alpha);
    case ArObjectType.saturn:
      _paintSaturn3d(canvas, objSize, orientation, phase, alpha);
    case ArObjectType.gpsPin:
      _paintGpsPin3d(canvas, objSize, orientation, phase, alpha, gps, obj.customLabel);
    case ArObjectType.robotBuddy:
      _paintRobotBuddy(canvas, objSize, orientation, phase, alpha);
    case ArObjectType.crown:
      _paintCrown(canvas, objSize, alpha);
    case ArObjectType.cyberVisor:
      _paintCyberVisor(canvas, objSize, phase, alpha);
    case ArObjectType.hudCard:
      _paintHudCard(canvas, objSize, orientation, gps, obj.customLabel, alpha);
  }
}

/// 1) Holographic 3D Cube with depth-sorted lit faces + glowing wireframe edges.
void _paintHoloCube3d(
  Canvas canvas,
  double size,
  ArOrientation orientation,
  double phase,
  double alpha,
) {
  final radius = size * 0.44;
  final floatY = math.sin(phase * 2 * math.pi) * size * 0.04;
  final origin = Offset(0, floatY);

  // Soft ground shadow ellipse
  _paintGroundShadow(canvas, Offset(0, size * 0.56), size * 0.42, size * 0.12, alpha);

  const vertices = <Vec3>[
    Vec3(-1, -1, -1),
    Vec3(1, -1, -1),
    Vec3(1, 1, -1),
    Vec3(-1, 1, -1),
    Vec3(-1, -1, 1),
    Vec3(1, -1, 1),
    Vec3(1, 1, 1),
    Vec3(-1, 1, 1),
  ];

  const faces = <List<int>>[
    [0, 1, 2, 3], // back
    [4, 5, 6, 7], // front
    [0, 1, 5, 4], // top
    [2, 3, 7, 6], // bottom
    [0, 3, 7, 4], // left
    [1, 2, 6, 5], // right
  ];

  final pitch = 0.42 + orientation.pitch * 0.85;
  final yaw = phase * 2 * math.pi + orientation.yaw * 1.25;
  final roll = orientation.roll * 0.45;

  final rotated = vertices
      .map((v) => Ar3dMath.rotateEuler(v, pitch: pitch, yaw: yaw, roll: roll))
      .toList();
  final projected = rotated
      .map((v) => Ar3dMath.projectPerspective(v, origin: origin, scale: radius))
      .toList();

  final lightDir = const Vec3(-0.4, -0.7, 0.8).normalized();

  // Sort faces back-to-front by average Z (Painter's Algorithm).
  final sortedFaces = List<List<int>>.from(faces)
    ..sort((a, b) {
      final za = a.map((i) => rotated[i].z).reduce((x, y) => x + y) / a.length;
      final zb = b.map((i) => rotated[i].z).reduce((x, y) => x + y) / b.length;
      return za.compareTo(zb);
    });

  for (final face in sortedFaces) {
    final p0 = rotated[face[0]];
    final p1 = rotated[face[1]];
    final p2 = rotated[face[2]];
    final normal = (p1 - p0).cross(p2 - p0).normalized();
    final shade = (normal.dot(lightDir).abs() * 0.65 + 0.35).clamp(0.25, 1.0);

    final path = Path()
      ..moveTo(projected[face[0]].dx, projected[face[0]].dy)
      ..lineTo(projected[face[1]].dx, projected[face[1]].dy)
      ..lineTo(projected[face[2]].dx, projected[face[2]].dy)
      ..lineTo(projected[face[3]].dx, projected[face[3]].dy)
      ..close();

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Color.lerp(
        const Color(0xFF006064),
        const Color(0xFF00E5FF),
        shade,
      )!.withValues(alpha: 0.46 * alpha);
    canvas.drawPath(path, fillPaint);

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.032).clamp(1.5, 14.0)
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.35 * alpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.025);
    canvas.drawPath(path, glowPaint);

    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.016).clamp(1.2, 8.0)
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFE0F7FA).withValues(alpha: 0.95 * alpha);
    canvas.drawPath(path, edgePaint);
  }
}

/// 2) 3D Faceted AR Crystal (Octahedron) with magenta/violet specular shading.
void _paintCrystal3d(
  Canvas canvas,
  double size,
  ArOrientation orientation,
  double phase,
  double alpha,
) {
  final radius = size * 0.48;
  final floatY = math.sin(phase * 2 * math.pi) * size * 0.05;
  final origin = Offset(0, floatY);

  _paintGroundShadow(canvas, Offset(0, size * 0.58), size * 0.36, size * 0.1, alpha);

  const vertices = <Vec3>[
    Vec3(0, -1.35, 0), // top apex
    Vec3(0, 1.35, 0), // bottom apex
    Vec3(0.92, 0, 0),
    Vec3(0, 0, 0.92),
    Vec3(-0.92, 0, 0),
    Vec3(0, 0, -0.92),
  ];

  const faces = <List<int>>[
    [0, 2, 3],
    [0, 3, 4],
    [0, 4, 5],
    [0, 5, 2],
    [1, 3, 2],
    [1, 4, 3],
    [1, 5, 4],
    [1, 2, 5],
  ];

  final pitch = 0.25 + orientation.pitch * 0.85;
  final yaw = phase * 2 * math.pi + orientation.yaw * 1.3;
  final roll = orientation.roll * 0.45;

  final rotated = vertices
      .map((v) => Ar3dMath.rotateEuler(v, pitch: pitch, yaw: yaw, roll: roll))
      .toList();
  final projected = rotated
      .map((v) => Ar3dMath.projectPerspective(v, origin: origin, scale: radius))
      .toList();

  final lightDir = const Vec3(-0.5, -0.6, 0.8).normalized();

  final sorted = List<List<int>>.from(faces)
    ..sort((a, b) {
      final za = a.map((i) => rotated[i].z).reduce((x, y) => x + y) / 3;
      final zb = b.map((i) => rotated[i].z).reduce((x, y) => x + y) / 3;
      return za.compareTo(zb);
    });

  for (final face in sorted) {
    final normal =
        (rotated[face[1]] - rotated[face[0]])
            .cross(rotated[face[2]] - rotated[face[0]])
            .normalized();
    final shade = (normal.dot(lightDir).abs() * 0.75 + 0.25).clamp(0.2, 1.0);

    final path = Path()
      ..moveTo(projected[face[0]].dx, projected[face[0]].dy)
      ..lineTo(projected[face[1]].dx, projected[face[1]].dy)
      ..lineTo(projected[face[2]].dx, projected[face[2]].dy)
      ..close();

    final color = Color.lerp(
      const Color(0xFF4A148C),
      const Color(0xFFEA80FC),
      shade,
    )!;

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: 0.72 * alpha),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size * 0.015).clamp(1.0, 6.0)
        ..color = Colors.white.withValues(alpha: 0.85 * alpha),
    );
  }
}

/// 3) 3D Saturn Planet with back/front perspective ring splitting.
void _paintSaturn3d(
  Canvas canvas,
  double size,
  ArOrientation orientation,
  double phase,
  double alpha,
) {
  final floatY = math.sin(phase * 2 * math.pi) * size * 0.035;
  final center = Offset(0, floatY);
  final planetRadius = size * 0.31;

  _paintGroundShadow(canvas, Offset(0, size * 0.54), size * 0.45, size * 0.11, alpha);

  final ringTiltX = 1.15 + orientation.pitch * 0.45;
  final ringTiltZ = -0.32 + orientation.roll * 0.45;

  final backPoints = <Offset>[];
  final frontPoints = <Offset>[];
  const segments = 64;
  for (var i = 0; i <= segments; i++) {
    final angle = (i / segments) * math.pi * 2;
    final p = Vec3(math.cos(angle) * 1.75, math.sin(angle) * 1.75, 0);
    final rot = Ar3dMath.rotateEuler(
      p,
      pitch: ringTiltX,
      yaw: orientation.yaw * 0.35,
      roll: ringTiltZ,
    );
    final proj = Ar3dMath.projectPerspective(
      rot,
      origin: center,
      scale: planetRadius,
    );
    if (rot.z < 0) {
      backPoints.add(proj);
    } else {
      frontPoints.add(proj);
    }
  }

  void drawRingArc(List<Offset> pts, double strokeScale, double ringAlpha) {
    if (pts.length < 2) return;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      // Avoid jumping across the split gap.
      if ((pts[i] - pts[i - 1]).distance > planetRadius * 0.6) {
        path.moveTo(pts[i].dx, pts[i].dy);
      } else {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (size * strokeScale).clamp(3.0, 26.0)
        ..color = const Color(0xFFFFD180).withValues(alpha: ringAlpha * alpha),
    );
  }

  // Back half of ring behind planet
  drawRingArc(backPoints, 0.085, 0.55);
  drawRingArc(backPoints, 0.035, 0.85);

  // Shaded 3D sphere
  final sphereRect = Rect.fromCircle(center: center, radius: planetRadius);
  final spherePaint = Paint()
    ..shader = RadialGradient(
      center: const Alignment(-0.35, -0.35),
      radius: 1.0,
      colors: [
        const Color(0xFFFFF3E0).withValues(alpha: alpha),
        const Color(0xFFFFB74D).withValues(alpha: alpha),
        const Color(0xFFE65100).withValues(alpha: alpha),
        const Color(0xFF4E1B00).withValues(alpha: alpha),
      ],
      stops: const [0.0, 0.38, 0.78, 1.0],
    ).createShader(sphereRect);
  canvas.drawCircle(center, planetRadius, spherePaint);

  // Subtle atmospheric glow
  canvas.drawCircle(
    center,
    planetRadius,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.015).clamp(1.2, 6.0)
      ..color = const Color(0xFFFFE0B2).withValues(alpha: 0.65 * alpha),
  );

  // Front half of ring in front of planet
  drawRingArc(frontPoints, 0.085, 0.65);
  drawRingArc(frontPoints, 0.035, 0.95);
}

/// 4) Floating 3D AR GPS Pin with radar rings and live coordinate pill.
void _paintGpsPin3d(
  Canvas canvas,
  double size,
  ArOrientation orientation,
  double phase,
  double alpha,
  GpsMetadata? gps,
  String? customLabel,
) {
  final bounce = math.sin(phase * 2 * math.pi) * size * 0.045;
  final baseGround = Offset(0, size * 0.48);

  // Pulsing radar rings on ground plane
  for (var i = 0; i < 2; i++) {
    final t = (phase + i * 0.5) % 1.0;
    final rx = size * (0.18 + t * 0.38);
    final ry = rx * 0.32;
    canvas.drawOval(
      Rect.fromCenter(center: baseGround, width: rx * 2, height: ry * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size * 0.018).clamp(1.2, 7.0)
        ..color = const Color(0xFF34D399).withValues(alpha: (1.0 - t) * 0.8 * alpha),
    );
  }

  // Pin body (teardrop with 3D gradient)
  final pinTop = Offset(0, -size * 0.22 + bounce);
  final pinTip = Offset(0, size * 0.36 + bounce);
  final headRadius = size * 0.26;

  final path = Path()
    ..moveTo(pinTip.dx, pinTip.dy)
    ..quadraticBezierTo(
      -headRadius * 1.15,
      pinTop.dy + headRadius * 0.9,
      -headRadius,
      pinTop.dy,
    )
    ..arcToPoint(
      Offset(headRadius, pinTop.dy),
      radius: Radius.circular(headRadius),
      clockwise: true,
    )
    ..quadraticBezierTo(
      headRadius * 1.15,
      pinTop.dy + headRadius * 0.9,
      pinTip.dx,
      pinTip.dy,
    )
    ..close();

  final bounds = Rect.fromLTWH(-headRadius, pinTop.dy - headRadius, headRadius * 2, size * 0.85);
  canvas.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF6EE7B7).withValues(alpha: alpha),
          const Color(0xFF10B981).withValues(alpha: alpha),
          const Color(0xFF047857).withValues(alpha: alpha),
        ],
      ).createShader(bounds),
  );
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.016).clamp(1.2, 6.0)
      ..color = Colors.white.withValues(alpha: 0.9 * alpha),
  );

  // Inner white glossy ring
  canvas.drawCircle(
    pinTop,
    headRadius * 0.42,
    Paint()..color = const Color(0xFF064E3B).withValues(alpha: 0.85 * alpha),
  );
  canvas.drawCircle(
    pinTop,
    headRadius * 0.22,
    Paint()..color = Colors.white.withValues(alpha: 0.95 * alpha),
  );

  // Floating GPS label pill above pin
  final labelText = (customLabel != null && customLabel.isNotEmpty)
      ? customLabel
      : (gps != null ? gps.formattedShort : 'AR GPS PIN');
  _paintFloatingLabel(
    canvas,
    Offset(0, pinTop.dy - headRadius - size * 0.14),
    labelText,
    size,
    const Color(0xFF34D399),
    alpha,
  );
}

/// 5) Floating Cyber Robot Buddy with animated glowing eyes and thruster.
void _paintRobotBuddy(
  Canvas canvas,
  double size,
  ArOrientation orientation,
  double phase,
  double alpha,
) {
  final bob = math.sin(phase * 2 * math.pi) * size * 0.045;
  final center = Offset(0, bob);

  _paintGroundShadow(canvas, Offset(0, size * 0.56), size * 0.34, size * 0.09, alpha);

  // Thruster glow under robot
  final flameH = size * (0.14 + 0.04 * math.sin(phase * 8 * math.pi));
  final thrusterPath = Path()
    ..moveTo(-size * 0.11, center.dy + size * 0.28)
    ..lineTo(size * 0.11, center.dy + size * 0.28)
    ..lineTo(0, center.dy + size * 0.28 + flameH)
    ..close();
  canvas.drawPath(
    thrusterPath,
    Paint()
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.78 * alpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.03),
  );

  // Antenna
  final antennaTop = Offset(0, center.dy - size * 0.46);
  canvas.drawLine(
    Offset(0, center.dy - size * 0.28),
    antennaTop,
    Paint()
      ..strokeWidth = (size * 0.024).clamp(1.5, 9.0)
      ..color = const Color(0xFFE2E8F0).withValues(alpha: alpha),
  );
  canvas.drawCircle(
    antennaTop,
    size * 0.048,
    Paint()..color = const Color(0xFF00E5FF).withValues(alpha: alpha),
  );

  // Rounded metallic head/body shell
  final bodyRect = RRect.fromRectAndRadius(
    Rect.fromCenter(center: center, width: size * 0.68, height: size * 0.56),
    Radius.circular(size * 0.18),
  );
  canvas.drawRRect(
    bodyRect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFFF8FAFC).withValues(alpha: alpha),
          const Color(0xFFCBD5E1).withValues(alpha: alpha),
          const Color(0xFF64748B).withValues(alpha: alpha),
        ],
      ).createShader(bodyRect.outerRect),
  );
  canvas.drawRRect(
    bodyRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.018).clamp(1.2, 7.0)
      ..color = const Color(0xFF38BDF8).withValues(alpha: 0.85 * alpha),
  );

  // Dark glass visor
  final visorRect = RRect.fromRectAndRadius(
    Rect.fromCenter(
      center: Offset(0, center.dy - size * 0.01),
      width: size * 0.52,
      height: size * 0.28,
    ),
    Radius.circular(size * 0.09),
  );
  canvas.drawRRect(
    visorRect,
    Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.95 * alpha),
  );

  // Glowing cyan eyes shifting subtly with device yaw/pitch
  final eyeShiftX = orientation.yaw.clamp(-0.6, 0.6) * size * 0.05;
  final eyeShiftY = orientation.pitch.clamp(-0.6, 0.6) * size * 0.03;
  final eyePaint = Paint()..color = const Color(0xFF00E5FF).withValues(alpha: alpha);
  canvas.drawCircle(
    Offset(-size * 0.11 + eyeShiftX, center.dy - size * 0.02 + eyeShiftY),
    size * 0.052,
    eyePaint,
  );
  canvas.drawCircle(
    Offset(size * 0.11 + eyeShiftX, center.dy - size * 0.02 + eyeShiftY),
    size * 0.052,
    eyePaint,
  );

  // Friendly LED smile
  final smileRect = Rect.fromCenter(
    center: Offset(eyeShiftX, center.dy + size * 0.055 + eyeShiftY),
    width: size * 0.14,
    height: size * 0.07,
  );
  canvas.drawArc(
    smileRect,
    0.15,
    math.pi - 0.3,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (size * 0.022).clamp(1.5, 8.0)
      ..color = const Color(0xFF34D399).withValues(alpha: alpha),
  );
}

/// 6) Royal Golden Crown AR overlay (great for portraits/selfies).
void _paintCrown(Canvas canvas, double size, double alpha) {
  final w = size * 0.84;
  final h = size * 0.54;

  final path = Path()
    ..moveTo(-w * 0.44, h * 0.34)
    ..lineTo(-w * 0.50, -h * 0.22)
    ..lineTo(-w * 0.22, h * 0.02)
    ..lineTo(0, -h * 0.44)
    ..lineTo(w * 0.22, h * 0.02)
    ..lineTo(w * 0.50, -h * 0.22)
    ..lineTo(w * 0.44, h * 0.34)
    ..close();

  final bounds = Rect.fromCenter(center: Offset.zero, width: w, height: h);
  canvas.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFFFF59D).withValues(alpha: alpha),
          const Color(0xFFFFCA28).withValues(alpha: alpha),
          const Color(0xFFFF8F00).withValues(alpha: alpha),
        ],
      ).createShader(bounds),
  );
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.022).clamp(1.5, 8.0)
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFFFF8E1).withValues(alpha: 0.92 * alpha),
  );

  // Crown base band
  final bandRect = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset(0, h * 0.36), width: w * 0.88, height: h * 0.16),
    Radius.circular(size * 0.04),
  );
  canvas.drawRRect(
    bandRect,
    Paint()..color = const Color(0xFFE65100).withValues(alpha: 0.9 * alpha),
  );

  // Jewels
  canvas.drawCircle(
    Offset(0, h * 0.14),
    size * 0.046,
    Paint()..color = const Color(0xFFFF1744).withValues(alpha: alpha),
  );
  canvas.drawCircle(
    Offset(-w * 0.22, h * 0.18),
    size * 0.036,
    Paint()..color = const Color(0xFF00E5FF).withValues(alpha: alpha),
  );
  canvas.drawCircle(
    Offset(w * 0.22, h * 0.18),
    size * 0.036,
    Paint()..color = const Color(0xFF00E676).withValues(alpha: alpha),
  );

  // Tip pearls
  for (final tip in [
    Offset(-w * 0.50, -h * 0.24),
    Offset(0, -h * 0.46),
    Offset(w * 0.50, -h * 0.24),
  ]) {
    canvas.drawCircle(
      tip,
      size * 0.036,
      Paint()..color = const Color(0xFFFFFDE7).withValues(alpha: alpha),
    );
  }
}

/// 7) Cyberpunk Neon AR Visor Glasses.
void _paintCyberVisor(Canvas canvas, double size, double phase, double alpha) {
  final w = size * 0.96;
  final h = size * 0.34;

  final path = Path()
    ..moveTo(-w * 0.48, -h * 0.42)
    ..lineTo(w * 0.48, -h * 0.42)
    ..lineTo(w * 0.44, h * 0.34)
    ..lineTo(w * 0.12, h * 0.44)
    ..lineTo(0, h * 0.12)
    ..lineTo(-w * 0.12, h * 0.44)
    ..lineTo(-w * 0.44, h * 0.34)
    ..close();

  final bounds = Rect.fromCenter(center: Offset.zero, width: w, height: h);
  canvas.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          const Color(0xFFFF2A85).withValues(alpha: 0.72 * alpha),
          const Color(0xFF7C3AED).withValues(alpha: 0.75 * alpha),
          const Color(0xFF00E5FF).withValues(alpha: 0.72 * alpha),
        ],
      ).createShader(bounds),
  );

  // Diagonal animated reflection streak
  final sweepX = (-0.5 + (phase * 1.4 % 1.0)) * w;
  canvas.save();
  canvas.clipPath(path);
  canvas.drawLine(
    Offset(sweepX - h * 0.6, h * 0.6),
    Offset(sweepX + h * 0.6, -h * 0.6),
    Paint()
      ..strokeWidth = size * 0.06
      ..color = Colors.white.withValues(alpha: 0.42 * alpha),
  );
  canvas.restore();

  // Neon rim glow
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.03).clamp(2.0, 12.0)
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.45 * alpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 0.025),
  );
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.018).clamp(1.4, 7.0)
      ..color = Colors.white.withValues(alpha: 0.94 * alpha),
  );
}

/// 8) Sci-Fi Holographic Telemetry HUD Card displaying live GPS & tilt angle.
void _paintHudCard(
  Canvas canvas,
  double size,
  ArOrientation orientation,
  GpsMetadata? gps,
  String? customLabel,
  double alpha,
) {
  final w = size * 1.28;
  final h = size * 0.56;
  final rect = Rect.fromCenter(center: Offset.zero, width: w, height: h);
  final rrect = RRect.fromRectAndRadius(rect, Radius.circular(size * 0.08));

  canvas.drawRRect(
    rrect,
    Paint()..color = const Color(0xFF09131F).withValues(alpha: 0.74 * alpha),
  );
  canvas.drawRRect(
    rrect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.016).clamp(1.2, 6.0)
      ..color = const Color(0xFF00E5FF).withValues(alpha: 0.88 * alpha),
  );

  // Corner tech accents
  final cornerLen = size * 0.1;
  final accentPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = (size * 0.026).clamp(2.0, 10.0)
    ..strokeCap = StrokeCap.square
    ..color = const Color(0xFF00E5FF).withValues(alpha: alpha);
  canvas.drawLine(rect.topLeft, rect.topLeft + Offset(cornerLen, 0), accentPaint);
  canvas.drawLine(rect.topLeft, rect.topLeft + Offset(0, cornerLen), accentPaint);
  canvas.drawLine(rect.bottomRight, rect.bottomRight - Offset(cornerLen, 0), accentPaint);
  canvas.drawLine(rect.bottomRight, rect.bottomRight - Offset(0, cornerLen), accentPaint);

  final title = (customLabel != null && customLabel.isNotEmpty)
      ? customLabel.toUpperCase()
      : 'AR TELEMETRY';
  final coords = gps != null ? 'GPS: ${gps.formattedShort}' : 'GPS: BUSCANDO...';
  final tilt =
      'PITCH ${orientation.pitchDegrees.toStringAsFixed(0)}°  •  ROLL ${orientation.rollDegrees.toStringAsFixed(0)}°';

  _drawText(
    canvas,
    title,
    Offset(rect.left + size * 0.09, rect.top + size * 0.07),
    maxWidth: w - size * 0.18,
    style: TextStyle(
      color: const Color(0xFF00E5FF).withValues(alpha: alpha),
      fontSize: (size * 0.105).clamp(9.0, 56.0),
      fontWeight: FontWeight.w800,
      letterSpacing: 1.1,
    ),
  );
  _drawText(
    canvas,
    coords,
    Offset(rect.left + size * 0.09, rect.top + size * 0.23),
    maxWidth: w - size * 0.18,
    style: TextStyle(
      color: Colors.white.withValues(alpha: 0.95 * alpha),
      fontSize: (size * 0.092).clamp(8.0, 48.0),
      fontWeight: FontWeight.w600,
    ),
  );
  _drawText(
    canvas,
    tilt,
    Offset(rect.left + size * 0.09, rect.top + size * 0.37),
    maxWidth: w - size * 0.18,
    style: TextStyle(
      color: const Color(0xFF94A3B8).withValues(alpha: 0.95 * alpha),
      fontSize: (size * 0.078).clamp(7.0, 40.0),
      fontWeight: FontWeight.w500,
    ),
  );
}

void _paintGroundShadow(
  Canvas canvas,
  Offset center,
  double rx,
  double ry,
  double alpha,
) {
  canvas.drawOval(
    Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
    Paint()
      ..color = Colors.black.withValues(alpha: 0.34 * alpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, ry * 0.85),
  );
}

void _paintFloatingLabel(
  Canvas canvas,
  Offset center,
  String text,
  double size,
  Color accent,
  double alpha,
) {
  final fontSize = (size * 0.088).clamp(8.0, 46.0);
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: Colors.white.withValues(alpha: alpha),
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout(maxWidth: size * 1.4);

  final padH = size * 0.08;
  final padV = size * 0.035;
  final bgRect = RRect.fromRectAndRadius(
    Rect.fromCenter(
      center: center,
      width: tp.width + padH * 2,
      height: tp.height + padV * 2,
    ),
    Radius.circular(size * 0.06),
  );

  canvas.drawRRect(
    bgRect,
    Paint()..color = Colors.black.withValues(alpha: 0.72 * alpha),
  );
  canvas.drawRRect(
    bgRect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.012).clamp(1.0, 5.0)
      ..color = accent.withValues(alpha: 0.85 * alpha),
  );
  tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
}

void _drawText(
  Canvas canvas,
  String text,
  Offset offset, {
  required double maxWidth,
  required TextStyle style,
}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  tp.paint(canvas, offset);
}

void _paintSelectionReticle(Canvas canvas, double size, Color accent) {
  final half = size * 0.62;
  final corner = size * 0.14;
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round
    ..color = accent.withValues(alpha: 0.92);

  // 4 corner brackets
  final corners = <List<Offset>>[
    [Offset(-half, -half + corner), Offset(-half, -half), Offset(-half + corner, -half)],
    [Offset(half - corner, -half), Offset(half, -half), Offset(half, -half + corner)],
    [Offset(half, half - corner), Offset(half, half), Offset(half - corner, half)],
    [Offset(-half + corner, half), Offset(-half, half), Offset(-half, half - corner)],
  ];

  for (final pts in corners) {
    final p = Path()
      ..moveTo(pts[0].dx, pts[0].dy)
      ..lineTo(pts[1].dx, pts[1].dy)
      ..lineTo(pts[2].dx, pts[2].dy);
    canvas.drawPath(p, paint);
  }
}

/// Optional perspective AR scanning floor grid that tilts smoothly with device sensors.
class ArPlaneGridPainter extends CustomPainter {
  const ArPlaneGridPainter({
    required this.orientation,
  });

  final ArOrientation orientation;

  @override
  void paint(Canvas canvas, Size size) {
    final horizonY = size.height * (0.56 + orientation.pitch * 0.14).clamp(0.35, 0.75);
    final vanishX = size.width * (0.5 + orientation.yaw * 0.12).clamp(0.2, 0.8);

    canvas.save();
    canvas.translate(size.width / 2, horizonY);
    canvas.rotate(-orientation.roll * 0.35);
    canvas.translate(-size.width / 2, -horizonY);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Horizontal perspective depth lines
    const rows = 7;
    for (var i = 1; i <= rows; i++) {
      final t = i / rows;
      final y = horizonY + (t * t) * (size.height - horizonY);
      paint.color = const Color(0xFF00E5FF).withValues(alpha: 0.08 + t * 0.18);
      canvas.drawLine(Offset(-size.width * 0.2, y), Offset(size.width * 1.2, y), paint);
    }

    // Radial perspective lines converging at vanishing point
    const cols = 10;
    for (var i = -cols ~/ 2; i <= cols ~/ 2; i++) {
      final bottomX = vanishX + i * (size.width * 0.22);
      paint.color = const Color(0xFF00E5FF).withValues(alpha: 0.18);
      canvas.drawLine(
        Offset(vanishX, horizonY),
        Offset(bottomX, size.height * 1.1),
        paint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ArPlaneGridPainter oldDelegate) {
    return oldDelegate.orientation.pitch != orientation.pitch ||
        oldDelegate.orientation.yaw != orientation.yaw ||
        oldDelegate.orientation.roll != orientation.roll;
  }
}
