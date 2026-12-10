import 'package:material_ui/material_ui.dart';

/// Catalog of Augmented Reality objects that can be overlaid live on the camera
/// and baked into the final captured JPEG.
enum ArObjectType {
  holoCube(
    id: 'holo_cube',
    label: 'Cubo 3D',
    icon: Icons.view_in_ar,
    accentColor: Color(0xFF00E5FF),
    is3dMesh: true,
    defaultScale: 1.0,
  ),
  crystal(
    id: 'crystal',
    label: 'Cristal 3D',
    icon: Icons.diamond_outlined,
    accentColor: Color(0xFFE040FB),
    is3dMesh: true,
    defaultScale: 1.0,
  ),
  saturn(
    id: 'saturn',
    label: 'Saturno 3D',
    icon: Icons.public,
    accentColor: Color(0xFFFFB74D),
    is3dMesh: true,
    defaultScale: 1.1,
  ),
  gpsPin(
    id: 'gps_pin',
    label: 'Pin GPS',
    icon: Icons.location_on,
    accentColor: Color(0xFF34D399),
    is3dMesh: true,
    defaultScale: 1.0,
  ),
  robotBuddy(
    id: 'robot_buddy',
    label: 'Bot AR',
    icon: Icons.smart_toy_outlined,
    accentColor: Color(0xFF38BDF8),
    is3dMesh: false,
    defaultScale: 1.05,
  ),
  crown(
    id: 'crown',
    label: 'Corona',
    icon: Icons.workspace_premium_outlined,
    accentColor: Color(0xFFFFD54F),
    is3dMesh: false,
    defaultScale: 1.0,
  ),
  cyberVisor(
    id: 'cyber_visor',
    label: 'Gafas Cyber',
    icon: Icons.visibility_outlined,
    accentColor: Color(0xFFFF2A85),
    is3dMesh: false,
    defaultScale: 1.05,
  ),
  hudCard(
    id: 'hud_card',
    label: 'Tarjeta HUD',
    icon: Icons.developer_board_outlined,
    accentColor: Color(0xFF00E5FF),
    is3dMesh: false,
    defaultScale: 1.1,
  );

  const ArObjectType({
    required this.id,
    required this.label,
    required this.icon,
    required this.accentColor,
    required this.is3dMesh,
    required this.defaultScale,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color accentColor;
  final bool is3dMesh;
  final double defaultScale;

  static ArObjectType? fromId(String? id) {
    if (id == null) return null;
    for (final value in ArObjectType.values) {
      if (value.id == id) return value;
    }
    return null;
  }
}

/// Real-time 3D device orientation from accelerometer & gyroscope (in radians).
class ArOrientation {
  const ArOrientation({
    this.pitch = 0.0,
    this.yaw = 0.0,
    this.roll = 0.0,
  });

  /// Forward/backward tilt (X-axis rotation in radians).
  final double pitch;

  /// Horizontal turn / integrated yaw (Y-axis rotation in radians).
  final double yaw;

  /// Side-to-side tilt (Z-axis rotation in radians).
  final double roll;

  double get pitchDegrees => pitch * 180.0 / 3.141592653589793;
  double get rollDegrees => roll * 180.0 / 3.141592653589793;
}

/// An AR object placed in the camera scene with normalized coordinates (0..1)
/// so its exact placement scales cleanly to any preview or JPEG resolution.
class PlacedArObject {
  const PlacedArObject({
    required this.instanceId,
    required this.type,
    this.normalizedX = 0.5,
    this.normalizedY = 0.45,
    this.scale = 1.0,
    this.rotationZ = 0.0,
    this.opacity = 0.96,
    this.customLabel,
  });

  final String instanceId;
  final ArObjectType type;
  final double normalizedX;
  final double normalizedY;
  final double scale;
  final double rotationZ;
  final double opacity;
  final String? customLabel;

  PlacedArObject copyWith({
    ArObjectType? type,
    double? normalizedX,
    double? normalizedY,
    double? scale,
    double? rotationZ,
    double? opacity,
    String? customLabel,
  }) {
    return PlacedArObject(
      instanceId: instanceId,
      type: type ?? this.type,
      normalizedX: normalizedX ?? this.normalizedX,
      normalizedY: normalizedY ?? this.normalizedY,
      scale: scale ?? this.scale,
      rotationZ: rotationZ ?? this.rotationZ,
      opacity: opacity ?? this.opacity,
      customLabel: customLabel ?? this.customLabel,
    );
  }
}
